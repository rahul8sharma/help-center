require "rails_helper"

# Runs against real Postgres roles and a committed table, as a lookup connects on its own
# (so it can't see the spec's transaction). The point: nothing a lookup or the AI does can
# change data — the role must only read, and each lookup runs read only and is rolled back.
RSpec.describe DataConnectors::Postgres do
  suffix = "#{ENV.fetch('TEST_ENV_NUMBER', '')}_#{Process.pid}"
  table = "ai_spec_orders_#{suffix}"
  reader = "hc_ai_reader_#{suffix}"
  writer = "hc_ai_writer_#{suffix}"
  column_writer = "hc_ai_column_#{suffix}"
  creator = "hc_ai_creator_#{suffix}"
  signaller = "hc_ai_signal_#{suffix}"
  definer = "hc_ai_definer_#{suffix}"
  function = "ai_spec_definer_#{suffix}"
  switcher = "hc_ai_switch_#{suffix}"

  before(:context) do
    config = ActiveRecord::Base.connection_db_config.configuration_hash
    @database = config.fetch(:database)
    @admin = PG.connect(dbname: @database, host: config[:host], port: config[:port], user: config[:username], password: config[:password])
    @admin.exec("REVOKE CREATE ON SCHEMA public FROM PUBLIC")
    @admin.exec("CREATE TABLE #{table} (user_id bigint, number text, note text)")
    @admin.exec("INSERT INTO #{table} SELECT 42, 'R' || g, 'mine' FROM generate_series(1, 25) g")
    @admin.exec("INSERT INTO #{table} VALUES (43, 'S1', 'someone else''s')")
    [ reader, writer, column_writer, creator, signaller, definer ].each do |role|
      @admin.exec("CREATE ROLE #{role} LOGIN PASSWORD 'spec-password'")
      @admin.exec("GRANT CONNECT ON DATABASE #{@admin.escape_identifier(@database)} TO #{role}")
      @admin.exec("GRANT USAGE ON SCHEMA public TO #{role}")
      @admin.exec("GRANT SELECT ON #{table} TO #{role}")
    end
    @admin.exec("GRANT INSERT ON #{table} TO #{writer}")
    @admin.exec("GRANT UPDATE (note) ON #{table} TO #{column_writer}")
    @admin.exec("GRANT CREATE ON SCHEMA public TO #{creator}")
    @admin.exec("GRANT pg_signal_backend TO #{signaller}")
    @admin.exec("CREATE FUNCTION #{function}() RETURNS int LANGUAGE sql SECURITY DEFINER AS 'SELECT 1'")
    @admin.exec("REVOKE EXECUTE ON FUNCTION #{function}() FROM PUBLIC")
    @admin.exec("GRANT EXECUTE ON FUNCTION #{function}() TO #{definer}")
    # A login role that switches to the reader as it connects: the check must judge the login, not the reader.
    @admin.exec("CREATE ROLE #{switcher} LOGIN PASSWORD 'spec-password'")
    @admin.exec("GRANT #{reader} TO #{switcher}")
    @admin.exec("ALTER ROLE #{switcher} SET role = #{reader}")
  end

  after(:context) do
    @admin.exec("DROP TABLE IF EXISTS #{table}")
    @admin.exec("DROP FUNCTION IF EXISTS #{function}()")
    @admin.exec("DROP ROLE IF EXISTS #{switcher}")
    [ reader, writer, column_writer, creator, signaller, definer ].each do |role|
      @admin.exec("DROP OWNED BY #{role}")
      @admin.exec("DROP ROLE IF EXISTS #{role}")
    end
    @admin.close
  end

  def url_for(role) = "postgres://#{role}:spec-password@localhost/#{@database}"

  def runner_for(role) = described_class.new(build(:data_connector, connection_url: url_for(role)))

  define_method(:rows_left) { @admin.exec("SELECT count(*) FROM #{table}").getvalue(0, 0).to_i }

  # A lookup as saved, or forced past DataQuery's checks to prove the database still refuses it.
  def lookup(sql, validate: true)
    query = build(:data_query, data_connector: build(:data_connector), statement: sql)
    expect(query).to be_valid if validate
    query
  end

  let(:runner) { runner_for(reader) }
  let(:mine) { lookup("SELECT number, note FROM #{table} WHERE user_id = :user_id ORDER BY number") }

  describe "#test!" do
    it "connects as a role that can only read" do
      expect(runner.test!).to eq("Connected to #{@database} as #{reader}, who can only read.")
    end

    {
      "may insert" => [ writer, /can change public\.#{table}/ ],
      "may update a column" => [ column_writer, /can change public\.#{table}/ ],
      "may create objects" => [ creator, /can create objects in public/ ],
      "may signal other sessions" => [ signaller, /is a member of pg_signal_backend/ ],
      "may run a SECURITY DEFINER function" => [ definer, /can run public\.#{function}, which can act outside a read-only transaction/ ]
    }.each do |what, (role, message)|
      it "refuses a role that #{what}" do
        expect { runner_for(role).test! }.to raise_error(DataConnectors::Error, message)
      end
    end

    it "refuses a superuser, or the owner of tables" do
      config = ActiveRecord::Base.connection_db_config.configuration_hash
      owner = described_class.new(build(:data_connector, connection_url: "postgres://#{config[:username] || ENV.fetch('USER')}@localhost/#{@database}"))

      expect { owner.test! }.to raise_error(DataConnectors::Error, /Refused: the database user .* is a superuser or can create roles or databases, can change/)
    end

    it "refuses a login that switches to a read-only role as it connects" do
      expect { runner_for(switcher).test! }.to raise_error(DataConnectors::Error, /Refused: the database user #{switcher} switches to another role as it connects/)
    end

    it "ignores options in the address, judging the role that logged in" do
      config = ActiveRecord::Base.connection_db_config.configuration_hash
      login = config[:username] || ENV.fetch("USER")
      switched = build(:data_connector, connection_url: "postgres://#{login}@localhost/#{@database}?options=-c%20role%3D#{reader}")

      expect { described_class.new(switched).test! }.to raise_error(DataConnectors::Error, /Refused: the database user #{login} is a superuser/)
    end

    it "explains a connection that fails" do
      broken = described_class.new(build(:data_connector, connection_url: "postgres://#{reader}:spec-password@localhost/no_such_database"))

      expect { broken.test! }.to raise_error(DataConnectors::Error, /database "no_such_database" does not exist/)
    end
  end

  describe "#run" do
    it "reads only the verified user's rows, at most MAX_ROWS", :aggregate_failures do
      rows = runner.run(mine, "42")

      expect(rows.size).to eq(described_class::MAX_ROWS)
      expect(rows.first).to eq("number" => "R1", "note" => "mine")
      expect(runner.run(mine, "43")).to eq([ { "number" => "S1", "note" => "someone else's" } ])
      expect(runner.run(mine, "44")).to eq([])
    end

    it "binds the user id as data, never as SQL" do
      expect(runner.run(lookup("SELECT number FROM #{table} WHERE user_id::text = :user_id"), "42 OR 1=1")).to eq([])
    end

    it "shortens long values" do
      long = runner.run(lookup("SELECT repeat('x', 900) AS text, NULL AS nothing FROM #{table} WHERE user_id = :user_id LIMIT 1"), "42").sole

      expect(long).to eq("text" => "#{'x' * (described_class::MAX_VALUE_LENGTH - 3)}...", "nothing" => nil)
    end

    it "needs a verified user id" do
      expect { runner.run(mine, " ") }.to raise_error(DataConnectors::Error, "Lookups need a verified user id.")
    end

    it "refuses to run as a role that can write" do
      expect { runner_for(writer).run(mine, "42") }.to raise_error(DataConnectors::Error, /Refused/)
    end

    context "with statements forced past the lookup checks" do
      {
        "a data-changing WITH" => "WITH gone AS (DELETE FROM #{table} WHERE user_id = :user_id RETURNING *) SELECT * FROM gone",
        "a DELETE" => "DELETE FROM #{table} WHERE user_id = :user_id RETURNING *",
        "two statements" => "SELECT 1 WHERE :user_id::text IS NOT NULL; DELETE FROM #{table}",
        "a function that writes" => "SELECT nextval('#{table}_seq') WHERE :user_id::text IS NOT NULL",
        "turning read-only off" => "SELECT set_config('transaction_read_only', 'off', false) WHERE :user_id::text IS NOT NULL"
      }.each do |what, sql|
        it "can't run #{what}, and changes nothing", :aggregate_failures do
          @admin.exec("CREATE SEQUENCE IF NOT EXISTS #{table}_seq")
          @admin.exec("GRANT USAGE, UPDATE ON SEQUENCE #{table}_seq TO #{reader}")

          expect { runner.run(lookup(sql, validate: false), "42") }.to raise_error(DataConnectors::Error)
          expect(rows_left).to eq(26)
          expect(@admin.exec("SELECT last_value FROM #{table}_seq").getvalue(0, 0)).to eq("1")
        ensure
          @admin.exec("DROP SEQUENCE IF EXISTS #{table}_seq")
        end
      end
    end

    it "stops a lookup that runs too long" do
      stub_const("#{described_class}::STATEMENT_TIMEOUT", "50ms")
      slow = lookup("SELECT pg_sleep(1) WHERE :user_id::text IS NOT NULL", validate: false)

      expect { runner.run(slow, "42") }.to raise_error(DataConnectors::Error, /statement timeout/)
    end
  end
end

require "rails_helper"

RSpec.describe DataQuery do
  subject(:query) { build(:data_query) }

  def sql(statement) = build(:data_query, statement:)

  def errors_for(statement) = sql(statement).tap(&:valid?).errors[:statement]

  it { is_expected.to belong_to(:data_connector) }
  it { is_expected.to validate_presence_of(:name) }
  it { is_expected.to validate_length_of(:name).is_at_most(100) }
  it { is_expected.to validate_presence_of(:description) }
  it { is_expected.to validate_length_of(:description).is_at_most(500) }
  it { is_expected.to validate_presence_of(:statement) }
  it { is_expected.to validate_length_of(:statement).is_at_most(4_000) }

  it "belongs to its connector's project" do
    query.save!
    expect(query.project).to eq(query.data_connector.project)
  end

  it "tidies what's typed" do
    query.assign_attributes(name: " My   booth ", description: " Booth. ", statement: " SELECT 1 FROM t WHERE u = :user_id ")

    expect(query).to have_attributes(name: "My booth", description: "Booth.", statement: "SELECT 1 FROM t WHERE u = :user_id")
  end

  describe "SQL lookups" do
    it "accepts one SELECT, or WITH … SELECT, reading the visitor's rows", :aggregate_failures do
      expect(sql("SELECT number FROM orders WHERE user_id = :user_id")).to be_valid
      expect(sql("with mine as (select * from orders where user_id = :user_id::bigint) select * from mine")).to be_valid
      expect(sql("SELECT deleted_at, updated_at, created_at FROM t WHERE note = 'update; -- drop' AND u = :user_id")).to be_valid
    end

    it "needs :user_id, not a ::cast that looks like it", :aggregate_failures do
      expect(errors_for("SELECT * FROM orders")).to include("must use :user_id, so it only reads the signed-in visitor's own data")
      expect(errors_for("SELECT x::user_id FROM orders")).to include(/must use :user_id/)
      expect(errors_for("SELECT * FROM t WHERE u = ':user_id'")).to include(/must use :user_id/)
    end

    it "refuses anything but a single SELECT", :aggregate_failures do
      expect(errors_for("EXPLAIN SELECT * FROM t WHERE u = :user_id")).to include("must be one SELECT (or WITH … SELECT) statement")
      expect(errors_for("SELECT 1 WHERE :user_id; SELECT 2")).to include("can't contain ; or comments")
      expect(errors_for("SELECT 1 WHERE :user_id -- hi")).to include("can't contain ; or comments")
      expect(errors_for("SELECT 1 /* hi */ WHERE :user_id")).to include("can't contain ; or comments")
    end

    described_class::FORBIDDEN_WORDS.each do |word|
      it "refuses #{word.upcase}" do
        expect(errors_for("SELECT * FROM t WHERE u = :user_id AND #{word} x")).to include("can't use #{word.upcase}: lookups only read data")
      end
    end

    it "lists every forbidden word it finds" do
      expect(errors_for("WITH d AS (DELETE FROM t RETURNING *) INSERT INTO x SELECT * FROM d WHERE u = :user_id"))
        .to include("can't use DELETE, INSERT, and INTO: lookups only read data")
    end

    %w[pg_sleep(1) pg_read_file('x') dblink('x','y') lo_import('x') nextval('s') setval('s',1) set_config('a','b',false)
       query_to_xml('x',true,true,'') table_to_xml('t',true,true,'')].each do |call|
      it "refuses #{call[/\A\w+/]}()" do
        expect(errors_for("SELECT #{call} FROM t WHERE u = :user_id")).to include("can't call #{call[/\A\w+/]}()")
      end
    end

    it "refuses quoting that could hide a word or a call", :aggregate_failures do
      message = "can't use E'…' strings, U& names or $ quoting"
      expect(errors_for(%(SELECT E'\\'' AS a, dblink_exec('x') FROM t WHERE u = :user_id))).to include(message)
      expect(errors_for(%(SELECT U&"dblink"('x') FROM t WHERE u = :user_id))).to include(message)
      expect(errors_for("SELECT $$x$$ FROM t WHERE u = :user_id")).to include(message)
      expect(errors_for(%(SELECT $é$'$é$ AS a, pg_sleep(5) AS b, :user_id AS u))).to include(message, "can't call pg_sleep()")
      expect(sql("SELECT a FROM t WHERE kind = 'E' AND u = :user_id")).to be_valid
    end

    it "reads strings and quoted names in one pass, so a quote inside one can't hide what follows", :aggregate_failures do
      expect(errors_for(%(SELECT 1 AS "'", set_config('role', 'postgres', true) AS "'", :user_id AS u))).to include("can't call set_config()")
      expect(errors_for("SELECT a FROM t WHERE b = 'open AND u = :user_id")).to include("has a quote that isn't closed")
      expect(sql(%(SELECT a FROM t WHERE b = 'it''s; update' AND "we""ird" = 1 AND u = :user_id))).to be_valid
      expect(errors_for(%(SELECT ts_stat('select 1') FROM t WHERE u = :user_id))).to include("can't call ts_stat()")
    end

    it "sees through quoted names", :aggregate_failures do
      expect(errors_for(%(SELECT "dblink_exec"('host=x', 'DELETE') FROM t WHERE u = :user_id))).to include("can't call dblink_exec()")
      expect(errors_for(%(SELECT public."set_config"('a', 'b', false) FROM t WHERE u = :user_id))).to include("can't call set_config()")
      expect(errors_for(%(SELECT "pg_terminate_backend"(1) FROM t WHERE u = :user_id))).to include("can't call pg_terminate_backend()")
    end

    it "binds the user id as $1, leaving casts alone" do
      expect(sql("SELECT a::text FROM t WHERE u = :user_id OR v = :user_id::bigint").bound_sql)
        .to eq("SELECT a::text FROM t WHERE u = $1 OR v = $1::bigint")
    end
  end

  describe "API lookups" do
    def path(statement) = build(:data_query, :api, statement:)

    it "accepts a path with {user_id}, filled in escaped", :aggregate_failures do
      lookup = path("/orders?user_id={user_id}&limit=5")

      expect(lookup).to be_valid
      expect(lookup.path_for("42 & co")).to eq("/orders?user_id=42%20%26%20co&limit=5")
    end

    it "refuses anything but a plain path with {user_id}", :aggregate_failures do
      [ "orders?u={user_id}", "/a b?u={user_id}", "/../admin?u={user_id}", "//evil.com/{user_id}", "/x#{'#'}{user_id}",
        "/orders?u=https://x/{user_id}" ].each do |statement|
        expect(path(statement)).not_to be_valid, statement
      end
      expect(path("/orders").tap(&:valid?).errors[:statement]).to eq([ "must use {user_id}, so it only reads the signed-in visitor's own data" ])
    end
  end

  it "skips the statement checks until there's a statement and a connector", :aggregate_failures do
    expect(build(:data_query, statement: "").tap(&:valid?).errors[:statement]).to eq([ "can't be blank" ])
    expect(build(:data_query, data_connector: nil).tap(&:valid?).errors[:statement]).to be_empty
  end

  it "lists in order, and only enabled ones when asked", :aggregate_failures do
    second = create(:data_query, position: 2)
    first = create(:data_query, position: 1, enabled: false)

    expect(described_class.ordered).to eq([ first, second ])
    expect(described_class.enabled).to eq([ second ])
  end
end

module DataConnectors
  # Runs DataQuery lookups on a Postgres database, read only at every layer, so neither a
  # lookup nor anything the AI says can change data:
  # 1. the role must not be able to write: it is checked on every connection (as the role logged in,
  #    never one switched to: options in the address are overridden), and refused if it is a superuser (or can create roles or databases), owns or may change any table or column,
  #    may create objects in any schema, is in a role that reaches files, programs or other sessions,
  #    or may run dblink, a SECURITY DEFINER function or one in an untrusted language (each of which
  #    can act outside the read-only transaction);
  # 2. each lookup runs in a READ ONLY transaction, with timeouts, that is always rolled back;
  # 3. it goes through exec_params, which runs a single statement, wrapped as a subquery
  #    (Postgres refuses data-changing WITH clauses there), with the verified user id bound as $1;
  # 4. DataQuery has already refused anything but one SELECT.
  class Postgres
    MAX_ROWS = 20
    MAX_VALUE_LENGTH = 500
    CONNECT_TIMEOUT = 3
    STATEMENT_TIMEOUT = "2s"
    LOCK_TIMEOUT = "1s"
    # What the connection's role could change, if anything.
    WRITE_ACCESS_SQL = <<~SQL.squish
      SELECT
        session_user <> current_user AS switched,
        (SELECT rolsuper OR rolcreaterole OR rolcreatedb OR rolreplication OR rolbypassrls
           FROM pg_roles WHERE rolname = current_user) AS powerful,
        ARRAY(
          SELECT n.nspname || '.' || c.relname FROM pg_class c JOIN pg_namespace n ON n.oid = c.relnamespace
          WHERE c.relkind IN ('r', 'p', 'v', 'm', 'f') AND n.nspname <> 'information_schema' AND n.nspname NOT LIKE 'pg\\_%'
            AND (pg_has_role(c.relowner, 'USAGE')
              OR has_table_privilege(c.oid, 'INSERT, UPDATE, DELETE, TRUNCATE, REFERENCES, TRIGGER')
              OR has_any_column_privilege(c.oid, 'INSERT, UPDATE, REFERENCES'))
          ORDER BY 1 LIMIT 3
        ) AS writable_tables,
        ARRAY(
          SELECT nspname FROM pg_namespace
          WHERE nspname <> 'information_schema' AND nspname NOT LIKE 'pg\\_%'
            AND (pg_has_role(nspowner, 'USAGE') OR has_schema_privilege(oid, 'CREATE'))
          ORDER BY 1 LIMIT 3
        ) AS writable_schemas,
        ARRAY(
          SELECT rolname FROM pg_roles
          WHERE rolname IN ('pg_write_server_files', 'pg_read_server_files', 'pg_execute_server_program', 'pg_signal_backend',
                            'pg_read_all_data', 'pg_write_all_data')
            AND pg_has_role(rolname, 'MEMBER')
          ORDER BY 1
        ) AS risky_roles,
        ARRAY(
          SELECT n.nspname || '.' || p.proname FROM pg_proc p
          JOIN pg_namespace n ON n.oid = p.pronamespace JOIN pg_language l ON l.oid = p.prolang
          WHERE n.nspname NOT IN ('pg_catalog', 'information_schema') AND has_function_privilege(p.oid, 'EXECUTE')
            AND (p.proname LIKE 'dblink%' OR p.prosecdef OR (NOT l.lanpltrusted AND l.lanname NOT IN ('internal', 'c')))
          ORDER BY 1 LIMIT 3
        ) AS risky_functions
    SQL

    def initialize(connector)
      @connector = connector
    end

    # Connects and checks the role can only read. Returns a description of what it reached.
    def test!
      connect do |connection|
        ensure_read_only!(connection)
        "Connected to #{connection.db} as #{connection.user}, who can only read."
      end
    end

    # The lookup's rows (at most MAX_ROWS) for the verified user, as hashes of Ruby values (booleans, numbers, times).
    def run(query, user_id)
      raise Error, "Lookups need a verified user id." if user_id.blank?

      connect do |connection|
        ensure_read_only!(connection)
        read_only_transaction(connection) do
          result = connection.exec_params("SELECT * FROM (#{query.bound_sql}) AS lookup LIMIT #{MAX_ROWS}", [ user_id.to_s ])
          result.type_map = PG::BasicTypeMapForResults.new(connection)
          result.to_a.map { |row| row.transform_values { |value| value.is_a?(String) ? value.truncate(MAX_VALUE_LENGTH) : value } }
        end
      end
    end

    private

    def connect
      # An empty `options` overrides any in the address (-c role=… would check one role and run as another).
      connection = PG.connect(@connector.connection_url, options: "", connect_timeout: CONNECT_TIMEOUT, application_name: "help-center-ai")
      yield connection
    rescue PG::Error => e
      raise Error, e.message.squish.truncate(300)
    ensure
      connection&.close
    end

    def ensure_read_only!(connection)
      row = connection.exec(WRITE_ACCESS_SQL).first
      problems = []
      problems << "switches to another role as it connects" if row["switched"] == "t"
      problems << "is a superuser or can create roles or databases" if row["powerful"] != "f"
      problems << "can change #{list(row['writable_tables'])}" if list(row["writable_tables"]).present?
      problems << "can create objects in #{list(row['writable_schemas'])}" if list(row["writable_schemas"]).present?
      problems << "is a member of #{list(row['risky_roles'])}" if list(row["risky_roles"]).present?
      problems << "can run #{list(row['risky_functions'])}, which can act outside a read-only transaction" if list(row["risky_functions"]).present?
      return if problems.empty?

      raise Error, "Refused: the database user #{connection.user} #{problems.to_sentence}. Connect as a role that can only read (SELECT)."
    end

    def read_only_transaction(connection)
      connection.exec("BEGIN READ ONLY")
      connection.exec("SET LOCAL statement_timeout = '#{STATEMENT_TIMEOUT}'")
      connection.exec("SET LOCAL lock_timeout = '#{LOCK_TIMEOUT}'")
      yield
    ensure
      connection.exec("ROLLBACK")
    end

    # A Postgres text array ("{a,b}") as a comma-separated list.
    def list(array) = array.to_s.delete("{}\"").split(",").join(", ")
  end
end

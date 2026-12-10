# One lookup of a verified visitor's own data on a DataConnector, written by staff: one SELECT
# (postgres) or a GET path (api), always taking the verified user id. The AI agent only picks
# lookups by their description and never writes or changes one. The checks here are a first
# line; the read-only role and transaction (DataConnectors::Postgres) are what guarantee it.
class DataQuery < ApplicationRecord
  include Audited

  # Where the verified user id goes: :user_id in SQL (not a ::cast), {user_id} in a path.
  SQL_PLACEHOLDER = /(?<!:):user_id\b/
  PATH_PLACEHOLDER = "{user_id}"
  # Words of statements that change data, schema, settings or locks.
  FORBIDDEN_WORDS = %w[insert update delete merge upsert truncate alter drop create grant revoke copy call do lock into
                       vacuum analyze reindex cluster refresh listen notify prepare execute deallocate share set reset
                       discard import security].freeze
  # Functions that write, run other SQL, reach other servers, signal other sessions or change settings.
  FORBIDDEN_FUNCTIONS = /\b(pg_\w+|dblink\w*|lo_\w+|nextval|setval|set_config|query_to_\w+|table_to_\w+|cursor_to_\w+|database_to_\w+|schema_to_\w+|ts_stat|ts_rewrite)\s*\(/i
  # String literals ('…', '' inside) and quoted names ("…", "" inside), found together left to right.
  QUOTED = /'(?:[^']|'')*'|"(?:[^"]|"")*"/

  belongs_to :data_connector, inverse_of: :queries
  belongs_to :project

  before_validation { self.project = data_connector&.project }
  normalizes :name, with: ->(name) { name.squish }
  normalizes :description, :statement, with: ->(text) { text.strip }

  validates :name, presence: true, length: { maximum: 100 }
  validates :description, presence: true, length: { maximum: 500 }
  validates :statement, presence: true, length: { maximum: 4_000 }
  validate :statement_only_reads_the_visitor

  scope :ordered, -> { order(:position, :id) }
  scope :enabled, -> { where(enabled: true) }

  delegate :postgres?, to: :data_connector

  # The SQL with the user id as bind parameter $1.
  def bound_sql = statement.gsub(SQL_PLACEHOLDER, "$1")

  # The API path with the (escaped) user id in place.
  def path_for(user_id) = statement.gsub(PATH_PLACEHOLDER, ERB::Util.url_encode(user_id.to_s))

  private

  def statement_only_reads_the_visitor
    return if statement.blank? || data_connector.nil?

    postgres? ? check_sql : check_path
  end

  def check_sql
    # Escape strings (E'…'), Unicode names (U&"…") and dollar quoting ($…$, any tag) could hide a word or a
    # call from the checks below, and plain lookups never need them (nor any other $).
    errors.add(:statement, "can't use E'…' strings, U& names or $ quoting") if statement.match?(/(?<!')\b(E'|U&)|\$/i)
    sql = unquoted_sql
    errors.add(:statement, "has a quote that isn't closed") if sql.match?(/['"]/)
    errors.add(:statement, "must be one SELECT (or WITH … SELECT) statement") unless sql.match?(/\A(select|with)\b/i)
    errors.add(:statement, "can't contain ; or comments") if sql.match?(%r{;|--|/\*})
    words = sql.scan(/\b[a-z_]+\b/i).map(&:downcase).uniq & FORBIDDEN_WORDS
    errors.add(:statement, "can't use #{words.map(&:upcase).to_sentence}: lookups only read data") if words.any?
    errors.add(:statement, "can't call #{sql[FORBIDDEN_FUNCTIONS, 1]}()") if sql.match?(FORBIDDEN_FUNCTIONS)
    errors.add(:statement, "must use :user_id, so it only reads the signed-in visitor's own data") unless sql.match?(SQL_PLACEHOLDER)
  end

  # The statement with each string literal made a plain 0 (it can't run anything, and may well say "update") and
  # each quoted name unquoted (so "dblink_exec"( is still a call), in one left-to-right pass, so a quote
  # inside one can't swallow the code after it.
  def unquoted_sql
    statement.gsub(QUOTED) { |quoted| quoted.start_with?("'") ? "0" : quoted[1...-1].gsub('""', "") }
  end

  def check_path
    # A path on the API's own address: one leading slash (not //host), no spaces, .., :// or #.
    unless statement.match?(%r{\A/[^/]}) && !statement.match?(%r{\s|\.\.|://|#})
      errors.add(:statement, "must be a path on the API, like /help_center/orders?user_id={user_id}")
    end
    errors.add(:statement, "must use {user_id}, so it only reads the signed-in visitor's own data") unless statement.include?(PATH_PLACEHOLDER)
  end
end

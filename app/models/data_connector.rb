# Where the AI agent reads a verified visitor's own data: a Postgres database, through a role that
# may only read (DataConnectors::Postgres refuses any other), or the site's HTTP API (GET only,
# signed). Only the staff-written DataQuery lookups ever run on it, always for the verified user id.
class DataConnector < ApplicationRecord
  include Audited
  include ForgetsSecretOnNewHost

  KINDS = { "postgres" => "Postgres database", "api" => "HTTP API" }.freeze

  belongs_to :project
  has_many :queries, -> { order(:position, :id) }, class_name: "DataQuery", dependent: :delete_all, inverse_of: :data_connector

  encrypts :connection_url, :signing_secret
  forgets_secret_on_new_host :signing_secret, url: :connection_url
  enum :kind, KINDS.keys.index_by(&:itself), validate: true

  normalizes :name, with: ->(name) { name.squish }
  normalizes :connection_url, with: ->(url) { url.strip }
  normalizes :signing_secret, with: ->(secret) { secret.strip.presence }

  validates :name, presence: true, length: { maximum: 100 }
  validates :connection_url, format: { with: %r{\Apostgres(ql)?://\S+\z}, message: "must be like postgres://user:password@host/database" }, if: :postgres?
  validates :connection_url, format: { with: %r{\Ahttps?://[^\s/]+(/\S*)?\z}, message: "must be a web address like https://portal.example.com/api" }, if: :api?
  validates :signing_secret, presence: true, length: { minimum: 16 }, if: :api?
  # `options` (e.g. -c role=…) could switch the role after connecting, or change how SQL is parsed.
  validates :connection_url, format: { without: /[?&]options=/i, message: "can't set options" }, if: :postgres?

  scope :ordered, -> { order(:name, :id) }

  def kind_name = KINDS.fetch(kind)

  # The connection without its password, safe to show.
  def connection_label
    connection_url.to_s.sub(%r{\A([a-z]+://[^:/@]+:)[^@]*@}i, '\1•••@').gsub(/([?&](?:password|sslpassword)=)[^&]*/i, '\1•••')
  end

  def runner = postgres? ? DataConnectors::Postgres.new(self) : DataConnectors::Api.new(self)
end

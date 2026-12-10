class Project < ApplicationRecord
  include Sluggable
  include Audited

  HEX_COLOR = /\A#\h{6}\z/
  # The widget's tabs, in the order it shows them, with their labels.
  WIDGET_TABS = { "home" => "Home", "ask" => "Ask AI", "articles" => "Articles", "support" => "Support" }.freeze
  ORIGIN = %r{\Ahttps?://[a-z0-9.-]+(:\d+)?\z}
  API_KEY_PREFIX = "hc_sk_"
  # The keys staff can regenerate on the Settings page, one at a time.
  CREDENTIALS = %w[widget_key identity_secret api_key].freeze

  has_many :collections, dependent: :destroy
  has_many :articles, dependent: :destroy
  has_many :conversations, dependent: :destroy
  has_many :roles, dependent: :destroy
  has_many :popups, dependent: :destroy
  has_many :nps_surveys, dependent: :destroy
  has_many :email_campaigns, dependent: :destroy
  has_many :contacts, dependent: :delete_all
  has_many :chats, dependent: :destroy
  has_many :saved_replies, dependent: :destroy
  has_one :ai_agent, dependent: :destroy
  has_many :knowledge_sources, dependent: :destroy
  has_many :knowledge_chunks, dependent: :delete_all
  has_many :data_connectors, dependent: :destroy
  has_many :data_queries, dependent: :delete_all
  has_many :audit_events, dependent: :delete_all
  has_many :search_queries, dependent: :delete_all
  has_many :contact_requests, dependent: :delete_all
  has_one_attached :logo
  # The form's "Remove logo" box. A new upload in the same save wins.
  attribute :remove_logo, :boolean, default: false

  has_secure_token :widget_key, length: 32
  encrypts :identity_secret
  # Deterministic, so a REST API request can be matched to its project by key.
  encrypts :api_key, deterministic: true

  slug_from :name
  normalizes :allowed_origins, with: ->(origins) { Array(origins).map { |o| o.to_s.strip.downcase.chomp("/") }.compact_blank.uniq }
  # Known tabs only, in WIDGET_TABS order; the form's blank hidden value drops out.
  normalizes :widget_tabs, with: ->(tabs) { WIDGET_TABS.keys & Array(tabs).map(&:to_s) }
  normalizes :support_email, with: ->(email) { email.strip.downcase.presence }

  before_validation { self.identity_secret ||= self.class.generate_identity_secret }
  before_validation { self.api_key ||= self.class.generate_api_key }
  before_save :note_logo_change
  after_save :remove_logo_if_asked

  validates :name, presence: true
  validates :slug, uniqueness: true
  validates :api_key, uniqueness: true
  validates :brand_color, format: { with: HEX_COLOR, message: "must be a hex colour like #2563eb" }
  validates :widget_tabs, presence: { message: "must include at least one tab" }
  validates :support_email, format: { with: URI::MailTo::EMAIL_REGEXP }, allow_nil: true
  validates :logo, content_type: %w[image/png image/jpeg image/svg+xml image/webp], size: { less_than: 2.megabytes }, if: -> { logo.attached? }
  validate :allowed_origins_are_origins

  scope :alphabetical, -> { order(:name) }

  def self.generate_identity_secret = SecureRandom.hex(32)

  def self.generate_api_key = "#{API_KEY_PREFIX}#{SecureRandom.base58(40)}"

  # The project a REST API key belongs to, or nil.
  def self.find_by_api_key(key)
    key = key.to_s
    find_by(api_key: key) if key.start_with?(API_KEY_PREFIX)
  end

  # The project's public ID: its slug, which never changes. Used by the REST API and shown in Settings.
  def public_id = slug

  # Replaces one credential (CREDENTIALS) with a new random value and saves it.
  def regenerate_credential!(credential)
    case credential.to_s
    when "widget_key" then regenerate_widget_key
    when "identity_secret" then update!(identity_secret: self.class.generate_identity_secret)
    when "api_key" then update!(api_key: self.class.generate_api_key, api_key_last_used_at: nil)
    else raise ArgumentError, "unknown credential #{credential.inspect}"
    end
  end

  # Notes a REST API call, at most once a minute so busy integrations don't write on every request.
  def record_api_use!(now = Time.current)
    return if api_key_last_used_at&.after?(now - 1.minute)

    update_column(:api_key_last_used_at, now)
  end

  def widget_tab?(tab) = widget_tabs.include?(tab)

  # The AI agent, or unsaved default settings for one (off, local Phi-4-mini) until staff save it.
  def ai_agent_settings = ai_agent || build_ai_agent(name: "#{name} AI")

  # Text-area friendly accessor for the origins allowed to embed the widget.
  def allowed_origins_text = allowed_origins.join("\n")

  def allowed_origins_text=(text)
    self.allowed_origins = text.to_s.split(/[\s,]+/)
  end

  private

  # Active Storage keeps the logo in its own tables, so the Activity log hears of it here, by file name.
  def note_logo_change
    stored = (ActiveStorage::Attachment.find_by(record: self, name: "logo")&.blob&.filename&.to_s if persisted?)
    upload = attachment_changes["logo"]
    @logo_audit_change =
      if upload.is_a?(ActiveStorage::Attached::Changes::CreateOne)
        [ stored, upload.blob.filename.to_s ]
      elsif remove_logo && stored
        [ stored, nil ]
      end
  end

  def extra_audit_changes
    change, @logo_audit_change = @logo_audit_change, nil
    change ? { "logo" => change } : {}
  end

  # Detaches the logo, and deletes its file unless another project (a copy) still uses it.
  def remove_logo_if_asked
    return if !remove_logo || attachment_changes.key?("logo") || !logo.attached?

    blob = logo.blob
    logo.detach
    blob.purge_later unless blob.attachments.exists?
  end

  def allowed_origins_are_origins
    invalid = allowed_origins.grep_v(ORIGIN)
    errors.add(:allowed_origins, "must be origins like https://portal.example.com (#{invalid.join(', ')})") if invalid.any?
  end
end

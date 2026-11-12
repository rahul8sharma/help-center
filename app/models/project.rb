class Project < ApplicationRecord
  include Sluggable

  HEX_COLOR = /\A#\h{6}\z/
  # The widget's tabs, in the order it shows them, with their labels.
  WIDGET_TABS = { "home" => "Home", "ask" => "Ask AI", "articles" => "Articles", "support" => "Support" }.freeze
  ORIGIN = %r{\Ahttps?://[a-z0-9.-]+(:\d+)?\z}

  has_many :collections, dependent: :destroy
  has_many :articles, dependent: :destroy
  has_many :conversations, dependent: :destroy
  has_many :roles, dependent: :destroy
  has_many :popups, dependent: :destroy
  has_many :search_queries, dependent: :delete_all
  has_many :contact_requests, dependent: :delete_all
  has_one_attached :logo

  has_secure_token :widget_key, length: 32
  encrypts :identity_secret

  slug_from :name
  normalizes :allowed_origins, with: ->(origins) { Array(origins).map { |o| o.to_s.strip.downcase.chomp("/") }.compact_blank.uniq }
  # Known tabs only, in WIDGET_TABS order; the form's blank hidden value drops out.
  normalizes :widget_tabs, with: ->(tabs) { WIDGET_TABS.keys & Array(tabs).map(&:to_s) }
  normalizes :support_email, with: ->(email) { email.strip.downcase.presence }

  before_validation { self.identity_secret ||= self.class.generate_identity_secret }

  validates :name, presence: true
  validates :slug, uniqueness: true
  validates :brand_color, format: { with: HEX_COLOR, message: "must be a hex colour like #2563eb" }
  validates :widget_tabs, presence: { message: "must include at least one tab" }
  validates :support_email, format: { with: URI::MailTo::EMAIL_REGEXP }, allow_nil: true
  validates :logo, content_type: %w[image/png image/jpeg image/svg+xml image/webp], size: { less_than: 2.megabytes }, if: -> { logo.attached? }
  validate :allowed_origins_are_origins

  scope :alphabetical, -> { order(:name) }

  def self.generate_identity_secret = SecureRandom.hex(32)

  def widget_tab?(tab) = widget_tabs.include?(tab)

  # Text-area friendly accessor for the origins allowed to embed the widget.
  def allowed_origins_text = allowed_origins.join("\n")

  def allowed_origins_text=(text)
    self.allowed_origins = text.to_s.split(/[\s,]+/)
  end

  private

  def allowed_origins_are_origins
    invalid = allowed_origins.grep_v(ORIGIN)
    errors.add(:allowed_origins, "must be origins like https://portal.example.com (#{invalid.join(', ')})") if invalid.any?
  end
end

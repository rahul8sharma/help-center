# A project's AI agent (like Intercom's Fin): answers on the widget's Ask AI tab from the
# project's articles, synced docs (KnowledgeSource) and, for a verified visitor, their own data
# (DataConnector lookups). It talks to any OpenAI-compatible chat API; the defaults are a
# Microsoft Phi-4-mini model served by Ollama on this machine. The model only ever writes text.
class AiAgent < ApplicationRecord
  include Audited
  include ForgetsSecretOnNewHost

  DEFAULT_ENDPOINT = "http://localhost:11434/v1"
  DEFAULT_MODEL = "phi4-mini"
  TONES = { "friendly" => "Friendly", "neutral" => "Neutral", "professional" => "Professional" }.freeze

  belongs_to :project

  encrypts :api_key
  forgets_secret_on_new_host :api_key, url: :endpoint_url
  enum :tone, TONES.keys.index_by(&:itself), validate: true

  attribute :endpoint_url, default: DEFAULT_ENDPOINT
  attribute :model, default: DEFAULT_MODEL
  normalizes :name, :model, with: ->(value) { value.squish }
  normalizes :endpoint_url, with: ->(url) { url.strip.chomp("/") }
  normalizes :api_key, with: ->(key) { key.strip.presence }
  normalizes :guidance, with: ->(text) { text.strip }

  validates :name, presence: true, length: { maximum: 60 }
  validates :model, presence: true, length: { maximum: 100 }
  validates :endpoint_url, format: { with: %r{\Ahttps?://[^\s/]+(/\S*)?\z}, message: "must be a web address like http://localhost:11434/v1" }
  validates :guidance, length: { maximum: 2_000 }

  # The Turbo stream a visitor's Ask AI page listens on for answers: by project and viewer
  # (WidgetSession#viewer_key, one conversation each), so it can be joined before the conversation exists.
  def self.stream_for(project, viewer) = [ project, :ai_answers, viewer ]

  def client = Ai::Client.new(endpoint_url:, model:, api_key:)
end

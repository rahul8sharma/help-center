# An email to a project's contacts, like an Intercom outbound email: written with Action Text
# and personalised with EmailVariables, sent once to the contacts with an email address who
# haven't unsubscribed (and, when restricted, have one of its roles), now or at scheduled_at.
# draft -> scheduled -> sending -> sent; DeliverEmailCampaignJob does the sending.
class EmailCampaign < ApplicationRecord
  include RoleAudience
  include Audited

  NAME_LIMIT = 80
  SUBJECT_LIMIT = 150
  PREHEADER_LIMIT = 150
  FROM_NAME_LIMIT = 80
  BODY_LIMIT = 20_000
  BATCH_SIZE = 1_000
  TEMPLATES = { "branded" => "Your brand colour and project name above a white card.",
                "plain" => "Like an email from a person: just the text." }.freeze

  belongs_to :project
  has_many :email_campaign_roles, dependent: :delete_all
  has_many :roles, through: :email_campaign_roles, before_add: :remember_roles, before_remove: :remember_roles
  has_many :deliveries, class_name: "EmailDelivery", dependent: :delete_all
  has_rich_text :body

  enum :status, { draft: "draft", scheduled: "scheduled", sending: "sending", sent: "sent" }, validate: true
  enum :template, { branded: "branded", plain: "plain" }, prefix: true, validate: true

  normalizes :name, :subject, :preheader, :from_name, with: ->(text) { text.squish.presence }
  normalizes :reply_to, with: ->(email) { email.strip.downcase.presence }

  validates :name, presence: true, length: { maximum: NAME_LIMIT }
  validates :subject, presence: true, length: { maximum: SUBJECT_LIMIT }
  validates :preheader, length: { maximum: PREHEADER_LIMIT }
  validates :from_name, length: { maximum: FROM_NAME_LIMIT }
  validates :reply_to, length: { maximum: 255 }, format: { with: URI::MailTo::EMAIL_REGEXP }, allow_nil: true
  validates :scheduled_at, presence: true, if: :scheduled?
  validates :scheduled_at, comparison: { greater_than: -> { Time.current }, message: "must be in the future" },
                           if: -> { scheduled? && scheduled_at && will_save_change_to_scheduled_at? }
  validate :body_written
  validate :known_variables

  scope :newest_first, -> { order(created_at: :desc, id: :desc) }
  scope :due, ->(now = Time.current) { scheduled.where(scheduled_at: ..now) }

  # Content can change until it goes out.
  def editable? = draft? || scheduled?

  def sender_name = from_name || project.name

  def reply_to_address = reply_to || project.support_email

  # The contacts it goes to.
  def recipients = audience_contacts.emailable

  # Contacts in its audience it can't go to: no email address, or unsubscribed.
  def skipped_count = audience_contacts.count - recipients.count

  # Sends it now. False when it already went (a second click, or its schedule got there first).
  def send_now!
    return false unless start_sending!

    DeliverEmailCampaignJob.perform_later(self)
    true
  end

  def schedule!(at)
    return false unless editable? && update(status: :scheduled, scheduled_at: at)

    DeliverEmailCampaignJob.set(wait_until: scheduled_at).perform_later(self)
    true
  end

  # Back to a draft. Not re-validated, so an email a deleted role left invalid can still be taken back.
  def unschedule!
    self.status = :draft
    self.scheduled_at = nil
    save!(validate: false)
  end

  # Moves a draft or scheduled email to sending, once: the row lock stops two senders racing.
  # Not re-validated, as deleting a role can leave a restricted email with none (then nobody gets it).
  def start_sending!
    with_lock do
      next false unless editable?

      self.status = :sending
      self.scheduled_at = nil
      save!(validate: false)
    end
  end

  # Writes a delivery for each recipient and queues them (SendEmailDeliveryJob), then marks it sent.
  # A delivery already written (a retried job) isn't written or queued again.
  def deliver!(now: Time.current)
    return unless sending?

    recipients.in_batches(of: BATCH_SIZE) do |batch|
      rows = batch.pluck(:id, :email, :name).map do |contact_id, email, name|
        { email_campaign_id: id, contact_id:, email:, name:, token: EmailDelivery.generate_unique_secure_token(length: EmailDelivery::TOKEN_LENGTH),
          created_at: now, updated_at: now }
      end
      ids = EmailDelivery.insert_all(rows, unique_by: %i[email_campaign_id contact_id], returning: :id).rows.flatten
      ActiveJob.perform_all_later(EmailDelivery.where(id: ids).map { |delivery| SendEmailDeliveryJob.new(delivery) })
    end
    update_columns(status: "sent", sent_at: now, updated_at: now)
  end

  private

  def audience_contacts
    audience_restricted? ? project.contacts.with_any_role(roles.map(&:key)) : project.contacts
  end

  def body_written
    length = body.to_plain_text.strip.length
    if length.zero?
      errors.add(:body, "can't be blank")
    elsif length > BODY_LIMIT
      errors.add(:body, "is too long (#{length} characters; the maximum is #{BODY_LIMIT})")
    end
  end

  def known_variables
    { subject: subject, preheader: preheader, body: body.body&.to_html }.each do |field, text|
      unknown = EmailVariables.unknown_in(text)
      next if unknown.empty?

      errors.add(field, "uses #{unknown.map { |name| "{{#{name}}}" }.to_sentence}, which #{unknown.one? ? "isn't a variable" : "aren't variables"}")
    end
  end
end

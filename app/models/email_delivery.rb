# One email of an EmailCampaign to one contact, sent by SendEmailDeliveryJob, with what the
# contact did with it: opened (the tracking image), clicked a link, unsubscribed. `token` is
# the secret in those links (EmailDeliveries controllers).
class EmailDelivery < ApplicationRecord
  TOKEN_LENGTH = 32
  # The Recipients tab's filters.
  FILTERS = { "opened" => "Opened", "clicked" => "Clicked", "unsubscribed" => "Unsubscribed", "failed" => "Failed" }.freeze

  belongs_to :email_campaign
  belongs_to :contact, optional: true
  has_secure_token :token, length: TOKEN_LENGTH

  enum :status, { pending: "pending", sent: "sent", failed: "failed" }, validate: true

  scope :opened, -> { where.not(opened_at: nil) }
  scope :clicked, -> { where.not(clicked_at: nil) }
  scope :unsubscribed, -> { where.not(unsubscribed_at: nil) }
  scope :filtered_by, ->(filter) { FILTERS.key?(filter) ? public_send(filter) : all }

  # Links in emails are signed, so the click redirect can't be used to send people anywhere else.
  def self.link_verifier = Rails.application.message_verifier("email_link")

  # Each delivery signs its own links, so a link copied from one email works with no other token. The id,
  # not the token: the purpose is readable in the signed value, which appears in logs.
  def link_purpose = "click:#{id}"

  # Counted in one statement, so two opens at once both count. A click also counts as an open,
  # as many mail apps block the tracking image.
  def record_open!(at: Time.current) = record(at, "opens_count = opens_count + 1, opened_at = COALESCE(opened_at, :at)")

  def record_click!(at: Time.current)
    record(at, "clicks_count = clicks_count + 1, clicked_at = COALESCE(clicked_at, :at), opened_at = COALESCE(opened_at, :at)")
  end

  # Unsubscribes the contact from every email of the project, not just this one.
  def unsubscribe!(at: Time.current)
    transaction do
      update!(unsubscribed_at: at) unless unsubscribed_at
      contact.update!(unsubscribed_at: at) if contact&.subscribed?
    end
  end

  def fail!(message) = update!(status: :failed, error: message.to_s.first(255))

  private

  def record(at, assignments) = self.class.where(id: id).update_all([ assignments, { at: at } ])
end

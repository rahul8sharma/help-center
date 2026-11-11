class ContactRequest < ApplicationRecord
  belongs_to :project
  belongs_to :conversation, optional: true

  normalizes :email, with: ->(email) { email.strip.downcase }

  validates :name, presence: true, length: { maximum: 120 }
  validates :email, presence: true, format: { with: URI::MailTo::EMAIL_REGEXP }
  validates :message, presence: true, length: { maximum: 5_000 }

  scope :recent, -> { order(created_at: :desc) }
end

class Conversation < ApplicationRecord
  belongs_to :project
  has_many :messages, -> { order(:created_at, :id) }, dependent: :delete_all, inverse_of: :conversation
  has_many :contact_requests, dependent: :nullify

  validates :visitor_token, presence: true, uniqueness: { scope: :project_id }

  def resolved? = resolved_at.present?

  def display_name = user_name.presence || user_email.presence || "Anonymous visitor"
end

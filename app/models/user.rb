class User < ApplicationRecord
  has_secure_password
  has_many :sessions, dependent: :destroy
  has_many :articles, foreign_key: :author_id, inverse_of: :author, dependent: :restrict_with_error

  enum :role, { admin: "admin", editor: "editor" }, validate: true

  normalizes :email_address, with: ->(e) { e.strip.downcase }

  validates :name, presence: true
  validates :email_address, presence: true, uniqueness: true, format: { with: URI::MailTo::EMAIL_REGEXP }

  scope :alphabetical, -> { order(:name) }
end

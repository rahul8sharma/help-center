class ArticleFeedback < ApplicationRecord
  belongs_to :article

  enum :reaction, { sad: "sad", neutral: "neutral", happy: "happy" }, validate: true

  validates :visitor_token, presence: true, uniqueness: { scope: :article_id }
end

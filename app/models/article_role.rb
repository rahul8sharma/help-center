class ArticleRole < ApplicationRecord
  belongs_to :article
  belongs_to :role

  validates :role_id, uniqueness: { scope: :article_id }
end

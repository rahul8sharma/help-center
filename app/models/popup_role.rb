class PopupRole < ApplicationRecord
  belongs_to :popup
  belongs_to :role

  validates :role_id, uniqueness: { scope: :popup_id }
end

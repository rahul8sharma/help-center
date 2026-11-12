# How many times one person has been shown a popup. `viewer` is WidgetSession#viewer_key.
class PopupView < ApplicationRecord
  belongs_to :popup

  validates :viewer, presence: true
  validates :views_count, numericality: { only_integer: true, greater_than_or_equal_to: 0 }

  # Counts one more view, in a single statement so simultaneous page loads can't lose one.
  def self.record(popup:, viewer:, at: Time.current)
    upsert({ popup_id: popup.id, viewer: viewer, views_count: 1, last_viewed_at: at, created_at: at, updated_at: at },
           unique_by: %i[popup_id viewer],
           on_duplicate: Arel.sql("views_count = popup_views.views_count + 1, last_viewed_at = EXCLUDED.last_viewed_at, " \
                                  "updated_at = EXCLUDED.updated_at"))
  end
end

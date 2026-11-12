# How many times one person (`viewer`, WidgetSession#viewer_key) has been shown one record
# (PopupView, NpsSurveyView): the model's single belongs_to, a views_count and last_viewed_at.
module ViewTally
  extend ActiveSupport::Concern

  included do
    validates :viewer, presence: true
    validates :views_count, numericality: { only_integer: true, greater_than_or_equal_to: 0 }
  end

  class_methods do
    # Counts one more view of `owner`, in a single statement so simultaneous page loads can't lose one.
    def record(owner, viewer:, at: Time.current)
      key = reflect_on_all_associations(:belongs_to).sole.foreign_key
      upsert({ key => owner.id, viewer: viewer, views_count: 1, last_viewed_at: at, created_at: at, updated_at: at },
             unique_by: [ key.to_sym, :viewer ],
             on_duplicate: Arel.sql("views_count = #{quoted_table_name}.views_count + 1, last_viewed_at = EXCLUDED.last_viewed_at, " \
                                    "updated_at = EXCLUDED.updated_at"))
    end
  end
end

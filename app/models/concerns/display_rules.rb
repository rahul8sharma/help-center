# When something shown over host pages (Popup, NpsSurvey) appears: switched on (`active`),
# inside an optional schedule (`starts_at`, `ends_at`), and how often each person sees it
# (`frequency`: once, `limited` to max_views, or always). The including model has
# `has_many :views` of a ViewTally model.
module DisplayRules
  extend ActiveSupport::Concern

  MAX_VIEWS = 2..50

  included do
    # once: one view per person; limited: max_views per person; always: on every page view.
    enum :frequency, { once: "once", limited: "limited", always: "always" }, prefix: true, validate: true

    before_validation { self.max_views = nil unless frequency_limited? }

    validates :max_views, numericality: { only_integer: true, in: MAX_VIEWS }, if: :frequency_limited?
    validates :ends_at, comparison: { greater_than: :starts_at, message: "must be after the start" }, if: -> { starts_at && ends_at }

    scope :newest_first, -> { order(created_at: :desc, id: :desc) }
    # Switched on, and inside its schedule at `now`.
    scope :live, ->(now = Time.current) {
      where(active: true).where("#{table_name}.starts_at IS NULL OR #{table_name}.starts_at <= ?", now)
                         .where("#{table_name}.ends_at IS NULL OR #{table_name}.ends_at > ?", now)
    }
    # Those this viewer (WidgetSession#viewer_key) hasn't yet been shown as often as each allows.
    scope :due_for, ->(viewer) {
      views = reflect_on_association(:views)
      where(<<~SQL.squish, viewer)
        #{table_name}.frequency = 'always' OR COALESCE((SELECT v.views_count FROM #{views.klass.table_name} v
          WHERE v.#{views.foreign_key} = #{table_name}.id AND v.viewer = ?), 0) < COALESCE(#{table_name}.max_views, 1)
      SQL
    }
  end

  def frequency_text
    if frequency_once? then "Once per person"
    elsif frequency_limited? then "Up to #{max_views} times per person"
    else "On every page view"
    end
  end

  # live, scheduled, ended or inactive, for the staff lists.
  def state(now = Time.current)
    if !active? then "inactive"
    elsif starts_at && starts_at > now then "scheduled"
    elsif ends_at && ends_at <= now then "ended"
    else "live"
    end
  end

  # { people:, views: } from the views table, for the staff pages and the API.
  def view_counts
    people, views = self.views.pick(Arel.sql("COUNT(*)"), Arel.sql("COALESCE(SUM(views_count), 0)"))
    { people: people, views: views }
  end
end

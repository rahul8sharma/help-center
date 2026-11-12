# One page of an ordered relation for the staff lists. An out-of-range page is
# clamped, so a stale ?page=9 after deletions shows the last page, not nothing.
class Pagination
  PER_PAGE = 10

  attr_reader :page, :per_page, :total_count

  def initialize(relation, page:, per_page: PER_PAGE)
    @relation = relation
    @per_page = per_page
    @total_count = relation.count
    @page = page.to_i.clamp(1, total_pages)
  end

  def records = @relation.limit(per_page).offset((page - 1) * per_page)

  def total_pages = [ total_count.fdiv(per_page).ceil, 1 ].max

  def many_pages? = total_pages > 1

  def prev_page = (page - 1 if page > 1)

  def next_page = (page + 1 if page < total_pages)

  def first_item = total_count.zero? ? 0 : ((page - 1) * per_page) + 1

  def last_item = [ page * per_page, total_count ].min

  # The page numbers to link, with nil for a gap: [ 1, nil, 4, 5, 6, nil, 9 ].
  # A gap of a single page shows that page instead, since "…" would hide no more.
  def series(window: 1)
    numbers = [ 1, *(page - window..page + window), total_pages ].select { |n| n.between?(1, total_pages) }.uniq.sort
    numbers.each_with_object([]) do |number, series|
      previous = series.last
      if previous && number == previous + 2
        series << previous + 1
      elsif previous && number > previous + 2
        series << nil
      end
      series << number
    end
  end
end

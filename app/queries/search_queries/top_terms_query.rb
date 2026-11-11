module SearchQueries
  # Most frequent search terms ({ "term" => count }), optionally only those
  # that found nothing: the articles worth writing next.
  class TopTermsQuery
    def initialize(project:, since: 30.days.ago, unanswered: false, limit: 15)
      @project = project
      @since = since
      @unanswered = unanswered
      @limit = limit
    end

    def call
      scope = @project.search_queries.since(@since)
      scope = scope.unanswered if @unanswered
      scope.group(:query).order(Arel.sql("COUNT(*) DESC"), :query).limit(@limit).count
    end
  end
end

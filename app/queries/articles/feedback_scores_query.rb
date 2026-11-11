module Articles
  # Reaction counts per article, least-liked first, for the project report.
  class FeedbackScoresQuery
    def initialize(project:, limit: 20)
      @project = project
      @limit = limit
    end

    def call
      @project.articles
        .joins(:feedbacks)
        .group(:id)
        .select(
          "articles.*",
          "COUNT(*) FILTER (WHERE article_feedbacks.reaction = 'happy') AS happy_count",
          "COUNT(*) FILTER (WHERE article_feedbacks.reaction = 'neutral') AS neutral_count",
          "COUNT(*) FILTER (WHERE article_feedbacks.reaction = 'sad') AS sad_count",
          "COUNT(*) AS total_count"
        )
        .order(Arel.sql("sad_count DESC, total_count DESC"), :title)
        .limit(@limit)
    end
  end
end

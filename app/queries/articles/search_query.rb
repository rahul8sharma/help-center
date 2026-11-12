module Articles
  # Full-text search over the project's published articles that a visitor with
  # `roles` (role keys) may see, ranked with title
  # matches first (see the weights on articles.search_vector). Tries, in order:
  # every term, then any term (questions carry words no article contains),
  # then trigram similarity on titles so a typo still finds something.
  class SearchQuery
    ALL_TERMS = "websearch_to_tsquery('english', ?)"
    ANY_TERMS = "to_tsquery('simple', replace(plainto_tsquery('english', ?)::text, ' & ', ' | '))"
    FUZZY_THRESHOLD = 0.4
    FUZZY_MIN_LETTERS = 4

    def initialize(project:, query:, roles: [], limit: 10)
      @project = project
      @roles = roles
      @query = query.to_s.squish.first(255)
      @limit = limit
    end

    def call
      return [] if @query.empty?

      [ -> { full_text(ALL_TERMS) }, -> { full_text(ANY_TERMS) }, -> { fuzzy } ].each do |strategy|
        matches = strategy.call.to_a
        return matches if matches.any?
      end
      []
    end

    private

    def scope = Article.published.where(project_id: @project.id).visible_to(@roles).limit(@limit)

    def full_text(tsquery)
      scope
        .joins(Article.sanitize_sql_array([ "CROSS JOIN #{tsquery} AS search_query", @query ]))
        .where("articles.search_vector @@ search_query")
        .select(
          "articles.*",
          "ts_rank_cd(articles.search_vector, search_query) AS rank"
        )
        .order(Arel.sql("rank DESC"), :position, :id)
    end

    def fuzzy
      return Article.none if @query.scan(/[[:alnum:]]/).size < FUZZY_MIN_LETTERS

      # Sanitized in one go: a "?" in the visitor's query must not be read as a bind placeholder.
      similarity = Article.sanitize_sql_array([ "word_similarity(?, articles.title)", @query ])
      scope
        .where(Article.sanitize_sql_array([ "word_similarity(?, articles.title) >= ?", @query, FUZZY_THRESHOLD ]))
        .select("articles.*", "#{similarity} AS rank")
        .order(Arel.sql("rank DESC"), :position, :id)
    end
  end
end

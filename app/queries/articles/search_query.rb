module Articles
  # Full-text search over a project's published articles, ranked with title
  # matches first (see the weights on articles.search_vector). Tries, in order:
  # every term, then any term (questions carry words no article contains),
  # then trigram similarity on titles so a typo still finds something.
  class SearchQuery
    HEADLINE_OPTIONS = "MaxFragments=1, MaxWords=30, MinWords=12, StartSel=⟦, StopSel=⟧"
    ALL_TERMS = "websearch_to_tsquery('english', ?)"
    ANY_TERMS = "to_tsquery('simple', replace(plainto_tsquery('english', ?)::text, ' & ', ' | '))"
    FUZZY_THRESHOLD = 0.4
    FUZZY_MIN_LETTERS = 4

    def initialize(project:, query:, limit: 10)
      @project = project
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

    def scope = Article.published.where(project_id: @project.id).limit(@limit)

    def full_text(tsquery)
      scope
        .joins(Article.sanitize_sql_array([ "CROSS JOIN #{tsquery} AS search_query", @query ]))
        .where("articles.search_vector @@ search_query")
        .select(
          "articles.*",
          "ts_rank_cd(articles.search_vector, search_query) AS rank",
          "ts_headline('english', articles.body_plain, search_query, '#{HEADLINE_OPTIONS}') AS snippet"
        )
        .order(Arel.sql("rank DESC"), :position, :id)
    end

    def fuzzy
      return Article.none if @query.scan(/[[:alnum:]]/).size < FUZZY_MIN_LETTERS

      similarity = Article.sanitize_sql_array([ "word_similarity(?, articles.title)", @query ])
      scope
        .where("#{similarity} >= ?", FUZZY_THRESHOLD)
        .select("articles.*", "#{similarity} AS rank", "NULL AS snippet")
        .order(Arel.sql("rank DESC"), :position, :id)
    end
  end
end

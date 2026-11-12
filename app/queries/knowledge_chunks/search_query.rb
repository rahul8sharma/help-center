module KnowledgeChunks
  # Full-text search over a project's synced docs, headings weighted above text: every term
  # first, then any term (as Articles::SearchQuery does).
  class SearchQuery
    STRATEGIES = [ Articles::SearchQuery::ALL_TERMS, Articles::SearchQuery::ANY_TERMS ].freeze

    def initialize(project:, query:, limit: 4)
      @project = project
      @query = query.to_s.squish.first(255)
      @limit = limit
    end

    def call
      return [] if @query.empty?

      STRATEGIES.each do |tsquery|
        matches = search(tsquery).to_a
        return matches if matches.any?
      end
      []
    end

    private

    def search(tsquery)
      KnowledgeChunk.where(project_id: @project.id).includes(:knowledge_source)
        .joins(KnowledgeChunk.sanitize_sql_array([ "CROSS JOIN #{tsquery} AS search_query", @query ]))
        .where("knowledge_chunks.search_vector @@ search_query")
        .order(Arel.sql("ts_rank_cd(knowledge_chunks.search_vector, search_query) DESC"), :id)
        .limit(@limit)
    end
  end
end

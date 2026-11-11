module SearchQueries
  class Record < ApplicationService
    def initialize(project:, query:, source:, results_count:)
      @project = project
      @query = query
      @source = source
      @results_count = results_count
    end

    def call
      return if @query.blank?

      @project.search_queries.create!(query: @query.to_s.truncate(255, omission: ""), source: @source, results_count: @results_count)
    end
  end
end

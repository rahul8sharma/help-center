module SearchQueries
  # Logs what a widget visitor asked and how many articles answered it, for the project report.
  class Record < ApplicationService
    def initialize(project:, query:, results_count:)
      @project = project
      @query = query
      @results_count = results_count
    end

    def call
      return if @query.blank?

      @project.search_queries.create!(query: @query.to_s.truncate(255, omission: ""), results_count: @results_count)
    end
  end
end

module HelpCenter
  class SearchesController < BaseController
    def show
      @query = params[:q].to_s.squish
      @results = Articles::SearchQuery.new(project: @project, query: @query).call
      @search_query = SearchQueries::Record.call(project: @project, query: @query, source: :site, results_count: @results.size)
    end
  end
end

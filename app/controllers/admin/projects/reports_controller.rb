module Admin
  module Projects
    class ReportsController < BaseController
      def show
        authorize! :read, SearchQuery
        @top_terms = SearchQueries::TopTermsQuery.new(project: @project).call
        @unanswered_terms = SearchQueries::TopTermsQuery.new(project: @project, unanswered: true).call
        @feedback_scores = ::Articles::FeedbackScoresQuery.new(project: @project).call
        @contact_requests = @project.contact_requests.recent.limit(25)
        @conversations = @project.conversations.order(updated_at: :desc).limit(25)
      end
    end
  end
end

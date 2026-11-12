module Api
  module V1
    # The REST API, for the servers of the sites that use a project (never browsers: the
    # key is secret). Every request carries the project's API key as a Bearer token
    # (Settings > API key) and works on that project only. Responses and errors are JSON.
    class BaseController < ActionController::API
      include ActionController::HttpAuthentication::Token::ControllerMethods

      PER_PAGE = 25
      MAX_PER_PAGE = 100

      rate_limit to: 300, within: 1.minute, with: -> { render_error(:too_many_requests, "Too many requests: the limit is 300 a minute.") }
      before_action :authenticate

      rescue_from ActiveRecord::RecordNotFound do
        render_error(:not_found, "Not found.")
      end
      rescue_from ActionController::ParameterMissing, ActionController::BadRequest do |error|
        render_error(:bad_request, error.message)
      end

      private

      def authenticate
        @project = authenticate_with_http_token { |token, _options| Project.find_by_api_key(token) }
        if @project
          Current.actor = Actor.api
          return @project.record_api_use!
        end

        render_error(:unauthorized, "Missing or invalid API key. Send it as: Authorization: Bearer <API key>.")
      end

      # { data: [...], meta: { page:, per_page:, total_pages:, total_count: } } for a page of `relation`.
      def render_page(relation, &serialize)
        per_page = params.fetch(:per_page, PER_PAGE).to_i.clamp(1, MAX_PER_PAGE)
        pagination = Pagination.new(relation, page: params[:page], per_page: per_page)
        render json: {
          data: pagination.records.map(&serialize),
          meta: { page: pagination.page, per_page: per_page, total_pages: pagination.total_pages, total_count: pagination.total_count }
        }
      end

      def render_error(status, message, details: nil)
        render json: { error: { status: Rack::Utils.status_code(status), message: message, details: details }.compact }, status: status
      end

      def render_invalid(record)
        render_error(:unprocessable_content, record.errors.full_messages.to_sentence, details: record.errors.to_hash)
      end

      # A comma-separated or array `roles` param as role keys.
      def role_keys(value) = Widget::VerifyIdentity.normalize_roles(value.is_a?(Array) ? value : value.to_s.split(","))
    end
  end
end

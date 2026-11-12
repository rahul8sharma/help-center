module Api
  module V1
    # Any path under /api/v1 that isn't an endpoint (the catch-all route): a JSON 404, after the key check.
    class MissingController < BaseController
      def show
        render_error(:not_found, "No such endpoint: #{request.method} #{request.path}.")
      end
    end
  end
end

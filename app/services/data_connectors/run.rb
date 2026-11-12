module DataConnectors
  # Runs one lookup for a verified user on its connector. Raises Error when it can't.
  class Run < ApplicationService
    def initialize(query:, user_id:)
      @query = query
      @user_id = user_id
    end

    def call = @query.data_connector.runner.run(@query, @user_id)
  end
end

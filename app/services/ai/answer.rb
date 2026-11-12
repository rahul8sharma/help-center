module Ai
  # Answers one question: finds articles and doc sections for it, reads the visitor's own data
  # when they're verified (only lookups the model picks from the project's list, run by the app
  # for the verified user id), and streams the model's answer, yielding each new piece of text.
  class Answer < ApplicationService
    Result = Data.define(:text, :articles, :chunks, :lookups)
    Lookup = Data.define(:query, :rows, :error)

    # `user_id` must come from a verified identity (WidgetSession#verified?), never from the chat.
    def initialize(agent:, question:, history: [], user_id: nil, roles: [], client: agent.client, runner: DataConnectors::Run)
      @agent = agent
      @question = question
      @history = history
      @user_id = user_id.presence
      @roles = roles
      @client = client
      @runner = runner
    end

    def call(&on_text)
      knowledge = Retrieve.call(agent: @agent, question: @question, roles: @roles)
      lookups = @user_id ? look_up : []
      prompt = Prompt.new(agent: @agent, question: @question, knowledge:, lookups:, signed_in: @user_id.present?, history: @history)
      text = @client.stream(prompt.messages, &on_text)
      Result.new(text: text.strip, articles: knowledge.articles, chunks: knowledge.chunks, lookups:)
    end

    private

    def look_up
      queries = @agent.project.data_queries.enabled.ordered.includes(:data_connector).to_a
      PickLookups.call(client: @client, question: @question, queries:).map do |query|
        Lookup.new(query:, rows: @runner.call(query:, user_id: @user_id), error: nil)
      rescue DataConnectors::Error => e
        Lookup.new(query:, rows: [], error: e.message)
      end
    end
  end
end

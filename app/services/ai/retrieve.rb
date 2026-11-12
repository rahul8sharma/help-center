module Ai
  # The public knowledge a question may be answered from: the project's articles the visitor may
  # see (when the agent uses them) and sections of synced docs.
  class Retrieve < ApplicationService
    MAX_ARTICLES = 3
    MAX_CHUNKS = 4

    Knowledge = Data.define(:articles, :chunks)

    def initialize(agent:, question:, roles: [])
      @agent = agent
      @question = question
      @roles = roles
    end

    def call
      articles = @agent.use_articles? ? Articles::SearchQuery.new(project:, query: @question, roles: @roles, limit: MAX_ARTICLES).call.to_a : []
      Knowledge.new(articles:, chunks: KnowledgeChunks::SearchQuery.new(project:, query: @question, limit: MAX_CHUNKS).call)
    end

    private

    def project = @agent.project
  end
end

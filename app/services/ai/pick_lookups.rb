module Ai
  # Asks the model which of the project's data lookups a question needs, by their descriptions.
  # The model may only name lookups from the list (as JSON); anything else is ignored, so it can
  # never make up a lookup, write SQL or choose whose data is read.
  class PickLookups < ApplicationService
    def initialize(client:, question:, queries:)
      @client = client
      @question = question
      @queries = queries.index_by { |query| "lookup_#{query.id}" }
    end

    def call
      return [] if @queries.empty?

      reply = JSON.parse(@client.complete(messages, schema: schema))
      keys = reply.is_a?(Hash) ? Array(reply["lookups"]) : []
      keys.filter_map { |key| @queries[key] if key.is_a?(String) }.uniq
    rescue JSON::ParserError
      []
    end

    private

    def messages
      [ { role: "system", content: <<~PROMPT },
        You choose which lookups of a signed-in visitor's own account data are needed to answer their question.
        Reply with JSON like {"lookups": ["lookup_1"]}: only keys from this list, and an empty list when none apply.

        #{@queries.map { |key, query| "- #{key}: #{query.name}. #{query.description}" }.join("\n")}
      PROMPT
        { role: "user", content: @question } ]
    end

    def schema
      { type: "object", properties: { lookups: { type: "array", items: { type: "string", enum: @queries.keys } } },
        required: [ "lookups" ] }
    end
  end
end

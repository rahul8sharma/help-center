require "net/http"

module Ai
  # Talks to an OpenAI-compatible chat API: Ollama, Microsoft Foundry Local, LM Studio, Azure
  # OpenAI and the like. Only reads models and asks for text; it has no tools to call.
  class Client
    class Error < StandardError; end

    NETWORK_ERRORS = [ Net::OpenTimeout, Net::ReadTimeout, Net::WriteTimeout, SocketError, IOError, SystemCallError,
                       OpenSSL::SSL::SSLError ].freeze
    OPEN_TIMEOUT = 3
    # A local model may take a while to load before its first token.
    READ_TIMEOUT = 120
    TEMPERATURE = 0.2

    def initialize(endpoint_url:, model:, api_key: nil)
      @endpoint_url = endpoint_url
      @model = model
      @api_key = api_key
    end

    # The ids of the models the server offers.
    def models
      request(Net::HTTP::Get.new(uri("/models"), headers)) do |response|
        Array(JSON.parse(response.read_body)["data"]).filter_map { |model| model["id"] if model.is_a?(Hash) }
      end
    end

    # The reply as one string. With a JSON `schema`, the server is asked for JSON that matches it.
    def complete(messages, schema: nil)
      body = { model: @model, messages: messages, temperature: TEMPERATURE, stream: false }
      body[:response_format] = { type: "json_schema", json_schema: { name: "reply", schema: schema } } if schema
      request(post(body)) { |response| JSON.parse(response.read_body).dig("choices", 0, "message", "content").to_s }
    end

    # Streams the reply, yielding each new piece of text, and returns all of it.
    def stream(messages)
      text = +""
      request(post({ model: @model, messages: messages, temperature: TEMPERATURE, stream: true })) do |response|
        each_event(response) do |event|
          delta = event.dig("choices", 0, "delta", "content")
          # Not blank?: a model may send a space as a token of its own.
          next if delta.nil? || delta.empty?

          text << delta
          yield delta if block_given?
        end
      end
      text
    end

    private

    def uri(path) = URI("#{@endpoint_url}#{path}")

    def headers
      { "Content-Type" => "application/json", "Accept" => "application/json" }.tap do |headers|
        headers["Authorization"] = "Bearer #{@api_key}" if @api_key
      end
    end

    def post(body)
      Net::HTTP::Post.new(uri("/chat/completions"), headers).tap { |request| request.body = body.to_json }
    end

    def request(request)
      Net::HTTP.start(request.uri.host, request.uri.port, use_ssl: request.uri.scheme == "https",
                      open_timeout: OPEN_TIMEOUT, read_timeout: READ_TIMEOUT) do |http|
        http.request(request) do |response|
          raise Error, failure_message(response) unless response.is_a?(Net::HTTPSuccess)

          return yield(response)
        end
      end
    rescue *NETWORK_ERRORS => e
      # The host and port only: the address may carry credentials.
      raise Error, "Couldn't reach the model server at #{request.uri.host}:#{request.uri.port} (#{e.class.name.demodulize})."
    rescue JSON::ParserError
      raise Error, "The model server sent a reply that isn't JSON."
    end

    # Server-sent events: "data: {json}" lines, ending with "data: [DONE]".
    def each_event(response)
      buffer = +""
      response.read_body do |chunk|
        buffer << chunk
        while (line = buffer.slice!(/\A[^\n]*\n/))
          next unless line.start_with?("data:")

          data = line.delete_prefix("data:").strip
          yield JSON.parse(data) unless data.empty? || data == "[DONE]"
        end
      end
    end

    # Ollama and OpenAI put the reason in error (a string) or error.message.
    def failure_message(response)
      reason = error_reason(response.read_body.to_s)
      "The model server answered #{response.code}#{": #{reason.to_s.truncate(200)}" if reason.present?}."
    end

    def error_reason(body)
      error = JSON.parse(body)["error"]
      error.is_a?(Hash) ? error["message"] : error
    rescue JSON::ParserError, TypeError
      nil
    end
  end
end

require "rails_helper"

RSpec.describe Ai::Client do
  let(:reply) { [ 200, { "Content-Type" => "application/json" }, "{}" ] }
  let(:server) { FakeHttpServer.start { |_request| reply } }
  let(:client) { described_class.new(endpoint_url: "#{server.url}/v1", model: "phi4-mini", api_key:) }
  let(:api_key) { nil }
  let(:messages) { [ { role: "user", content: "hi" } ] }

  after { server.stop }

  def json(body) = [ 200, { "Content-Type" => "application/json" }, body.to_json ]

  def events(*lines) = [ 200, { "Content-Type" => "text/event-stream" }, lines.map { |line| "#{line}\n" } ]

  describe "#models" do
    let(:reply) { json(data: [ { id: "phi4-mini:latest" }, "junk", { id: "qwen2.5:7b" } ]) }

    it "lists the server's model ids", :aggregate_failures do
      expect(client.models).to eq([ "phi4-mini:latest", "qwen2.5:7b" ])
      expect(server.received.sole).to have_attributes(method: "GET", path: "/v1/models")
    end

    context "with an API key" do
      let(:api_key) { "sk-test" }

      it "sends it as a bearer token" do
        client.models
        expect(server.received.sole.headers["authorization"]).to eq("Bearer sk-test")
      end
    end

    it "sends no authorization without a key" do
      client.models
      expect(server.received.sole.headers).not_to have_key("authorization")
    end
  end

  describe "#complete" do
    let(:reply) { json(choices: [ { message: { content: "{\"lookups\":[]}" } } ]) }

    it "posts the messages and returns the reply's text", :aggregate_failures do
      expect(client.complete(messages)).to eq("{\"lookups\":[]}")
      request = server.received.sole
      expect(request).to have_attributes(method: "POST", path: "/v1/chat/completions")
      expect(request.json).to eq("model" => "phi4-mini", "messages" => [ { "role" => "user", "content" => "hi" } ],
                                 "temperature" => described_class::TEMPERATURE, "stream" => false)
    end

    it "asks for JSON matching a schema" do
      client.complete(messages, schema: { type: "object" })

      expect(server.received.sole.json["response_format"]).to eq(
        "type" => "json_schema", "json_schema" => { "name" => "reply", "schema" => { "type" => "object" } }
      )
    end

    context "when the reply has no text" do
      let(:reply) { json(choices: []) }

      it "is an empty string" do
        expect(client.complete(messages)).to eq("")
      end
    end
  end

  describe "#stream" do
    let(:reply) do
      events(": keep-alive", "", %(data: {"choices":[{"delta":{"role":"assistant"}}]}),
             %(data: {"choices":[{"delta":{"content":"Your booth is"}}]}), "", %(data: {"choices":[{"delta":{"content":""}}]}),
             %(data: {"choices":[{"delta":{"content":" "}}]}), %(data:{"choices":[{"delta":{"content":"B12."}}]}), "event: ping", "data: [DONE]")
    end

    it "yields each new piece of text and returns all of it", :aggregate_failures do
      pieces = []
      expect(client.stream(messages) { |piece| pieces << piece }).to eq("Your booth is B12.")
      expect(pieces).to eq([ "Your booth is", " ", "B12." ])
      expect(server.received.sole.json["stream"]).to be(true)
    end

    it "works without a block" do
      expect(client.stream(messages)).to eq("Your booth is B12.")
    end

    context "when an event is split across chunks" do
      let(:reply) { [ 200, { "Content-Type" => "text/event-stream" }, [ %(data: {"choices":[{"delta":{"con), %(tent":"Hi"}}]}\n), "data: [DONE]\n" ] ] }

      it "joins it before reading" do
        expect(client.stream(messages)).to eq("Hi")
      end
    end
  end

  describe "failures" do
    context "when the server refuses with an OpenAI-style error" do
      let(:reply) { [ 401, { "Content-Type" => "application/json" }, { error: { message: "Invalid API key" } }.to_json ] }

      it "raises with the reason" do
        expect { client.models }.to raise_error(described_class::Error, "The model server answered 401: Invalid API key.")
      end
    end

    context "when the server refuses with an Ollama-style error" do
      let(:reply) { [ 404, { "Content-Type" => "application/json" }, { error: "model \"x\" not found, try pulling it first" }.to_json ] }

      it "raises with the reason" do
        expect { client.complete(messages) }.to raise_error(described_class::Error, /answered 404: model "x" not found/)
      end
    end

    [ [ "plain text", "Bad gateway" ], [ "a JSON list", "[1]" ], [ "JSON without an error", "{}" ] ].each do |kind, body|
      context "when an error's body is #{kind}" do
        let(:reply) { [ 502, { "Content-Type" => "text/plain" }, body ] }

        it "raises with just the status" do
          expect { client.stream(messages) }.to raise_error(described_class::Error, "The model server answered 502.")
        end
      end
    end

    context "when the reply isn't JSON" do
      let(:reply) { [ 200, { "Content-Type" => "text/html" }, "<html>" ] }

      it "raises" do
        expect { client.models }.to raise_error(described_class::Error, "The model server sent a reply that isn't JSON.")
      end
    end

    it "raises when nothing is listening" do
      port = server.url[/\d+\z/]
      server.stop
      unreachable = described_class.new(endpoint_url: "http://127.0.0.1:#{port}/v1", model: "m")

      expect { unreachable.models }.to raise_error(described_class::Error, "Couldn't reach the model server at 127.0.0.1:#{port} (ECONNREFUSED).")
    end
  end
end

require "rails_helper"

RSpec.describe DataConnectors::Api do
  let(:reply) { [ 200, { "Content-Type" => "application/json" }, [ { number: "R1" }, { number: "R2" } ].to_json ] }
  let(:server) { FakeHttpServer.start { |_request| reply } }
  let(:connector) { build(:data_connector, :api, connection_url: "#{server.url}/api/", signing_secret: "a-signing-secret-of-32-characters") }
  let(:query) { build(:data_query, :api, data_connector: connector, statement: "/orders?user_id={user_id}") }
  let(:now) { Time.zone.local(2026, 11, 12, 9, 0, 0) }
  let(:api) { described_class.new(connector, clock: -> { now }) }

  after { server.stop }

  describe "#run" do
    it "GETs the lookup's path for the user, signed, and returns the rows", :aggregate_failures do
      expect(api.run(query, "42 & co")).to eq([ { "number" => "R1" }, { "number" => "R2" } ])

      request = server.received.sole
      expect(request).to have_attributes(method: "GET", path: "/api/orders?user_id=42%20%26%20co", body: "")
      expect(request.headers).to include(
        "x-help-center-user" => "42 & co", "x-help-center-timestamp" => now.to_i.to_s,
        "x-help-center-signature" => OpenSSL::HMAC.hexdigest("SHA256", "a-signing-secret-of-32-characters",
                                                              "#{now.to_i}.42 & co.GET /api/orders?user_id=42%20%26%20co")
      )
    end

    context "when the reply is a long list" do
      let(:reply) { [ 200, {}, Array.new(30) { |i| { n: i } }.to_json ] }

      it "keeps the first MAX_ROWS" do
        expect(api.run(query, "42").size).to eq(described_class::MAX_ROWS)
      end
    end

    context "when the reply is one object" do
      let(:reply) { [ 200, {}, { booth: "B12" }.to_json ] }

      it "is one row" do
        expect(api.run(query, "42")).to eq([ { "booth" => "B12" } ])
      end
    end

    {
      "isn't a success" => [ [ 403, {}, "{}" ], "The API answered 403." ],
      "isn't JSON" => [ [ 200, {}, "<html>" ], "The API's reply isn't JSON." ],
      "is too big" => [ [ 200, {}, "[#{'1,' * 120_000}1]" ], "The API's reply is too big." ]
    }.each do |what, (response, message)|
      context "when the reply #{what}" do
        let(:reply) { response }

        it "raises" do
          expect { api.run(query, "42") }.to raise_error(DataConnectors::Error, message)
        end
      end
    end

    it "needs a verified user id" do
      expect { api.run(query, nil) }.to raise_error(DataConnectors::Error, "Lookups need a verified user id.")
    end

    it "raises when the API can't be reached" do
      port = server.url[/\d+\z/]
      server.stop
      connector.connection_url = "http://127.0.0.1:#{port}"

      expect { api.run(query, "42") }.to raise_error(DataConnectors::Error, "Couldn't reach the API (ECONNREFUSED).")
    end
  end

  describe "#test!" do
    let(:reply) { [ 404, {}, "" ] }

    it "GETs the base address and says how it answered", :aggregate_failures do
      expect(described_class.new(connector).test!).to eq("The API answered 404.")
      expect(server.received.sole).to have_attributes(method: "GET", path: "/api/")
    end
  end
end

module DataConnectors
  # Runs DataQuery lookups as GET requests to the site's own API, signed so the site can trust
  # the request: X-Help-Center-Signature is the hex HMAC-SHA256 of "<timestamp>.<user id>.GET <path?query>"
  # with the connector's signing secret, so it can't be replayed on another path. Only GET (never a body),
  # no redirects, small bounded replies.
  class Api
    TIMEOUT = 3
    MAX_BYTES = 200_000
    MAX_ROWS = 20

    def initialize(connector, clock: -> { Time.current })
      @connector = connector
      @clock = clock
    end

    def test!
      response = get(@connector.connection_url, nil)
      "The API answered #{response.code}."
    end

    # The JSON reply as rows: an array's first MAX_ROWS items, or an object as one row.
    def run(query, user_id)
      raise Error, "Lookups need a verified user id." if user_id.blank?

      response = get("#{@connector.connection_url.chomp('/')}#{query.path_for(user_id)}", user_id.to_s)
      raise Error, "The API answered #{response.code}." unless response.is_a?(Net::HTTPSuccess)

      data = JSON.parse(response.body.to_s)
      data.is_a?(Array) ? data.first(MAX_ROWS) : [ data ]
    rescue JSON::ParserError
      raise Error, "The API's reply isn't JSON."
    end

    private

    def get(url, user_id)
      uri = URI(url)
      request = Net::HTTP::Get.new(uri, signature_headers(user_id, uri.request_uri))
      response = Net::HTTP.start(uri.host, uri.port, use_ssl: uri.scheme == "https", open_timeout: TIMEOUT, read_timeout: TIMEOUT) do |http|
        http.request(request)
      end
      raise Error, "The API's reply is too big." if response.body.to_s.bytesize > MAX_BYTES

      response
    rescue *Ai::Client::NETWORK_ERRORS => e
      raise Error, "Couldn't reach the API (#{e.class.name.demodulize})."
    end

    def signature_headers(user_id, path)
      timestamp = @clock.call.to_i.to_s
      { "Accept" => "application/json", "X-Help-Center-User" => user_id.to_s, "X-Help-Center-Timestamp" => timestamp,
        "X-Help-Center-Signature" => OpenSSL::HMAC.hexdigest("SHA256", @connector.signing_secret, "#{timestamp}.#{user_id}.GET #{path}") }
    end
  end
end

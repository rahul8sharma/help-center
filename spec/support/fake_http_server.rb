require "socket"

# A tiny HTTP server on 127.0.0.1 for specs of code that makes real Net::HTTP calls (the AI
# model client, data connector APIs, GitHub downloads). Each request is passed to the handler
# block as a Request; the block returns [status, headers, body], where body is a String, or an
# Array of strings written (and flushed) one by one, to stream server-sent events.
#
#   server = FakeHttpServer.start { |request| [ 200, { "Content-Type" => "application/json" }, "{}" ] }
#   server.url        # => "http://127.0.0.1:54321"
#   server.requests   # => the Requests received
#   server.stop
class FakeHttpServer
  Request = Data.define(:method, :path, :headers, :body) do
    def json = JSON.parse(body)
  end

  attr_reader :requests

  def self.start(&handler) = new(handler).tap(&:start)

  def initialize(handler)
    @handler = handler
    @requests = Queue.new
    @server = TCPServer.new("127.0.0.1", 0)
    @port = @server.addr[1]
  end

  def url = "http://127.0.0.1:#{@port}"

  def start
    @thread = Thread.new do
      loop do
        client = @server.accept
        handle(client)
      rescue IOError, Errno::EBADF
        break
      end
    end
  end

  def stop
    @server.close
    @thread&.join(1)
  end

  def received = Array.new(@requests.size) { @requests.pop }

  private

  def handle(client)
    request_line = client.gets.to_s
    method, path = request_line.split
    headers = {}
    while (line = client.gets) && line != "\r\n"
      name, value = line.split(":", 2)
      headers[name.downcase] = value.strip
    end
    body = client.read(headers["content-length"].to_i)
    request = Request.new(method:, path:, headers:, body:)
    @requests << request
    status, response_headers, response_body = @handler.call(request)
    client.write("HTTP/1.1 #{status} OK\r\n")
    response_headers.merge("Connection" => "close").each { |name, value| client.write("#{name}: #{value}\r\n") }
    client.write("\r\n")
    Array(response_body).each { |part| client.write(part) && client.flush }
  rescue Errno::EPIPE, Errno::ECONNRESET
    nil
  rescue StandardError => e
    # A broken handler answers 500 with the error, so the spec fails instead of hanging.
    client.write("HTTP/1.1 500 Internal Server Error\r\nConnection: close\r\n\r\n#{e.class}: #{e.message}")
  ensure
    client.close
  end
end

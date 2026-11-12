require "rails_helper"

RSpec.describe KnowledgeSources::GithubArchive do
  def tarball(files)
    io = StringIO.new
    Zlib::GzipWriter.wrap(io) do |gzip|
      Gem::Package::TarWriter.new(gzip) do |tar|
        tar.mkdir("acme-docs-abc123", 0o755)
        files.each { |path, text| tar.add_file_simple("acme-docs-abc123/#{path}", 0o644, text.bytesize) { |file| file.write(text) } }
      end
    end
    io.string
  end

  let(:archive) { tarball("README.md" => "# Docs", "docs/guide.md" => "Guide") }
  let(:reply) { ->(_request) { [ 200, { "Content-Type" => "application/gzip" }, archive ] } }
  let(:server) { FakeHttpServer.start { |request| reply.call(request) } }
  let(:source) { build(:knowledge_source, repository: "acme/docs", branch: "release/1.0", access_token: nil) }

  after { server.stop }

  def files(source = self.source)
    found = {}
    described_class.new(source, api: server.url).each_file { |path, entry| found[path] = entry.read }
    found
  end

  it "downloads the branch and yields each file's path inside the repository and contents", :aggregate_failures do
    expect(files).to eq("README.md" => "# Docs", "docs/guide.md" => "Guide")

    request = server.received.sole
    expect(request).to have_attributes(method: "GET", path: "/repos/acme/docs/tarball/release%2F1.0")
    expect(request.headers).to include("user-agent" => "help-center", "accept" => "application/vnd.github+json")
    expect(request.headers).not_to have_key("authorization")
  end

  context "with a token and a redirect to the download host" do
    let(:storage) { FakeHttpServer.start { |_request| [ 200, {}, archive ] } }
    let(:reply) { ->(_request) { [ 302, { "Location" => "#{storage.url}/download" }, "" ] } }

    after { storage.stop }

    it "follows it, sending the token only to the API", :aggregate_failures do
      source.access_token = "ghp_secret"

      expect(files.keys).to eq([ "README.md", "docs/guide.md" ])
      expect(server.received.sole.headers["authorization"]).to eq("Bearer ghp_secret")
      expect(storage.received.sole.headers).not_to have_key("authorization")
    end
  end

  [ "ftp://files.example.com/x.tgz", "http://exa mple.com" ].each do |location|
    context "when GitHub redirects to #{location}" do
      let(:reply) { ->(_request) { [ 302, { "Location" => location }, "" ] } }

      it "refuses to follow" do
        expect { files }.to raise_error(described_class::Error, "GitHub redirected somewhere that isn't a web address.")
      end
    end
  end

  context "when GitHub keeps redirecting" do
    let(:reply) { ->(_request) { [ 302, { "Location" => "#{server.url}/again" }, "" ] } }

    it "gives up" do
      expect { files }.to raise_error(described_class::Error, "GitHub redirected too many times.")
    end
  end

  {
    "404" => /GitHub can't find acme\/docs \(branch release\/1.0\)\. For a private repository, add a token\./,
    "401" => /GitHub refused the download \(401\)/,
    "403" => /GitHub refused the download \(403\)/,
    "500" => /GitHub answered 500\./
  }.each do |status, message|
    context "when GitHub answers #{status}" do
      let(:reply) { ->(_request) { [ status.to_i, {}, "" ] } }

      it "explains" do
        expect { files }.to raise_error(described_class::Error, message)
      end
    end
  end

  it "refuses a download that's too big" do
    stub_const("#{described_class}::MAX_BYTES", 10)

    expect { files }.to raise_error(described_class::Error, "The repository is bigger than 0 MB.")
  end

  context "when the download isn't an archive" do
    let(:archive) { "not a tarball" }

    it "raises" do
      expect { files }.to raise_error(described_class::Error, "GitHub's download isn't a readable archive.")
    end
  end

  it "raises when GitHub can't be reached" do
    port = server.url[/\d+\z/]
    server.stop

    expect { described_class.new(source, api: "http://127.0.0.1:#{port}").each_file { nil } }
      .to raise_error(described_class::Error, "Couldn't reach GitHub (ECONNREFUSED).")
  end

  it "uses GitHub's API by default" do
    expect(described_class::API).to eq("https://api.github.com")
  end
end

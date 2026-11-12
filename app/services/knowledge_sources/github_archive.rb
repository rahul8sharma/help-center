require "rubygems/package"

module KnowledgeSources
  # Downloads a GitHub repository's branch as a tarball (GET only) and yields each file's path
  # (without the archive's top folder) and contents.
  class GithubArchive
    API = "https://api.github.com"
    TIMEOUT = 10
    MAX_BYTES = 50.megabytes
    MAX_REDIRECTS = 2

    class Error < StandardError; end

    def initialize(source, api: API)
      @source = source
      @api = api
    end

    def each_file
      archive = download(URI("#{@api}/repos/#{@source.repository}/tarball/#{ERB::Util.url_encode(@source.branch)}"))
      Gem::Package::TarReader.new(Zlib::GzipReader.new(StringIO.new(archive))) do |tar|
        tar.each do |entry|
          next unless entry.file?

          yield entry.full_name.split("/", 2).last, entry
        end
      end
    rescue Zlib::Error, Gem::Package::Error
      raise Error, "GitHub's download isn't a readable archive."
    end

    private

    def download(uri, redirects = 0)
      response = Net::HTTP.start(uri.host, uri.port, use_ssl: uri.scheme == "https", open_timeout: TIMEOUT, read_timeout: TIMEOUT * 6) do |http|
        http.request(Net::HTTP::Get.new(uri, headers(uri)))
      end
      case response
      when Net::HTTPRedirection
        raise Error, "GitHub redirected too many times." if redirects >= MAX_REDIRECTS

        location = URI(response["location"].to_s)
        raise Error, "GitHub redirected somewhere that isn't a web address." unless location.is_a?(URI::HTTP)

        download(location, redirects + 1)
      when Net::HTTPSuccess
        raise Error, "The repository is bigger than #{MAX_BYTES / 1.megabyte} MB." if response.body.bytesize > MAX_BYTES

        response.body
      else
        raise Error, failure(response)
      end
    rescue URI::InvalidURIError
      raise Error, "GitHub redirected somewhere that isn't a web address."
    rescue *Ai::Client::NETWORK_ERRORS => e
      raise Error, "Couldn't reach GitHub (#{e.class.name.demodulize})."
    end

    # The token goes only to GitHub's API, not to the storage host a download redirects to.
    def headers(uri)
      { "Accept" => "application/vnd.github+json", "User-Agent" => "help-center" }.tap do |headers|
        headers["Authorization"] = "Bearer #{@source.access_token}" if @source.access_token && same_origin?(uri, URI(@api))
      end
    end

    def same_origin?(uri, other) = [ uri.scheme, uri.host, uri.port ] == [ other.scheme, other.host, other.port ]

    def failure(response)
      case response.code
      when "404" then "GitHub can't find #{@source.repository} (branch #{@source.branch}). For a private repository, add a token."
      when "401", "403" then "GitHub refused the download (#{response.code}). Check the token can read this repository's contents."
      else "GitHub answered #{response.code}."
      end
    end
  end
end

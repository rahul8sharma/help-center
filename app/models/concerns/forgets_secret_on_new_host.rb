# A saved secret (an API key, a signing secret) stays bound to the host it was entered for: when
# the address moves to another scheme, host or port and no new secret is typed, the secret is
# cleared, so it can't be sent to a server of the editor's choosing just by changing the address.
module ForgetsSecretOnNewHost
  extend ActiveSupport::Concern

  class_methods do
    def forgets_secret_on_new_host(secret, url:)
      before_validation do
        next unless will_save_change_to_attribute?(url) && !will_save_change_to_attribute?(secret)
        next if (was = attribute_in_database(url)).nil? || ForgetsSecretOnNewHost.origin(was) == ForgetsSecretOnNewHost.origin(self[url])

        self[secret] = nil
      end
    end
  end

  def self.origin(url)
    uri = URI.parse(url.to_s)
    [ uri.scheme, uri.host, uri.port ]
  rescue URI::InvalidURIError
    nil
  end
end

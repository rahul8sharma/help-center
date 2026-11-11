module Widget
  # Intercom-style identity verification: the host app's server signs the
  # user id with the project's identity secret, so a visitor can't claim to be
  # someone else just by editing the page.
  class VerifyIdentity < ApplicationService
    def initialize(project:, user_id:, user_hash:)
      @project = project
      @user_id = user_id.to_s
      @user_hash = user_hash.to_s
    end

    def call
      return false if @user_id.empty? || @user_hash.empty?

      expected = OpenSSL::HMAC.hexdigest("SHA256", @project.identity_secret, @user_id)
      ActiveSupport::SecurityUtils.secure_compare(expected, @user_hash)
    end
  end
end

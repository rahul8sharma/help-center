module Widget
  # Intercom-style identity verification: the host app's server signs the
  # user id (and the visitor's role keys, when it sends any) with the project's
  # identity secret, so a visitor can't claim to be someone else, or to have a
  # role they don't, just by editing the page.
  class VerifyIdentity < ApplicationService
    # Role keys as they are signed: trimmed, lowercased, valid keys only (no "|" or ","), unique and sorted.
    def self.normalize_roles(roles) = Array(roles).map { |role| role.to_s.strip.downcase }.grep(Role::KEY_FORMAT).uniq.sort

    # What the host app's server computes and passes to HelpCenter("identify", { userHash: }):
    # HMAC-SHA256 of the user id, or of "<user id>|<role,role>" when it sends roles.
    def self.user_hash(project:, user_id:, roles: [])
      roles = normalize_roles(roles)
      message = roles.empty? ? user_id.to_s : "#{user_id}|#{roles.join(",")}"
      OpenSSL::HMAC.hexdigest("SHA256", project.identity_secret, message)
    end

    def initialize(project:, user_id:, user_hash:, roles: [])
      @project = project
      @user_id = user_id.to_s
      @user_hash = user_hash.to_s
      @roles = roles
    end

    def call
      # A user id of only spaces is no user id (WidgetSession keeps it as nil).
      return false if @user_id.blank? || @user_hash.empty?
      # "|" separates the id from the roles in the signed message; allowing it in ids would let
      # the hash for user "42|admin" pass as user "42" with the admin role.
      return false if @user_id.include?("|")

      expected = self.class.user_hash(project: @project, user_id: @user_id, roles: @roles)
      ActiveSupport::SecurityUtils.secure_compare(expected, @user_hash)
    end
  end
end

# Who is using the widget, carried between widget pages as a signed token
# (the widget runs in a third-party iframe, where browsers may block cookies).
class WidgetSession
  VISITOR_FORMAT = /\A[A-Za-z0-9-]{16,64}\z/
  PURPOSE = "widget_session"

  attr_reader :project_id, :visitor_token, :user_id, :name, :email, :roles

  def self.verifier = Rails.application.message_verifier(PURPOSE)

  def self.from_token(token, project:)
    data = verifier.verified(token.to_s, purpose: PURPOSE)
    new(**data.symbolize_keys) if data.is_a?(Hash) && data["project_id"] == project.id
  rescue ArgumentError
    nil
  end

  # `roles` are role keys, kept only for a verified visitor (their userHash covers them).
  def initialize(project_id:, visitor_token:, user_id: nil, name: nil, email: nil, verified: false, roles: [])
    @project_id = project_id
    @visitor_token = visitor_token
    @user_id = user_id.presence
    @name = name.presence
    @email = email.presence
    @verified = verified
    @roles = verified ? Array(roles) : []
  end

  def verified? = @verified

  # Who counts as one person for PopupView: the verified user across devices, else this browser.
  def viewer_key = verified? ? "user:#{user_id}" : "visitor:#{visitor_token}"

  def to_token
    self.class.verifier.generate(
      { "project_id" => project_id, "visitor_token" => visitor_token, "user_id" => user_id,
        "name" => name, "email" => email, "verified" => verified?, "roles" => roles },
      purpose: PURPOSE
    )
  end
end

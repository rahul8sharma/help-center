module Widget
  # The viewer's single, ongoing conversation with this project's bot: a verified user's own (across
  # browsers, and never shown to whoever uses the browser next), else this browser's.
  class OpenConversation < ApplicationService
    def initialize(project:, session:, page_url: nil)
      @project = project
      @session = session
      @page_url = page_url
    end

    def call
      conversation = conversations.find_by(viewer: @session.viewer_key) ||
        # Two first messages at once: the unique index decides, the loser finds the winner's row.
        conversations.create_or_find_by!(viewer: @session.viewer_key)
      conversation.update!(changed_attributes)
      conversation
    end

    private

    def conversations = @project.conversations

    # Blank values keep what the conversation already knows. The user id and its
    # verified flag always change together, so an unverified claim can't inherit
    # an earlier verification.
    def changed_attributes
      attributes = { user_name: @session.name, user_email: @session.email, page_url: @page_url.to_s.first(2_000) }.compact_blank
      attributes.merge!(external_user_id: @session.user_id, identity_verified: @session.verified?) if @session.user_id
      attributes
    end
  end
end

module Widget
  class ResolveConversation < ApplicationService
    REPLY = "Great, glad that helped! Ask me anything else whenever you need."

    def initialize(conversation:, clock: Time)
      @conversation = conversation
      @clock = clock
    end

    def call
      Conversation.transaction do
        @conversation.update!(resolved_at: @clock.current)
        @conversation.messages.create!(role: :bot, body: REPLY)
      end
    end
  end
end

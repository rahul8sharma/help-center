# Emails a visitor a teammate's reply they haven't seen a few minutes on, as Intercom does, so a
# visitor who left the page still gets the answer. One email per burst of replies: only for the
# latest, and only if the visitor hasn't read it.
class ChatReplyNotificationJob < ApplicationJob
  WAIT = 3.minutes

  queue_as :default
  discard_on ActiveJob::DeserializationError # the chat was deleted

  def perform(message)
    chat = message.chat
    return unless chat.email && chat.unread_by_visitor? && chat.last_agent_message_at.to_i == message.created_at.to_i

    ChatMailer.with(message:).reply.deliver_now
  end
end

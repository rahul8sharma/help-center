# Streams the AI agent's answer into a pending message (Ai::ReplyToMessage).
class AiAnswerJob < ApplicationJob
  queue_as :default
  discard_on ActiveJob::DeserializationError # the conversation was deleted

  def perform(message, user_id: nil, roles: [])
    Ai::ReplyToMessage.call(message:, user_id:, roles:)
  end
end

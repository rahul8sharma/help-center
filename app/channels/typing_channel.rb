# "… is typing" in a chat, both ways. Nothing is stored: each side sends `typing` as it types and
# the other side shows it for a few seconds. The token (TypingChannel.token) is signed for one chat
# and one side, and carries the name the other side sees, so a visitor can only follow their own chat.
class TypingChannel < ApplicationCable::Channel
  SIDES = %w[visitor team].freeze

  def self.verifier = Rails.application.message_verifier("chat_typing")

  # side: "visitor" or "team"; name: who the other side sees typing.
  def self.token(chat, side, name:) = verifier.generate([ chat.id, side, name ], purpose: :typing)

  def self.stream(chat_id, side) = "chat_typing:#{chat_id}:#{side}"

  def subscribed
    @chat_id, @side, @name = self.class.verifier.verified(params[:token].to_s, purpose: :typing)
    return reject unless @chat_id && SIDES.include?(@side)

    # Each side listens for the other's typing.
    stream_from self.class.stream(@chat_id, @side)
  end

  def typing
    other = @side == "visitor" ? "team" : "visitor"
    ActionCable.server.broadcast(self.class.stream(@chat_id, other), { name: @name })
  end
end

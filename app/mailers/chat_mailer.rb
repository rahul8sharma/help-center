# Chat emails: `started` tells the project's support inbox a visitor is waiting (replies go to the
# visitor); `reply` sends a visitor the teammate replies they missed (ChatReplyNotificationJob).
class ChatMailer < ApplicationMailer
  def started
    @chat = params.fetch(:chat)
    @project = @chat.project
    mail(to: @project.support_email, reply_to: (email_address_with_name(@chat.email, @chat.name) if @chat.email),
         subject: "[#{@project.name}] New chat from #{@chat.display_name}")
  end

  def reply
    @message = params.fetch(:message)
    @chat = @message.chat
    @project = @chat.project
    # Everything the team wrote since the visitor last read the chat.
    @replies = @chat.messages.by_teammate.where(created_at: (@chat.visitor_last_read_at || @chat.created_at)..)
    mail(to: email_address_with_name(@chat.email, @chat.name), reply_to: @project.support_email,
         from: email_address_with_name(Mail::Address.new(self.class.default[:from]).address, @project.name),
         subject: "#{@message.teammate&.first_name || @project.name} replied to your chat with #{@project.name}")
  end
end

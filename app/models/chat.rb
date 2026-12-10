# A live chat between a widget visitor (the Support tab) and the support team (the Inbox), like an
# Intercom conversation. A visitor has at most one open chat per project; either side can end it,
# and the visitor can then rate it. Assigning it to a teammate makes it theirs: only they can reply,
# hand it on, unassign or close it (repliable_by?), though anyone can add an internal note.
#
# Both sides update live: every change broadcasts a Turbo page refresh to the Inbox ("inbox") and
# to the visitor's chat page ([chat, :visitor]), which re-render by morphing.
class Chat < ApplicationRecord
  RATINGS = { 1 => [ "😞", "Bad" ], 2 => [ "😐", "OK" ], 3 => [ "😃", "Great" ] }.freeze
  PREVIEW_LIMIT = 160
  # A closed chat stays on the visitor's Support tab this long (to rate it, or read how it ended).
  RECENT_WINDOW = 1.day
  # The Inbox's views of the open and closed chats.
  VIEWS = { "mine" => "Your inbox", "unassigned" => "Unassigned", "open" => "All open", "closed" => "Closed" }.freeze

  attribute :first_message, :string

  belongs_to :project
  belongs_to :contact, optional: true
  belongs_to :assignee, class_name: "Teammate", optional: true
  has_many :messages, -> { chronological }, class_name: "ChatMessage", dependent: :delete_all, inverse_of: :chat
  has_many :tickets, dependent: :destroy

  enum :status, { open: "open", closed: "closed" }, validate: true
  enum :closed_by, { visitor: "visitor", teammate: "teammate" }, prefix: :closed_by, validate: { allow_nil: true }

  normalizes :name, with: ->(name) { name.squish.presence }
  normalizes :email, with: ->(email) { email.strip.downcase.presence }

  validates :viewer, :visitor_token, presence: true
  validates :name, length: { maximum: 120 }
  validates :email, length: { maximum: 255 }, format: { with: URI::MailTo::EMAIL_REGEXP }, allow_nil: true
  # A visitor who isn't signed in leaves an email, so the team can answer after they've gone.
  validates :email, presence: { message: "is needed so we can reply if you leave" }, on: :create, unless: :identity_verified?
  validates :first_message, presence: { message: "can't be blank" }, length: { maximum: ChatMessage::BODY_LIMIT }, on: :create
  validates :rating, inclusion: { in: RATINGS.keys }, allow_nil: true

  after_commit :broadcast_refreshes

  scope :recent_first, -> { order(priority: :desc, last_message_at: :desc, id: :desc) }
  scope :unread_by_team, -> { where("chats.last_visitor_message_at > COALESCE(chats.agent_last_read_at, '-infinity')") }
  scope :in_view, ->(view, teammate) {
    case view
    when "mine" then open.where(assignee: teammate)
    when "unassigned" then open.where(assignee_id: nil)
    when "closed" then closed
    else open
    end
  }
  scope :matching, ->(term) {
    pattern = "%#{sanitize_sql_like(term.to_s.strip)}%"
    where("chats.name ILIKE :pattern OR chats.email ILIKE :pattern OR chats.external_user_id ILIKE :pattern", pattern:)
      .or(where(id: ChatMessage.where("chat_messages.body ILIKE ?", pattern).select(:chat_id)))
  }

  # Starts a visitor's chat with their first message, and lets the project's support inbox know by email.
  # Returns the chat, unsaved with errors when the message or email is missing.
  def self.start(project:, session:, attributes:, page_url: nil, now: Time.current)
    verified = session.verified?
    chat = project.chats.new(
      viewer: session.viewer_key, visitor_token: session.visitor_token, identity_verified: verified,
      external_user_id: (session.user_id if verified), contact: (project.contacts.find_by(external_id: session.user_id) if verified),
      name: session.name || attributes[:name], email: session.email || attributes[:email], page_url: page_url,
      first_message: attributes[:message], last_message_at: now
    )
    return chat unless chat.valid?

    transaction do
      chat.save!
      chat.post!(author: "visitor", body: chat.first_message, now: now)
    end
    ChatMailer.with(chat:).started.deliver_later if project.support_email
    chat
  end

  def display_name = name || email || "Visitor"

  # For EmailVariables, in saved replies.
  def as_contact = Contact.new(name: name, email: email, external_id: external_user_id.to_s)

  # Open, and unassigned or assigned to this teammate.
  def repliable_by?(teammate) = open? && (assignee_id.nil? || assignee_id == teammate.id)

  def unread_by_team? = last_visitor_message_at.present? && (agent_last_read_at.nil? || last_visitor_message_at > agent_last_read_at)

  def unread_by_visitor? = last_agent_message_at.present? && (visitor_last_read_at.nil? || last_agent_message_at > visitor_last_read_at)

  # The visitor's "Seen" under their last message.
  def seen_by_team? = last_visitor_message_at.present? && !unread_by_team?

  # Writes a message and moves the chat on. A teammate's first reply to an unassigned chat assigns it
  # to them, so nobody else picks it up; a visitor's message is read as they write it, and so on.
  def post!(author:, body:, teammate: nil, now: Time.current)
    message = transaction do
      message = messages.create!(author:, body:, teammate:)
      case message.author
      when "visitor"
        assign_attributes(last_message_at: now, last_visitor_message_at: now, visitor_last_read_at: now, preview: body.squish.first(PREVIEW_LIMIT))
      when "teammate"
        assign_attributes(last_message_at: now, last_agent_message_at: now, agent_last_read_at: now, preview: body.squish.first(PREVIEW_LIMIT))
        take_on_reply(teammate)
      end
      self.updated_at = now
      save!
      message
    end
    ChatReplyNotificationJob.set(wait: ChatReplyNotificationJob::WAIT).perform_later(message) if message.by_teammate? && email
    message
  end

  # Assigns it to `to` (nil unassigns). Only while it's unassigned or `by`'s own; the row lock stops
  # two teammates taking the same chat at once.
  def assign!(to:, by:)
    with_lock do
      next false if !repliable_by?(by) || to&.id == assignee_id

      update!(assignee: to)
      record_event!(assignment_text(to, by), by)
      true
    end
  end

  # `by` is a teammate, or :visitor when the visitor ends it.
  def close!(by:, now: Time.current)
    with_lock do
      next false unless by == :visitor ? open? : repliable_by?(by)

      update!(status: :closed, closed_at: now, closed_by: by == :visitor ? "visitor" : "teammate")
      by == :visitor ? record_event!("#{display_name} ended the chat") : record_event!("#{by.name} closed the chat", by)
      true
    end
  end

  # Not when it's someone else's, or when the visitor has since started another chat.
  def reopen!(by:)
    with_lock do
      next false if open? || (assignee_id && assignee_id != by.id) || project.chats.open.exists?(viewer:)

      update!(status: :open, closed_at: nil, closed_by: nil)
      record_event!("#{by.name} reopened the chat", by)
      true
    end
  end

  def prioritize!(value, by:)
    return false if priority == value

    update!(priority: value)
    record_event!("#{by.name} #{value ? "marked the chat as priority" : "removed the priority"}", by)
    true
  end

  # The visitor's rating, once it's closed.
  def rate!(score, now: Time.current)
    return false unless closed? && RATINGS.key?(score.to_i)

    update!(rating: score.to_i, rated_at: now)
  end

  # Read receipts. Written only when there is something new to read, and broadcast to the other side
  # only then, so the two sides' refreshes can't set each other off forever.
  def mark_read_by_team!(now = Time.current)
    return unless unread_by_team?

    update_column(:agent_last_read_at, now)
    broadcast_refresh_later_to(self, :visitor)
  end

  def mark_read_by_visitor!(now = Time.current)
    return unless unread_by_visitor?

    update_column(:visitor_last_read_at, now)
    broadcast_refresh_later_to(:inbox)
  end

  # Files a ticket from the chat for the engineering team, noted in its history. Returns the ticket,
  # unsaved with errors when it isn't valid.
  def file_ticket(attributes, by:)
    ticket = tickets.new(attributes) { |new_ticket| new_ticket.teammate = by }
    return ticket unless ticket.valid?

    transaction do
      ticket.save!
      record_event!("#{by.name} created #{ticket.type_name} ticket #{ticket.number}: #{ticket.title}", by)
      touch
    end
    ticket
  end

  # Still shown on the visitor's Support tab.
  def current?(now = Time.current) = open? || closed_at > now - RECENT_WINDOW

  private

  def take_on_reply(teammate)
    return if assignee_id

    self.assignee = teammate
    record_event!("#{teammate.name} replied and took the chat", teammate)
  end

  def record_event!(text, teammate = nil) = messages.create!(author: "event", body: text, teammate: teammate)

  def assignment_text(to, by)
    if to.nil? then "#{by.name} unassigned the chat"
    elsif to == by then "#{by.name} assigned the chat to themselves"
    else "#{by.name} assigned the chat to #{to.name}"
    end
  end

  def broadcast_refreshes
    broadcast_refresh_later_to(:inbox)
    broadcast_refresh_later_to(self, :visitor)
  end
end

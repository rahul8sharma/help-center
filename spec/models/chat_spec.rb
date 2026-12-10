require "rails_helper"

RSpec.describe Chat do
  subject(:chat) { build(:chat) }

  let(:teammate) { create(:teammate, name: "Priya Shah") }
  let(:other_teammate) { create(:teammate, name: "Omar Ali") }

  describe "associations" do
    it { is_expected.to belong_to(:project) }
    it { is_expected.to belong_to(:contact).optional }
    it { is_expected.to belong_to(:assignee).class_name("Teammate").optional }
    it { is_expected.to have_many(:messages).class_name("ChatMessage").dependent(:delete_all).inverse_of(:chat) }
    it { is_expected.to have_many(:tickets).dependent(:destroy) }

    it "orders messages by creation time, then id" do
      chat.save!
      later = create(:chat_message, chat:, created_at: 1.minute.from_now)
      earlier = 1.minute.ago
      first, second = Array.new(2) { create(:chat_message, chat:, created_at: earlier) }
      expect(chat.messages.reload).to eq([ first, second, later ])
    end
  end

  describe "enums" do
    it { is_expected.to define_enum_for(:status).with_values(open: "open", closed: "closed").backed_by_column_of_type(:string).validating }

    it do
      expect(chat).to define_enum_for(:closed_by).with_values(visitor: "visitor", teammate: "teammate")
        .backed_by_column_of_type(:string).with_prefix(:closed_by).validating(allowing_nil: true)
    end
  end

  describe "validations" do
    it { is_expected.to validate_presence_of(:viewer) }
    it { is_expected.to validate_presence_of(:visitor_token) }
    it { is_expected.to validate_length_of(:name).is_at_most(120) }
    it { is_expected.to validate_length_of(:first_message).is_at_most(ChatMessage::BODY_LIMIT).on(:create) }
    it { is_expected.to validate_inclusion_of(:rating).in_array(described_class::RATINGS.keys).allow_nil }

    it "is valid as built by the factory" do
      expect(chat).to be_valid
    end

    it "needs an email from an unverified visitor when it starts" do
      chat.email = nil
      aggregate_failures do
        expect(chat).not_to be_valid
        expect(chat.errors[:email]).to include("is needed so we can reply if you leave")
      end
    end

    it "doesn't need an email from a verified visitor" do
      expect(build(:chat, :verified, email: nil)).to be_valid
    end

    it "doesn't ask for the email again once the chat exists" do
      chat.save!
      chat.email = nil
      expect(chat).to be_valid
    end

    it "rejects a malformed or overlong email" do
      aggregate_failures do
        expect(build(:chat, email: "not-an-email")).not_to be_valid
        expect(build(:chat, email: "#{"a" * 250}@example.com")).not_to be_valid
      end
    end

    it "needs the first message when it starts" do
      chat.first_message = " "
      aggregate_failures do
        expect(chat).not_to be_valid
        expect(chat.errors[:first_message]).to include("can't be blank")
      end
    end
  end

  describe "normalization" do
    it "squishes the name and lowercases the email" do
      chat = build(:chat, name: "  Jane   Doe ", email: " Jane@Example.COM ")
      aggregate_failures do
        expect(chat.name).to eq("Jane Doe")
        expect(chat.email).to eq("jane@example.com")
      end
    end

    it "turns a blank name and email into nil" do
      chat = build(:chat, name: "  ", email: " ")
      aggregate_failures do
        expect(chat.name).to be_nil
        expect(chat.email).to be_nil
      end
    end
  end

  describe "broadcasts" do
    before { allow(Turbo::StreamsChannel).to receive(:broadcast_refresh_later_to) }

    it "refreshes the Inbox and the visitor's page after every commit" do
      chat.save!
      aggregate_failures do
        expect(Turbo::StreamsChannel).to have_received(:broadcast_refresh_later_to).with(:inbox, request_id: nil)
        expect(Turbo::StreamsChannel).to have_received(:broadcast_refresh_later_to).with(chat, :visitor, request_id: nil)
      end
    end
  end

  describe "scopes" do
    describe ".recent_first" do
      it "puts priority chats first, then the latest message, then the newest id" do
        now = Time.current
        old = create(:chat, last_message_at: now - 2.hours)
        tied_first = create(:chat, last_message_at: now - 1.hour)
        tied_second = create(:chat, last_message_at: now - 1.hour)
        urgent = create(:chat, priority: true, last_message_at: now - 3.hours)
        expect(described_class.recent_first).to eq([ urgent, tied_second, tied_first, old ])
      end
    end

    describe ".unread_by_team" do
      it "finds chats with a visitor message newer than the team's last read" do
        now = Time.current
        never_read = create(:chat, last_visitor_message_at: now)
        read_before = create(:chat, last_visitor_message_at: now, agent_last_read_at: now - 1.minute)
        create(:chat, last_visitor_message_at: now, agent_last_read_at: now)
        create(:chat, last_visitor_message_at: nil)
        expect(described_class.unread_by_team).to contain_exactly(never_read, read_before)
      end
    end

    describe ".in_view" do
      let!(:mine) { create(:chat, assignee: teammate) }
      let!(:theirs) { create(:chat, assignee: other_teammate) }
      let!(:unassigned) { create(:chat) }
      let!(:closed) { create(:chat, :closed) }

      it "filters by the Inbox view" do
        aggregate_failures do
          expect(described_class.in_view("mine", teammate)).to contain_exactly(mine)
          expect(described_class.in_view("unassigned", teammate)).to contain_exactly(unassigned)
          expect(described_class.in_view("closed", teammate)).to contain_exactly(closed)
          expect(described_class.in_view("open", teammate)).to contain_exactly(mine, theirs, unassigned)
        end
      end

      it "shows all open chats for an unknown or missing view" do
        aggregate_failures do
          expect(described_class.in_view("bogus", teammate)).to contain_exactly(mine, theirs, unassigned)
          expect(described_class.in_view(nil, nil)).to contain_exactly(mine, theirs, unassigned)
        end
      end
    end

    describe ".matching" do
      let!(:by_name) { create(:chat, name: "Grace Hopper", email: "grace@example.com") }
      let!(:by_user) { create(:chat, :verified, name: nil, email: nil, external_user_id: "EXH-42") }
      let!(:by_message) { create(:chat, name: "Alan", email: "alan@example.com") }

      before { create(:chat_message, chat: by_message, body: "My booth is 50% done") }

      it "matches the name, email, user id or a message, ignoring case and surrounding space" do
        aggregate_failures do
          expect(described_class.matching(" hopper ")).to contain_exactly(by_name)
          expect(described_class.matching("GRACE@")).to contain_exactly(by_name)
          expect(described_class.matching("exh-4")).to contain_exactly(by_user)
          expect(described_class.matching("booth")).to contain_exactly(by_message)
        end
      end

      it "treats LIKE wildcards literally" do
        aggregate_failures do
          expect(described_class.matching("50%")).to contain_exactly(by_message)
          expect(described_class.matching("%")).to contain_exactly(by_message)
          expect(described_class.matching("_lan")).to be_empty
        end
      end

      it "matches everything for a blank or nil term" do
        expect(described_class.matching(nil)).to contain_exactly(by_name, by_user, by_message)
      end
    end
  end

  describe ".start" do
    let(:project) { create(:project) }
    let(:now) { Time.zone.parse("2026-12-01 10:00") }
    let(:attributes) { { name: "Jane Doe", email: "Jane@Example.com", message: "  My badge won't download.  " } }

    def session(**identity)
      WidgetSession.new(project_id: project.id, visitor_token: WidgetHelpers::VISITOR, **identity)
    end

    it "starts an unverified visitor's chat with their first message and emails the support inbox" do
      chat = nil
      expect {
        chat = described_class.start(project:, session: session, attributes:, page_url: "https://portal.example.com/badges", now:)
      }.to have_enqueued_mail(ChatMailer, :started)

      aggregate_failures do
        expect(chat).to be_persisted
        expect(chat).to have_attributes(
          project:, viewer: "visitor:#{WidgetHelpers::VISITOR}", visitor_token: WidgetHelpers::VISITOR,
          identity_verified: false, external_user_id: nil, contact: nil, name: "Jane Doe", email: "jane@example.com",
          page_url: "https://portal.example.com/badges", last_message_at: now, last_visitor_message_at: now,
          visitor_last_read_at: now, preview: "My badge won't download.", status: "open"
        )
        expect(chat.messages.sole).to have_attributes(author: "visitor", body: "My badge won't download.")
      end
    end

    it "takes a verified visitor's identity and contact from the session" do
      contact = create(:contact, project:, external_id: "user-7")
      chat = described_class.start(
        project:, session: session(user_id: "user-7", name: "Ada Lovelace", email: "ada@example.com", verified: true),
        attributes: { name: "Someone Else", email: "else@example.com", message: "Hello" }
      )

      aggregate_failures do
        expect(chat).to be_persisted
        expect(chat).to have_attributes(viewer: "user:user-7", identity_verified: true, external_user_id: "user-7",
                                        contact:, name: "Ada Lovelace", email: "ada@example.com", page_url: nil)
      end
    end

    it "starts a verified visitor's chat without a contact or email" do
      chat = described_class.start(project:, session: session(user_id: "user-8", verified: true), attributes: { message: "Hi" })

      aggregate_failures do
        expect(chat).to be_persisted
        expect(chat).to have_attributes(contact: nil, email: nil, name: nil, external_user_id: "user-8")
      end
    end

    it "ignores an unverified session's user id" do
      create(:contact, project:, external_id: "user-9")
      chat = described_class.start(project:, session: session(user_id: "user-9"), attributes:)

      expect(chat).to have_attributes(external_user_id: nil, contact: nil, identity_verified: false)
    end

    it "returns the unsaved chat with errors when the message or email is missing" do
      chat = nil
      expect {
        chat = described_class.start(project:, session: session, attributes: { message: "" })
      }.not_to have_enqueued_mail(ChatMailer, :started)

      aggregate_failures do
        expect(chat).not_to be_persisted
        expect(chat.errors.attribute_names).to contain_exactly(:email, :first_message)
        expect(ChatMessage.count).to eq(0)
      end
    end

    it "doesn't send an email when the project has no support inbox" do
      project.update!(support_email: nil)
      chat = nil
      expect {
        chat = described_class.start(project:, session: session, attributes:)
      }.not_to have_enqueued_mail(ChatMailer, :started)
      expect(chat).to be_persisted
    end
  end

  describe "#display_name" do
    it "prefers the name, then the email, then a placeholder" do
      aggregate_failures do
        expect(build(:chat, name: "Jane").display_name).to eq("Jane")
        expect(build(:chat, name: nil, email: "jane@example.com").display_name).to eq("jane@example.com")
        expect(build(:chat, name: nil, email: nil).display_name).to eq("Visitor")
      end
    end
  end

  describe "#as_contact" do
    it "gives an unsaved contact with the visitor's details" do
      contact = build(:chat, :verified, external_user_id: "user-3").as_contact
      aggregate_failures do
        expect(contact).to be_a(Contact).and be_new_record
        expect(contact).to have_attributes(name: "Jane Doe", email: "jane@example.com", external_id: "user-3")
      end
    end

    it "uses an empty user id for an unverified visitor" do
      expect(chat.as_contact.external_id).to eq("")
    end
  end

  describe "#repliable_by?" do
    it "is true for an open chat that is unassigned or the teammate's own" do
      aggregate_failures do
        expect(build(:chat)).to be_repliable_by(teammate)
        expect(build(:chat, assignee: teammate)).to be_repliable_by(teammate)
      end
    end

    it "is false when it's someone else's or closed" do
      aggregate_failures do
        expect(build(:chat, assignee: other_teammate)).not_to be_repliable_by(teammate)
        expect(build(:chat, :closed)).not_to be_repliable_by(teammate)
      end
    end
  end

  describe "read state" do
    let(:now) { Time.current }

    it "#unread_by_team? is true only for a visitor message the team hasn't read" do
      aggregate_failures do
        expect(build(:chat, last_visitor_message_at: nil)).not_to be_unread_by_team
        expect(build(:chat, last_visitor_message_at: now)).to be_unread_by_team
        expect(build(:chat, last_visitor_message_at: now, agent_last_read_at: now - 1.minute)).to be_unread_by_team
        expect(build(:chat, last_visitor_message_at: now, agent_last_read_at: now)).not_to be_unread_by_team
      end
    end

    it "#unread_by_visitor? is true only for a team reply the visitor hasn't read" do
      aggregate_failures do
        expect(build(:chat, last_agent_message_at: nil)).not_to be_unread_by_visitor
        expect(build(:chat, last_agent_message_at: now)).to be_unread_by_visitor
        expect(build(:chat, last_agent_message_at: now, visitor_last_read_at: now - 1.minute)).to be_unread_by_visitor
        expect(build(:chat, last_agent_message_at: now, visitor_last_read_at: now)).not_to be_unread_by_visitor
      end
    end

    it "#seen_by_team? is true once the team has read the visitor's last message" do
      aggregate_failures do
        expect(build(:chat, last_visitor_message_at: nil)).not_to be_seen_by_team
        expect(build(:chat, last_visitor_message_at: now)).not_to be_seen_by_team
        expect(build(:chat, last_visitor_message_at: now, agent_last_read_at: now)).to be_seen_by_team
      end
    end
  end

  describe "#post!" do
    let(:chat) { create(:chat) }
    let(:now) { Time.zone.parse("2026-12-01 11:00") }

    it "writes a visitor message, marks it read by them and updates the preview" do
      body = "  Still   stuck.\n#{"x" * 200}"
      message = nil
      expect {
        message = chat.post!(author: "visitor", body:, now:)
      }.not_to have_enqueued_job(ChatReplyNotificationJob)

      aggregate_failures do
        expect(message).to be_persisted.and have_attributes(author: "visitor", chat:)
        expect(chat.reload).to have_attributes(last_message_at: now, last_visitor_message_at: now, visitor_last_read_at: now,
                                               updated_at: now, last_agent_message_at: nil, assignee: nil)
        expect(chat.preview).to eq("Still stuck. #{"x" * 200}".first(described_class::PREVIEW_LIMIT))
      end
    end

    it "assigns an unassigned chat to the teammate who first replies, and queues the reply email" do
      freeze_time
      message = nil
      expect {
        message = chat.post!(author: "teammate", body: "On it!", teammate:, now:)
      }.to have_enqueued_job(ChatReplyNotificationJob).with(kind_of(ChatMessage)).at(ChatReplyNotificationJob::WAIT.from_now)

      aggregate_failures do
        expect(message).to have_attributes(author: "teammate", teammate:, body: "On it!")
        expect(chat.reload).to have_attributes(assignee: teammate, last_message_at: now, last_agent_message_at: now,
                                               agent_last_read_at: now, preview: "On it!", updated_at: now)
        expect(chat.messages.map(&:author)).to eq(%w[teammate event])
        expect(chat.messages.last).to have_attributes(body: "Priya Shah replied and took the chat", teammate:)
      end
    end

    it "keeps the assignee when the chat is already assigned" do
      chat.update!(assignee: other_teammate)
      chat.post!(author: "teammate", body: "Following up", teammate: other_teammate, now:)

      aggregate_failures do
        expect(chat.reload.assignee).to eq(other_teammate)
        expect(chat.messages.map(&:author)).to eq(%w[teammate])
      end
    end

    it "doesn't queue a reply email when the visitor left no email" do
      chat = create(:chat, :verified, email: nil)
      expect {
        chat.post!(author: "teammate", body: "Hello", teammate:, now:)
      }.not_to have_enqueued_job(ChatReplyNotificationJob)
    end

    it "writes a note without moving the chat on" do
      before = chat.slice(:last_message_at, :preview, :assignee_id)
      message = nil
      expect {
        message = chat.post!(author: "note", body: "Check the badge service", teammate:, now:)
      }.not_to have_enqueued_job(ChatReplyNotificationJob)

      aggregate_failures do
        expect(message).to have_attributes(author: "note", teammate:)
        expect(chat.reload.slice(:last_message_at, :preview, :assignee_id)).to eq(before)
        expect(chat.updated_at).to eq(now)
      end
    end

    it "raises and writes nothing when the message is invalid" do
      aggregate_failures do
        expect { chat.post!(author: "visitor", body: " ", now:) }.to raise_error(ActiveRecord::RecordInvalid)
        expect(chat.messages.reload).to be_empty
      end
    end
  end

  describe "#assign!" do
    let(:chat) { create(:chat) }

    it "lets a teammate take an unassigned chat" do
      aggregate_failures do
        expect(chat.assign!(to: teammate, by: teammate)).to be(true)
        expect(chat.reload.assignee).to eq(teammate)
        expect(chat.messages.sole).to have_attributes(author: "event", teammate:, body: "Priya Shah assigned the chat to themselves")
      end
    end

    it "lets a teammate hand an unassigned chat to someone else" do
      aggregate_failures do
        expect(chat.assign!(to: other_teammate, by: teammate)).to be(true)
        expect(chat.reload.assignee).to eq(other_teammate)
        expect(chat.messages.sole.body).to eq("Priya Shah assigned the chat to Omar Ali")
      end
    end

    it "lets the assignee unassign their chat" do
      chat.update!(assignee: teammate)
      aggregate_failures do
        expect(chat.assign!(to: nil, by: teammate)).to be(true)
        expect(chat.reload.assignee).to be_nil
        expect(chat.messages.sole.body).to eq("Priya Shah unassigned the chat")
      end
    end

    it "refuses someone else's chat" do
      chat.update!(assignee: other_teammate)
      aggregate_failures do
        expect(chat.assign!(to: teammate, by: teammate)).to be(false)
        expect(chat.reload.assignee).to eq(other_teammate)
        expect(chat.messages).to be_empty
      end
    end

    it "refuses a closed chat" do
      chat = create(:chat, :closed)
      expect(chat.assign!(to: teammate, by: teammate)).to be(false)
    end

    it "does nothing when the assignee wouldn't change" do
      chat.update!(assignee: teammate)
      unassigned = create(:chat)
      aggregate_failures do
        expect(chat.assign!(to: teammate, by: teammate)).to be(false)
        expect(unassigned.assign!(to: nil, by: teammate)).to be(false)
        expect(ChatMessage.count).to eq(0)
      end
    end
  end

  describe "#close!" do
    let(:chat) { create(:chat) }
    let(:now) { Time.zone.parse("2026-12-01 12:00") }

    it "lets the visitor end an open chat" do
      aggregate_failures do
        expect(chat.close!(by: :visitor, now:)).to be(true)
        expect(chat.reload).to have_attributes(status: "closed", closed_at: now, closed_by: "visitor")
        expect(chat.messages.sole).to have_attributes(author: "event", teammate: nil, body: "Jane Doe ended the chat")
      end
    end

    it "doesn't let the visitor end a closed chat" do
      chat = create(:chat, :closed)
      aggregate_failures do
        expect(chat.close!(by: :visitor, now:)).to be(false)
        expect(chat.reload.closed_by).to eq("teammate")
        expect(chat.messages).to be_empty
      end
    end

    it "lets a teammate close a chat they can reply to" do
      aggregate_failures do
        expect(chat.close!(by: teammate, now:)).to be(true)
        expect(chat.reload).to have_attributes(status: "closed", closed_at: now, closed_by: "teammate")
        expect(chat.messages.sole).to have_attributes(teammate:, body: "Priya Shah closed the chat")
      end
    end

    it "doesn't let a teammate close someone else's chat" do
      chat.update!(assignee: other_teammate)
      aggregate_failures do
        expect(chat.close!(by: teammate, now:)).to be(false)
        expect(chat.reload).to be_open
      end
    end

    it "closes at the current time by default" do
      freeze_time do
        chat.close!(by: teammate)
        expect(chat.reload.closed_at).to eq(Time.current)
      end
    end
  end

  describe "#reopen!" do
    let(:chat) { create(:chat, :closed) }

    it "reopens an unassigned closed chat" do
      aggregate_failures do
        expect(chat.reopen!(by: teammate)).to be(true)
        expect(chat.reload).to have_attributes(status: "open", closed_at: nil, closed_by: nil)
        expect(chat.messages.sole).to have_attributes(author: "event", teammate:, body: "Priya Shah reopened the chat")
      end
    end

    it "lets the assignee reopen their chat" do
      chat.update!(assignee: teammate)
      expect(chat.reopen!(by: teammate)).to be(true)
    end

    it "refuses an open chat" do
      expect(create(:chat).reopen!(by: teammate)).to be(false)
    end

    it "refuses someone else's chat" do
      chat.update!(assignee: other_teammate)
      aggregate_failures do
        expect(chat.reopen!(by: teammate)).to be(false)
        expect(chat.reload).to be_closed
      end
    end

    it "refuses when the visitor has since started another chat" do
      create(:chat, project: chat.project, viewer: chat.viewer)
      aggregate_failures do
        expect(chat.reopen!(by: teammate)).to be(false)
        expect(chat.reload).to be_closed
        expect(chat.messages).to be_empty
      end
    end

    it "ignores another project's open chat for the same viewer" do
      create(:chat, viewer: chat.viewer)
      expect(chat.reopen!(by: teammate)).to be(true)
    end
  end

  describe "#prioritize!" do
    let(:chat) { create(:chat) }

    it "marks the chat as priority, and removes it again" do
      aggregate_failures do
        expect(chat.prioritize!(true, by: teammate)).to be(true)
        expect(chat.reload.priority).to be(true)
        expect(chat.prioritize!(false, by: teammate)).to be(true)
        expect(chat.reload.priority).to be(false)
        expect(chat.messages.map(&:body)).to eq([ "Priya Shah marked the chat as priority", "Priya Shah removed the priority" ])
      end
    end

    it "does nothing when the priority wouldn't change" do
      aggregate_failures do
        expect(chat.prioritize!(false, by: teammate)).to be(false)
        expect(chat.messages).to be_empty
      end
    end
  end

  describe "#rate!" do
    let(:now) { Time.zone.parse("2026-12-01 13:00") }

    it "saves the visitor's rating of a closed chat" do
      chat = create(:chat, :closed)
      aggregate_failures do
        expect(chat.rate!("3", now:)).to be(true)
        expect(chat.reload).to have_attributes(rating: 3, rated_at: now)
      end
    end

    it "refuses an open chat" do
      chat = create(:chat)
      aggregate_failures do
        expect(chat.rate!(3, now:)).to be(false)
        expect(chat.reload.rating).to be_nil
      end
    end

    it "refuses a score that isn't a rating" do
      chat = create(:chat, :closed)
      aggregate_failures do
        expect(chat.rate!(4, now:)).to be(false)
        expect(chat.rate!(nil, now:)).to be(false)
        expect(chat.reload.rating).to be_nil
      end
    end
  end

  describe "read receipts" do
    let(:now) { Time.zone.parse("2026-12-01 14:00") }

    # Stubbed after the chat is created, so only the read receipt's own broadcast is seen.
    def watch_broadcasts = allow(Turbo::StreamsChannel).to(receive(:broadcast_refresh_later_to))

    describe "#mark_read_by_team!" do
      it "notes the read and refreshes the visitor's page when something is unread" do
        chat = create(:chat, last_visitor_message_at: now - 1.minute)
        watch_broadcasts

        chat.mark_read_by_team!(now)

        aggregate_failures do
          expect(chat.reload.agent_last_read_at).to eq(now)
          expect(Turbo::StreamsChannel).to have_received(:broadcast_refresh_later_to).once
          expect(Turbo::StreamsChannel).to have_received(:broadcast_refresh_later_to).with(chat, :visitor, request_id: nil)
        end
      end

      it "writes and broadcasts nothing when everything is read" do
        chat = create(:chat, last_visitor_message_at: now - 1.minute, agent_last_read_at: now - 1.minute)
        watch_broadcasts

        aggregate_failures do
          expect(chat.mark_read_by_team!(now)).to be_nil
          expect(chat.reload.agent_last_read_at).to eq(now - 1.minute)
          expect(Turbo::StreamsChannel).not_to have_received(:broadcast_refresh_later_to)
        end
      end

      it "reads at the current time by default" do
        chat = create(:chat, last_visitor_message_at: 1.minute.ago)
        freeze_time do
          chat.mark_read_by_team!
          expect(chat.reload.agent_last_read_at).to eq(Time.current)
        end
      end
    end

    describe "#mark_read_by_visitor!" do
      it "notes the read and refreshes the Inbox when a reply is unread" do
        chat = create(:chat, last_agent_message_at: now - 1.minute)
        watch_broadcasts

        chat.mark_read_by_visitor!(now)

        aggregate_failures do
          expect(chat.reload.visitor_last_read_at).to eq(now)
          expect(Turbo::StreamsChannel).to have_received(:broadcast_refresh_later_to).once
          expect(Turbo::StreamsChannel).to have_received(:broadcast_refresh_later_to).with(:inbox, request_id: nil)
        end
      end

      it "writes and broadcasts nothing when there is no unread reply" do
        chat = create(:chat)
        watch_broadcasts

        aggregate_failures do
          expect(chat.mark_read_by_visitor!(now)).to be_nil
          expect(chat.reload.visitor_last_read_at).to be_nil
          expect(Turbo::StreamsChannel).not_to have_received(:broadcast_refresh_later_to)
        end
      end

      it "reads at the current time by default" do
        chat = create(:chat, last_agent_message_at: 1.minute.ago)
        freeze_time do
          chat.mark_read_by_visitor!
          expect(chat.reload.visitor_last_read_at).to eq(Time.current)
        end
      end
    end
  end

  describe "#file_ticket" do
    let(:chat) { create(:chat) }
    let(:attributes) do
      { work_item_type: "user_story", title: "  Export   badges as PNG ", description: "Visitors want a PNG.", priority: 3, tags_text: "badges, export" }
    end

    it "saves the ticket, notes it in the chat's history and touches the chat" do
      chat.update_column(:updated_at, 1.day.ago)
      ticket = chat.file_ticket(attributes, by: teammate)

      aggregate_failures do
        expect(ticket).to be_persisted
        expect(ticket).to have_attributes(chat:, project: chat.project, teammate:, work_item_type: "user_story",
                                          title: "Export badges as PNG", priority: 3, tags: %w[badges export])
        expect(chat.tickets.reload).to eq([ ticket ])
        expect(chat.messages.sole).to have_attributes(
          author: "event", teammate:, body: "Priya Shah created User Story ticket ##{ticket.id}: Export badges as PNG"
        )
        expect(chat.reload.updated_at).to be > 1.minute.ago
      end
    end

    it "returns the unsaved ticket with errors when it isn't valid" do
      chat.update_column(:updated_at, 1.day.ago)
      ticket = chat.file_ticket(attributes.merge(title: " ", priority: 9), by: teammate)

      aggregate_failures do
        expect(ticket).not_to be_persisted
        expect(ticket.teammate).to eq(teammate)
        expect(ticket.errors.attribute_names).to contain_exactly(:title, :priority)
        expect(Ticket.count).to eq(0)
        expect(chat.messages).to be_empty
        expect(chat.reload.updated_at).to be < 1.hour.ago
      end
    end
  end

  describe "#current?" do
    let(:now) { Time.zone.parse("2026-12-01 15:00") }

    it "is true while open" do
      expect(build(:chat)).to be_current(now)
    end

    it "is true for a day after it closes, then false" do
      aggregate_failures do
        expect(build(:chat, :closed, closed_at: now - 23.hours)).to be_current(now)
        expect(build(:chat, :closed, closed_at: now - described_class::RECENT_WINDOW)).not_to be_current(now)
      end
    end

    it "uses the current time by default" do
      expect(build(:chat, :closed, closed_at: 2.days.ago)).not_to be_current
    end
  end
end

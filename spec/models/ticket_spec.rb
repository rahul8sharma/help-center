require "rails_helper"

RSpec.describe Ticket do
  subject(:ticket) { build(:ticket) }

  it { is_expected.to belong_to(:chat) }
  it { is_expected.to belong_to(:teammate).optional }
  it { is_expected.to validate_presence_of(:title) }
  it { is_expected.to validate_length_of(:title).is_at_most(described_class::TITLE_LIMIT) }
  it { is_expected.to validate_presence_of(:description) }
  it { is_expected.to validate_length_of(:description).is_at_most(described_class::DESCRIPTION_LIMIT) }
  it { is_expected.to validate_inclusion_of(:priority).in_array(described_class::PRIORITIES.keys) }

  it "takes its project from the chat" do
    ticket.valid?

    expect(ticket.project).to eq(ticket.chat.project)
  end

  it "refuses a type Azure DevOps doesn't have", :aggregate_failures do
    ticket.work_item_type = "epic"

    expect(ticket).not_to be_valid
    expect(ticket.errors[:work_item_type]).to include("is not included in the list")
  end

  it "tidies the title, description and tags", :aggregate_failures do
    ticket.assign_attributes(title: "  Badge   PDF  ", description: "\n Steps \n", tags: [ " badges ", "", "badges", "pdf  export" ])

    expect(ticket).to have_attributes(title: "Badge PDF", description: "Steps", tags: [ "badges", "pdf export" ])
  end

  it "reads and writes tags as comma-separated text", :aggregate_failures do
    ticket.tags_text = "billing, , badges ,billing"

    expect(ticket.tags).to eq(%w[billing badges])
    expect(ticket.tags_text).to eq("billing, badges")
  end

  it "allows at most ten tags of 40 characters each", :aggregate_failures do
    ticket.tags = (1..11).map { |n| "tag#{n}" }
    expect(ticket).not_to be_valid
    expect(ticket.errors[:tags]).to include("can't be more than 10")

    ticket.tags = [ "x" * 41 ]
    expect(ticket).not_to be_valid
    expect(ticket.errors[:tags]).to include("can each be at most 40 characters")

    ticket.tags = [ "x" * 40 ]
    expect(ticket).to be_valid
  end

  it "names its number, type and priority", :aggregate_failures do
    ticket = create(:ticket, work_item_type: "user_story", priority: 3)

    expect(ticket.number).to eq("##{ticket.id}")
    expect(ticket.type_name).to eq("User Story")
    expect(ticket.priority_name).to eq("3 · Medium")
  end

  it "lists the newest first" do
    older = create(:ticket, created_at: 2.days.ago)
    newer = create(:ticket)

    expect(described_class.newest_first).to eq([ newer, older ])
  end

  it "keeps the ticket when its teammate is removed" do
    ticket = create(:ticket)
    ticket.teammate.destroy!

    expect(ticket.reload.teammate).to be_nil
  end

  it "is in the Activity log when staff create it" do
    ticket = Current.set(actor: Actor.staff) { create(:ticket) }

    expect(AuditEvent.where(auditable_type: "Ticket").sole).to have_attributes(project: ticket.project, auditable_label: ticket.title,
                                               action: "created")
  end
end

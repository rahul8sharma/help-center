require "rails_helper"

RSpec.describe EmailCampaign do
  subject(:campaign) { build(:email_campaign) }

  let(:project) { create(:project, name: "OneView", support_email: "help@example.com") }
  let(:now) { Time.zone.local(2026, 11, 12, 12, 0, 0) }

  describe "associations" do
    it { is_expected.to belong_to(:project) }
    it { is_expected.to have_many(:email_campaign_roles).dependent(:delete_all) }
    it { is_expected.to have_many(:roles).through(:email_campaign_roles) }
    it { is_expected.to have_many(:deliveries).class_name("EmailDelivery").dependent(:delete_all) }
    it { is_expected.to have_rich_text(:body) }

    it "deletes its role links and deliveries with it, but not the roles or contacts", :aggregate_failures do
      saved = create(:email_campaign, :restricted)
      create(:email_delivery, email_campaign: saved)

      expect { saved.destroy! }.to change(EmailCampaignRole, :count).by(-1).and change(EmailDelivery, :count).by(-1)
      expect([ Role.count, Contact.count ]).to eq([ 1, 1 ])
    end
  end

  it_behaves_like "a role audience", label: :name

  describe "enums" do
    it do
      expect(campaign).to define_enum_for(:status)
        .with_values(draft: "draft", scheduled: "scheduled", sending: "sending", sent: "sent")
        .backed_by_column_of_type(:string)
        .validating
    end

    it do
      expect(campaign).to define_enum_for(:template)
        .with_values(branded: "branded", plain: "plain")
        .backed_by_column_of_type(:string)
        .with_prefix
        .validating
    end

    it "is a branded draft for everyone by default" do
      expect(described_class.new).to have_attributes(status: "draft", template: "branded", audience: "everyone")
    end
  end

  describe "normalization" do
    it "squishes the texts and lowercases the reply-to address", :aggregate_failures do
      campaign.assign_attributes(name: "  Launch   email ", subject: " Big  news\n", preheader: " Read  on ", from_name: " The  team ",
                                 reply_to: " Team@Example.COM ")
      expect(campaign).to have_attributes(name: "Launch email", subject: "Big news", preheader: "Read on", from_name: "The team",
                                          reply_to: "team@example.com")
    end

    it "turns blank texts into nil" do
      campaign.assign_attributes(name: " ", subject: "", preheader: " ", from_name: "\n", reply_to: "  ")
      expect(campaign).to have_attributes(name: nil, subject: nil, preheader: nil, from_name: nil, reply_to: nil)
    end
  end

  describe "validations" do
    it { is_expected.to validate_presence_of(:name) }
    it { is_expected.to validate_length_of(:name).is_at_most(described_class::NAME_LIMIT) }
    it { is_expected.to validate_presence_of(:subject) }
    it { is_expected.to validate_length_of(:subject).is_at_most(described_class::SUBJECT_LIMIT) }
    it { is_expected.to validate_length_of(:preheader).is_at_most(described_class::PREHEADER_LIMIT) }
    it { is_expected.to validate_length_of(:from_name).is_at_most(described_class::FROM_NAME_LIMIT) }

    it "takes an optional, valid reply-to address", :aggregate_failures do
      expect(build(:email_campaign, reply_to: nil)).to be_valid
      expect(build(:email_campaign, reply_to: "team@example.com")).to be_valid

      campaign.reply_to = "team at example"
      expect(campaign).not_to be_valid
      expect(campaign.errors[:reply_to]).to include("is invalid")

      campaign.reply_to = "#{"a" * 250}@example.com"
      expect(campaign).not_to be_valid
      expect(campaign.errors[:reply_to]).to include("is too long (maximum is 255 characters)")
    end

    describe "body" do
      it "can't be blank, or only spaces", :aggregate_failures do
        [ nil, "", "<div>   </div>" ].each do |body|
          campaign.body = body
          expect(campaign).not_to be_valid
          expect(campaign.errors[:body]).to eq([ "can't be blank" ])
        end
      end

      it "may be up to the limit", :aggregate_failures do
        campaign.body = "<div>#{"a" * described_class::BODY_LIMIT}</div>"
        expect(campaign).to be_valid

        campaign.body = "<div>#{"a" * (described_class::BODY_LIMIT + 1)}</div>"
        expect(campaign).not_to be_valid
        expect(campaign.errors[:body]).to eq([ "is too long (20001 characters; the maximum is 20000)" ])
      end
    end

    describe "variables" do
      it "accepts known variables, with or without a fallback" do
        campaign.assign_attributes(subject: %(Hi {{first_name | fallback: "there"}}), preheader: "For {{ email }}",
                                   body: "<div>{{name}} at {{project_name}}</div>")
        expect(campaign).to be_valid
      end

      it "names an unknown variable in each field", :aggregate_failures do
        campaign.assign_attributes(subject: "Hi {{frist_name}}", preheader: "{{company}} and {{plan}} and {{company}}",
                                   body: "<div>{{nickname}}</div>")

        expect(campaign).not_to be_valid
        expect(campaign.errors[:subject]).to eq([ "uses {{frist_name}}, which isn't a variable" ])
        expect(campaign.errors[:preheader]).to eq([ "uses {{company}} and {{plan}}, which aren't variables" ])
        expect(campaign.errors[:body]).to eq([ "uses {{nickname}}, which isn't a variable" ])
      end
    end

    describe "scheduled_at" do
      it "is needed when scheduled", :aggregate_failures do
        campaign.status = :scheduled
        expect(campaign).not_to be_valid
        expect(campaign.errors[:scheduled_at]).to include("can't be blank")
      end

      it "isn't needed otherwise" do
        expect(build(:email_campaign, status: :draft, scheduled_at: nil)).to be_valid
      end

      it "must be in the future when set", :aggregate_failures do
        travel_to(now) do
          campaign.assign_attributes(status: :scheduled, scheduled_at: now)
          expect(campaign).not_to be_valid
          expect(campaign.errors[:scheduled_at]).to eq([ "must be in the future" ])

          campaign.scheduled_at = now + 1.minute
          expect(campaign).to be_valid
        end
      end

      it "isn't checked again once its time has passed, unless changed", :aggregate_failures do
        saved = travel_to(now) { create(:email_campaign, :scheduled, scheduled_at: now + 1.hour) }

        travel_to(now + 2.hours) do
          expect(saved.reload).to be_valid
          saved.scheduled_at = now + 90.minutes
          expect(saved).not_to be_valid
        end
      end
    end
  end

  describe "database constraints" do
    let(:saved) { create(:email_campaign) }

    {
      "email_campaigns_name_length" => { name: "a" * 81 },
      "email_campaigns_subject_length" => { subject: "a" * 151 },
      "email_campaigns_text_length" => { preheader: "a" * 151 },
      "email_campaigns_template_check" => { template: "fancy" },
      "email_campaigns_audience_check" => { audience: "staff" },
      "email_campaigns_status_check" => { status: "paused" },
      "email_campaigns_schedule_check" => { status: "scheduled" },
      "email_campaigns_sent_check" => { status: "sent" }
    }.each do |constraint, columns|
      it "enforces #{constraint} (#{columns.keys.join(", ")})" do
        expect { saved.update_columns(columns) }.to raise_error(ActiveRecord::StatementInvalid, /#{constraint}/)
      end
    end

    it "keeps a schedule only on a scheduled email" do
      expect { saved.update_columns(scheduled_at: 1.day.from_now) }.to raise_error(ActiveRecord::StatementInvalid, /email_campaigns_schedule_check/)
    end

    it "keeps a sent time only on a sent email" do
      expect { saved.update_columns(sent_at: Time.current) }.to raise_error(ActiveRecord::StatementInvalid, /email_campaigns_sent_check/)
    end

    it "limits the from name and reply-to address", :aggregate_failures do
      expect { saved.update_columns(from_name: "a" * 81) }.to raise_error(ActiveRecord::StatementInvalid, /email_campaigns_text_length/)
    end
  end

  describe ".newest_first" do
    it "orders by creation, newest first, then by id" do
      older = create(:email_campaign, created_at: now - 1.day)
      tied_first = create(:email_campaign, created_at: now)
      tied_second = create(:email_campaign, created_at: now)

      expect(described_class.newest_first).to eq([ tied_second, tied_first, older ])
    end
  end

  describe ".due" do
    it "is the scheduled emails whose time has come", :aggregate_failures do
      due, later = travel_to(now - 1.day) do
        [ create(:email_campaign, :scheduled, scheduled_at: now), create(:email_campaign, :scheduled, scheduled_at: now + 1.second) ]
      end
      create(:email_campaign)
      create(:email_campaign, :sent)

      expect(described_class.due(now)).to eq([ due ])
      expect(described_class.due(now + 1.second)).to contain_exactly(due, later)
      travel_to(now) { expect(described_class.due).to eq([ due ]) }
    end
  end

  describe "#editable?" do
    it "is true until it starts sending", :aggregate_failures do
      expect(build(:email_campaign)).to be_editable
      expect(build(:email_campaign, :scheduled)).to be_editable
      expect(build(:email_campaign, :sending)).not_to be_editable
      expect(build(:email_campaign, :sent)).not_to be_editable
    end
  end

  describe "#sender_name and #reply_to_address" do
    it "are its own when set", :aggregate_failures do
      campaign = build(:email_campaign, project: project, from_name: "The OneView team", reply_to: "team@example.com")
      expect(campaign.sender_name).to eq("The OneView team")
      expect(campaign.reply_to_address).to eq("team@example.com")
    end

    it "fall back to the project's name and support email", :aggregate_failures do
      campaign = build(:email_campaign, project: project)
      expect(campaign.sender_name).to eq("OneView")
      expect(campaign.reply_to_address).to eq("help@example.com")
    end

    it "has no reply-to address when the project has no support email" do
      project.update!(support_email: nil)

      expect(build(:email_campaign, project: project).reply_to_address).to be_nil
    end
  end

  describe "#recipients and #skipped_count" do
    let(:exhibitor) { create(:role, project: project, key: "exhibitor") }
    let!(:ada) { create(:contact, project: project, role_keys: %w[exhibitor]) }
    let!(:bo) { create(:contact, project: project, role_keys: %w[buyer]) }

    before do
      create(:contact, :without_email, project: project, role_keys: %w[exhibitor])
      create(:contact, :unsubscribed, project: project, role_keys: %w[buyer])
      create(:contact, role_keys: %w[exhibitor])
    end

    it "goes to every emailable contact of the project when for everyone", :aggregate_failures do
      campaign = create(:email_campaign, project: project)

      expect(campaign.recipients).to contain_exactly(ada, bo)
      expect(campaign.skipped_count).to eq(2)
    end

    it "goes only to contacts with one of its roles when restricted", :aggregate_failures do
      campaign = create(:email_campaign, project: project, audience: :restricted, roles: [ exhibitor ])

      expect(campaign.recipients).to eq([ ada ])
      expect(campaign.skipped_count).to eq(1)
    end

    it "goes to nobody when restricted and its roles were deleted", :aggregate_failures do
      campaign = create(:email_campaign, project: project, audience: :restricted, roles: [ exhibitor ])
      exhibitor.destroy!

      expect(campaign.reload.recipients).to be_empty
      expect(campaign.skipped_count).to eq(0)
    end
  end

  describe "#send_now!" do
    let(:campaign) { create(:email_campaign, project: project) }

    it "marks it sending and queues the delivery", :aggregate_failures do
      expect(campaign.send_now!).to be(true)

      expect(campaign.reload).to be_sending
      expect(DeliverEmailCampaignJob).to have_been_enqueued.with(campaign)
    end

    it "is false, queueing nothing, when it already went", :aggregate_failures do
      campaign.update_columns(status: "sending")

      expect(campaign.send_now!).to be(false)
      expect(DeliverEmailCampaignJob).not_to have_been_enqueued
    end
  end

  describe "#schedule!" do
    let(:campaign) { create(:email_campaign, project: project) }

    it "schedules it and queues its delivery for then", :aggregate_failures do
      travel_to(now) do
        expect(campaign.schedule!(now + 1.day)).to be(true)

        expect(campaign.reload).to have_attributes(status: "scheduled", scheduled_at: now + 1.day)
        expect(DeliverEmailCampaignJob).to have_been_enqueued.with(campaign).at(now + 1.day)
      end
    end

    it "is false, with an error, for a time in the past", :aggregate_failures do
      travel_to(now) do
        expect(campaign.schedule!(now - 1.minute)).to be(false)

        expect(campaign.errors[:scheduled_at]).to include("must be in the future")
        expect(campaign.reload).to be_draft
        expect(DeliverEmailCampaignJob).not_to have_been_enqueued
      end
    end

    it "is false for no time" do
      expect(campaign.schedule!(nil)).to be(false)
    end

    it "is false once it has been sent", :aggregate_failures do
      campaign.update_columns(status: "sent", sent_at: now)

      expect(campaign.schedule!(1.day.from_now)).to be(false)
      expect(campaign.reload).to be_sent
      expect(DeliverEmailCampaignJob).not_to have_been_enqueued
    end
  end

  describe "#unschedule!" do
    it "makes it a draft again" do
      campaign = create(:email_campaign, :scheduled)
      campaign.unschedule!

      expect(campaign.reload).to have_attributes(status: "draft", scheduled_at: nil)
    end

    it "works on a restricted email left with no roles by a deleted role", :aggregate_failures do
      campaign = create(:email_campaign, :restricted, :scheduled)
      campaign.roles.sole.destroy!
      campaign.reload

      expect(campaign).not_to be_valid
      campaign.unschedule!
      expect(campaign.reload).to have_attributes(status: "draft", scheduled_at: nil, audience: "restricted")
    end
  end

  describe "#start_sending!" do
    it "moves a draft to sending" do
      campaign = create(:email_campaign)

      expect(campaign.start_sending!).to be(true)
      expect(campaign.reload).to be_sending
    end

    it "moves a scheduled email to sending, clearing its schedule" do
      campaign = create(:email_campaign, :scheduled)
      campaign.start_sending!

      expect(campaign.reload).to have_attributes(status: "sending", scheduled_at: nil)
    end

    it "is false when another sender got there first", :aggregate_failures do
      campaign = create(:email_campaign)
      described_class.find(campaign.id).start_sending!

      expect(campaign.start_sending!).to be(false)
      expect(campaign).to be_sending
    end

    it "isn't re-validated, so an email left with no roles still goes" do
      campaign = create(:email_campaign, :restricted)
      campaign.roles.sole.destroy!

      expect(campaign.reload.start_sending!).to be(true)
    end
  end

  describe "#deliver!" do
    let(:campaign) { create(:email_campaign, :sending, project: project) }
    let!(:ada) { create(:contact, project: project, name: "Ada Lovelace", email: "ada@example.com") }
    let!(:bo) { create(:contact, project: project, name: nil, email: "bo@example.com") }

    before { create(:contact, :unsubscribed, project: project) }

    it "writes and queues a delivery for each recipient, then marks it sent", :aggregate_failures do
      campaign.deliver!(now:)

      deliveries = campaign.deliveries.order(:id)
      expect(deliveries.map { |delivery| [ delivery.contact, delivery.email, delivery.name, delivery.status ] })
        .to eq([ [ ada, "ada@example.com", "Ada Lovelace", "pending" ], [ bo, "bo@example.com", nil, "pending" ] ])
      expect(deliveries.map(&:token)).to all(match(/\A\w{#{EmailDelivery::TOKEN_LENGTH}}\z/))
      expect(deliveries.map(&:created_at)).to all(eq(now))
      deliveries.each { |delivery| expect(SendEmailDeliveryJob).to have_been_enqueued.with(delivery) }
      expect(campaign.reload).to have_attributes(status: "sent", sent_at: now, updated_at: now)
    end

    it "works in batches" do
      stub_const("EmailCampaign::BATCH_SIZE", 1)

      expect { campaign.deliver!(now:) }.to have_enqueued_job(SendEmailDeliveryJob).exactly(2).times
    end

    it "doesn't write or queue a delivery again when retried", :aggregate_failures do
      campaign.deliver!(now:)
      clear_enqueued_jobs
      campaign.update_columns(status: "sending", sent_at: nil)
      carl = create(:contact, project: project)

      expect { campaign.deliver!(now:) }.to change(EmailDelivery, :count).by(1)
      expect(SendEmailDeliveryJob).to have_been_enqueued.exactly(:once).with(campaign.deliveries.find_by!(contact: carl))
    end

    it "uses the current time by default" do
      travel_to(now) { campaign.deliver! }

      expect(campaign.reload.sent_at).to eq(now)
    end

    it "does nothing unless sending", :aggregate_failures do
      draft = create(:email_campaign, project: project)

      expect(draft.deliver!(now:)).to be_nil
      expect(draft.reload).to be_draft
      expect(EmailDelivery.count).to eq(0)
    end
  end

  describe "audit log" do
    it "names it by its name" do
      project
      Current.set(actor: Actor.staff) { create(:email_campaign, project: project, name: "Launch") }

      expect(AuditEvent.sole).to have_attributes(auditable_type: "EmailCampaign", auditable_label: "Launch", summary: "Created email")
    end
  end
end

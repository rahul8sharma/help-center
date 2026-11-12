require "rails_helper"

RSpec.describe Popup do
  subject(:popup) { build(:popup) }

  let(:now) { Time.zone.local(2026, 11, 12, 12, 0, 0) }

  describe "associations" do
    it { is_expected.to belong_to(:project) }
    it { is_expected.to have_many(:popup_roles).dependent(:delete_all) }
    it { is_expected.to have_many(:roles).through(:popup_roles) }
    it { is_expected.to have_many(:views).class_name("PopupView").dependent(:delete_all) }
    it { is_expected.to have_rich_text(:body) }

    it "deletes its roles' links and views with it, but not the roles", :aggregate_failures do
      saved = create(:popup, :restricted)
      create(:popup_view, popup: saved)

      expect { saved.destroy! }.to change(PopupRole, :count).by(-1).and change(PopupView, :count).by(-1)
      expect(Role.count).to eq(1)
    end
  end

  it_behaves_like "a role audience"

  describe "defaults" do
    it "is inactive, for everyone, once per person, with no schedule", :aggregate_failures do
      expect(described_class.new).to have_attributes(active: false, audience: "everyone", frequency: "once",
                                                     max_views: nil, starts_at: nil, ends_at: nil)
      expect(popup).to be_valid
    end
  end

  describe "normalization" do
    it "squishes the title, footer text and button text", :aggregate_failures do
      popup.assign_attributes(title: "  Big   news ", footer_text: " Ask  your AE \n", link_label: "  Read   it ")
      expect(popup).to have_attributes(title: "Big news", footer_text: "Ask your AE", link_label: "Read it")
    end

    it "turns blank texts into nil", :aggregate_failures do
      popup.assign_attributes(title: "   ", footer_text: " ", link_label: "\n", link_url: "  ")
      expect(popup).to have_attributes(title: nil, footer_text: nil, link_label: nil, link_url: nil)
    end

    it "strips the link URL" do
      popup.link_url = "  https://example.com/news  "
      expect(popup.link_url).to eq("https://example.com/news")
    end
  end

  describe "validations" do
    it { is_expected.to validate_presence_of(:title) }
    it { is_expected.to validate_length_of(:title).is_at_most(80) }
    it { is_expected.to validate_length_of(:footer_text).is_at_most(160) }

    it do
      expect(popup).to define_enum_for(:frequency)
        .with_values(once: "once", limited: "limited", always: "always")
        .backed_by_column_of_type(:string)
        .with_prefix
        .validating
    end

    describe "link" do
      it "is valid without a link or button text" do
        expect(popup).to be_valid
      end

      it "accepts http and https URLs with a button text up to 40 characters", :aggregate_failures do
        [ "https://example.com", "http://example.com/a?b=c#d", "HTTPS://Example.com/path" ].each do |url|
          popup.assign_attributes(link_url: url, link_label: "x" * 40)
          expect(popup).to be_valid, url
        end
      end

      it "limits the button text to 40 characters", :aggregate_failures do
        popup.assign_attributes(link_url: "https://example.com", link_label: "x" * 41)
        expect(popup).not_to be_valid
        expect(popup.errors[:link_label]).to include("is too long (maximum is 40 characters)")
      end

      it "needs a link URL for a button text", :aggregate_failures do
        popup.link_label = "Read more"
        expect(popup).not_to be_valid
        expect(popup.errors[:link_label]).to include("needs a link URL")
      end

      [ "example.com", "ftp://example.com", "javascript:alert(1)", "https://", "https:///path", "https://exa mple.com" ].each do |url|
        it "rejects the link #{url.inspect}", :aggregate_failures do
          popup.link_url = url
          expect(popup).not_to be_valid
          expect(popup.errors[:link_url]).to include("must be a full web address starting with http:// or https://")
        end
      end

      it "limits the link to 2,000 characters", :aggregate_failures do
        popup.link_url = "https://example.com/#{"a" * 1_981}"
        expect(popup).not_to be_valid
        expect(popup.errors[:link_url]).to include("is too long (maximum is 2000 characters)")

        popup.link_url = "https://example.com/#{"a" * 1_980}"
        expect(popup).to be_valid
      end
    end

    describe "max views" do
      it "is needed for a limited popup", :aggregate_failures do
        popup.frequency = :limited
        expect(popup).not_to be_valid
        expect(popup.errors[:max_views]).to include("is not a number")
      end

      it "is between 2 and 50 for a limited popup", :aggregate_failures do
        popup.frequency = :limited
        { 1 => false, 2 => true, 50 => true, 51 => false }.each do |max_views, valid|
          popup.max_views = max_views
          expect(popup.valid?).to be(valid), "max_views #{max_views}"
        end
        expect(popup.errors[:max_views]).to include("must be in 2..50")
      end

      it "is a whole number", :aggregate_failures do
        popup.assign_attributes(frequency: :limited, max_views: "2.5")
        expect(popup).not_to be_valid
        expect(popup.errors[:max_views]).to include("must be an integer")
      end

      it "is kept for a limited popup" do
        popup = create(:popup, :limited, max_views: 7)
        expect(popup.reload.max_views).to eq(7)
      end

      %i[once always].each do |frequency|
        it "is cleared for a #{frequency} popup", :aggregate_failures do
          popup.assign_attributes(frequency: frequency, max_views: 99)
          expect(popup).to be_valid
          expect(popup.max_views).to be_nil
        end
      end
    end

    describe "schedule" do
      it "may have only a start, only an end, or neither", :aggregate_failures do
        expect(build(:popup, starts_at: now)).to be_valid
        expect(build(:popup, ends_at: now)).to be_valid
        expect(build(:popup, starts_at: nil, ends_at: nil)).to be_valid
      end

      it "ends after it starts", :aggregate_failures do
        popup.assign_attributes(starts_at: now, ends_at: now + 1.minute)
        expect(popup).to be_valid

        [ now, now - 1.minute ].each do |ends_at|
          popup.ends_at = ends_at
          expect(popup).not_to be_valid
          expect(popup.errors[:ends_at]).to include("must be after the start")
        end
      end
    end

    describe "body" do
      it "may be empty" do
        popup.body = nil
        expect(popup).to be_valid
      end

      it "allows up to 1,000 characters of text, not counting markup" do
        popup.body = "<p><strong>#{"a" * 1_000}</strong></p>"
        expect(popup).to be_valid
      end

      it "rejects more than 1,000 characters of text", :aggregate_failures do
        popup.body = "<p>#{"a" * 1_001}</p>"
        expect(popup).not_to be_valid
        expect(popup.errors[:body]).to include("is too long (1001 characters; the maximum is 1000)")
      end
    end
  end

  describe "database constraints" do
    let(:saved) { create(:popup) }

    {
      "popups_title_length" => { title: "x" * 81 },
      "popups_footer_text_length" => { footer_text: "x" * 161 },
      "popups_link_label_length" => { link_label: "x" * 41 },
      "popups_link_url_length" => { link_url: "https://#{"x" * 1_993}" },
      "popups_link_url_format" => { link_url: "javascript:alert(1)" },
      "popups_audience_check" => { audience: "staff" },
      "popups_frequency_check" => { frequency: "daily" },
      "popups_max_views_check" => { max_views: 3 }
    }.each do |constraint, columns|
      it "enforces #{constraint}" do
        expect { saved.update_columns(columns) }.to raise_error(ActiveRecord::StatementInvalid, /#{constraint}/)
      end
    end

    it "enforces a view limit for limited popups" do
      expect { saved.update_columns(frequency: "limited") }.to raise_error(ActiveRecord::StatementInvalid, /popups_max_views_check/)
    end

    it "enforces the view limit range" do
      expect { saved.update_columns(frequency: "limited", max_views: 51) }
        .to raise_error(ActiveRecord::StatementInvalid, /popups_max_views_check/)
    end

    it "enforces the schedule" do
      expect { saved.update_columns(starts_at: now, ends_at: now) }.to raise_error(ActiveRecord::StatementInvalid, /popups_schedule_check/)
    end
  end

  describe ".newest_first" do
    it "orders by creation, newest first, then by id", :aggregate_failures do
      project = create(:project)
      older = create(:popup, project: project, created_at: now - 1.day)
      tied_first = create(:popup, project: project, created_at: now)
      tied_second = create(:popup, project: project, created_at: now)

      expect(project.popups.newest_first).to eq([ tied_second, tied_first, older ])
    end
  end

  describe ".live" do
    let(:project) { create(:project) }

    def popup_with(**attributes) = create(:popup, :active, project: project, **attributes)

    it "includes active popups inside their schedule at the given time" do
      always_on = popup_with
      started = popup_with(starts_at: now - 1.hour)
      starting_now = popup_with(starts_at: now)
      not_ended = popup_with(ends_at: now + 1.second)
      within = popup_with(starts_at: now - 1.day, ends_at: now + 1.day)
      popup_with(starts_at: now + 1.second)
      popup_with(ends_at: now)
      popup_with(starts_at: now - 2.days, ends_at: now - 1.day)
      create(:popup, project: project)

      expect(project.popups.live(now)).to contain_exactly(always_on, started, starting_now, not_ended, within)
    end

    it "uses the current time by default", :aggregate_failures do
      travel_to(now) do
        current = popup_with(starts_at: now - 1.minute)
        popup_with(starts_at: now + 1.minute)

        expect(project.popups.live).to contain_exactly(current)
      end
    end
  end

  describe ".due_for" do
    let(:viewer) { "user:42" }

    def viewed(popup, times, by: viewer) = create(:popup_view, popup: popup, viewer: by, views_count: times)

    it "includes a once popup until the viewer has seen it", :aggregate_failures do
      unseen = create(:popup)
      seen = create(:popup).tap { |popup| viewed(popup, 1) }

      expect(described_class.due_for(viewer)).to contain_exactly(unseen)
      expect(described_class.due_for("user:43")).to contain_exactly(unseen, seen)
    end

    it "includes a limited popup until the viewer has seen it max_views times" do
      under = create(:popup, :limited, max_views: 3).tap { |popup| viewed(popup, 2) }
      create(:popup, :limited, max_views: 3).tap { |popup| viewed(popup, 3) }
      fresh = create(:popup, :limited)

      expect(described_class.due_for(viewer)).to contain_exactly(under, fresh)
    end

    it "always includes an always popup" do
      always = create(:popup, frequency: :always).tap { |popup| viewed(popup, 500) }

      expect(described_class.due_for(viewer)).to contain_exactly(always)
    end

    it "counts a popup viewed zero times as unseen" do
      zero = create(:popup).tap { |popup| viewed(popup, 0) }

      expect(described_class.due_for(viewer)).to contain_exactly(zero)
    end
  end

  describe "#link_text" do
    it "is the button text when there is one" do
      popup.assign_attributes(link_url: "https://example.com", link_label: "See the schedule")
      expect(popup.link_text).to eq("See the schedule")
    end

    it "falls back to Learn more" do
      expect(popup.link_text).to eq("Learn more")
    end
  end

  describe "#frequency_text" do
    it "describes each frequency", :aggregate_failures do
      expect(build(:popup).frequency_text).to eq("Once per person")
      expect(build(:popup, :limited, max_views: 5).frequency_text).to eq("Up to 5 times per person")
      expect(build(:popup, frequency: :always).frequency_text).to eq("On every page view")
    end
  end

  describe "#state" do
    it "is inactive when switched off, whatever the schedule" do
      expect(build(:popup, starts_at: now - 1.day, ends_at: now + 1.day).state(now)).to eq("inactive")
    end

    it "is live when active with no schedule" do
      expect(build(:popup, :active).state(now)).to eq("live")
    end

    it "is scheduled before it starts, and live from the start", :aggregate_failures do
      expect(build(:popup, :active, starts_at: now + 1.second).state(now)).to eq("scheduled")
      expect(build(:popup, :active, starts_at: now).state(now)).to eq("live")
    end

    it "is ended from its end, and live before it", :aggregate_failures do
      expect(build(:popup, :active, ends_at: now).state(now)).to eq("ended")
      expect(build(:popup, :active, starts_at: now - 1.day, ends_at: now + 1.second).state(now)).to eq("live")
    end

    it "uses the current time by default" do
      travel_to(now) do
        expect(build(:popup, :active, ends_at: now).state).to eq("ended")
      end
    end
  end
end

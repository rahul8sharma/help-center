require "rails_helper"

RSpec.describe Widget::ShowPopup do
  let(:project) { create(:project) }
  let(:now) { Time.zone.local(2026, 11, 12, 12, 0, 0) }
  let(:clock) { class_double(Time, current: now) }
  let(:session) { WidgetSession.new(project_id: project.id, visitor_token: WidgetHelpers::VISITOR) }

  def show(as: session) = described_class.call(project: project, session: as, clock: clock)

  def verified_session(user_id: "42", roles: [], visitor_token: SecureRandom.uuid)
    WidgetSession.new(project_id: project.id, visitor_token: visitor_token, user_id: user_id, verified: true, roles: roles)
  end

  it "shows nothing, and counts nothing, when the project has no popups", :aggregate_failures do
    expect(show).to be_nil
    expect(PopupView.count).to eq(0)
  end

  it "shows a live popup and counts the view for this visitor at the clock's time", :aggregate_failures do
    popup = create(:popup, :active, project: project)

    expect(show).to eq(popup)
    expect(popup.views.sole).to have_attributes(viewer: "visitor:#{WidgetHelpers::VISITOR}", views_count: 1, last_viewed_at: now)
    expect(clock).to have_received(:current).once
  end

  it "leaves out inactive popups" do
    create(:popup, project: project)

    expect(show).to be_nil
  end

  it "leaves out another project's popups" do
    create(:popup, :active)

    expect(show).to be_nil
  end

  describe "the schedule" do
    it "shows a popup from its start until its end, by the clock", :aggregate_failures do
      create(:popup, :active, project: project, frequency: :always, starts_at: now + 1.minute)
      create(:popup, :active, project: project, frequency: :always, ends_at: now)
      running = create(:popup, :active, project: project, frequency: :always, starts_at: now, ends_at: now + 1.minute)

      expect(show).to eq(running)
    end

    it "shows nothing when every popup is out of its schedule" do
      create(:popup, :active, project: project, starts_at: now + 1.day)

      expect(show).to be_nil
    end
  end

  describe "frequency" do
    it "shows a once popup once per visitor", :aggregate_failures do
      popup = create(:popup, :active, project: project)

      expect(show).to eq(popup)
      expect(show).to be_nil
      expect(popup.views.sole.views_count).to eq(1)
    end

    it "shows a limited popup up to its limit", :aggregate_failures do
      popup = create(:popup, :active, :limited, project: project, max_views: 2)

      expect([ show, show, show ]).to eq([ popup, popup, nil ])
      expect(popup.views.sole.views_count).to eq(2)
    end

    it "shows an always popup on every page view, counting each", :aggregate_failures do
      popup = create(:popup, :active, project: project, frequency: :always)

      expect([ show, show, show ]).to eq([ popup, popup, popup ])
      expect(popup.views.sole.views_count).to eq(3)
    end
  end

  describe "who counts as one person" do
    let!(:popup) { create(:popup, :active, project: project) }

    it "counts each browser of an anonymous visitor separately", :aggregate_failures do
      other_browser = WidgetSession.new(project_id: project.id, visitor_token: "visitor-fedcba9876543210")

      expect(show).to eq(popup)
      expect(show(as: other_browser)).to eq(popup)
      expect(popup.views.pluck(:viewer)).to contain_exactly("visitor:#{WidgetHelpers::VISITOR}", "visitor:visitor-fedcba9876543210")
    end

    it "counts a verified user once across browsers", :aggregate_failures do
      expect(show(as: verified_session)).to eq(popup)
      expect(show(as: verified_session)).to be_nil
      expect(popup.views.sole).to have_attributes(viewer: "user:42", views_count: 1)
    end

    it "counts another verified user separately" do
      show(as: verified_session)

      expect(show(as: verified_session(user_id: "43"))).to eq(popup)
    end
  end

  describe "roles" do
    let(:exhibitor) { create(:role, project: project, key: "exhibitor") }
    let!(:for_exhibitors) { create(:popup, :active, project: project, audience: :restricted, roles: [ exhibitor ]) }

    it "shows a restricted popup to a verified visitor with one of its roles" do
      expect(show(as: verified_session(roles: [ "exhibitor" ]))).to eq(for_exhibitors)
    end

    it "hides it from a verified visitor with other roles" do
      expect(show(as: verified_session(roles: [ "buyer" ]))).to be_nil
    end

    it "hides it from an unverified visitor who claims the role" do
      unverified = WidgetSession.new(project_id: project.id, visitor_token: WidgetHelpers::VISITOR, user_id: "42", roles: [ "exhibitor" ])

      expect(show(as: unverified)).to be_nil
    end

    it "falls back to a popup for everyone" do
      for_everyone = create(:popup, :active, project: project, created_at: now - 1.day)

      expect(show).to eq(for_everyone)
    end
  end

  describe "with several due popups" do
    it "shows the newest, then the next newest once that one's done", :aggregate_failures do
      older = create(:popup, :active, project: project, created_at: now - 1.day)
      newer = create(:popup, :active, project: project, created_at: now - 1.hour)

      expect([ show, show, show ]).to eq([ newer, older, nil ])
    end

    it "shows only one per page view" do
      create_list(:popup, 2, :active, project: project)

      expect { show }.to change(PopupView, :count).by(1)
    end
  end

  it "uses the real clock by default", :aggregate_failures do
    popup = create(:popup, :active, project: project, starts_at: 1.minute.ago)
    create(:popup, :active, project: project, starts_at: 1.minute.from_now)

    expect(described_class.call(project: project, session: session)).to eq(popup)
    expect(popup.views.sole.last_viewed_at).to be_within(1.minute).of(Time.current)
  end
end

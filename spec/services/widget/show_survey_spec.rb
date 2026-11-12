require "rails_helper"

RSpec.describe Widget::ShowSurvey do
  let(:project) { create(:project) }
  let(:now) { Time.zone.local(2026, 11, 12, 12, 0, 0) }
  let(:clock) { class_double(Time, current: now) }
  let(:session) { WidgetSession.new(project_id: project.id, visitor_token: WidgetHelpers::VISITOR) }
  let(:viewer) { "visitor:#{WidgetHelpers::VISITOR}" }

  def show(as: session) = described_class.call(project: project, session: as, clock: clock)

  def verified_session(user_id: "42", roles: [], visitor_token: SecureRandom.uuid)
    WidgetSession.new(project_id: project.id, visitor_token: visitor_token, user_id: user_id, verified: true, roles: roles)
  end

  it "asks nothing, and counts nothing, when the project has no surveys", :aggregate_failures do
    expect(show).to be_nil
    expect(NpsSurveyView.count).to eq(0)
  end

  it "asks a live survey and counts the view for this visitor at the clock's time", :aggregate_failures do
    survey = create(:nps_survey, :active, project: project)

    expect(show).to eq(survey)
    expect(survey.views.sole).to have_attributes(viewer: viewer, views_count: 1, last_viewed_at: now)
    expect(clock).to have_received(:current).once
  end

  it "leaves out inactive surveys, another project's and those out of their schedule" do
    create(:nps_survey, project: project)
    create(:nps_survey, :active)
    create(:nps_survey, :active, project: project, starts_at: now + 1.minute)
    create(:nps_survey, :active, project: project, ends_at: now)

    expect(show).to be_nil
  end

  describe "frequency" do
    it "asks a once survey once per visitor", :aggregate_failures do
      survey = create(:nps_survey, :active, project: project)

      expect([ show, show ]).to eq([ survey, nil ])
      expect(survey.views.sole.views_count).to eq(1)
    end

    it "asks a limited survey up to its limit" do
      survey = create(:nps_survey, :active, :limited, project: project, max_views: 2)

      expect([ show, show, show ]).to eq([ survey, survey, nil ])
    end

    it "asks an always survey on every page view" do
      survey = create(:nps_survey, :active, project: project, frequency: :always)

      expect([ show, show, show ]).to eq([ survey, survey, survey ])
    end
  end

  describe "once answered" do
    it "never asks the visitor again, even an always survey", :aggregate_failures do
      survey = create(:nps_survey, :active, project: project, frequency: :always)
      create(:nps_response, nps_survey: survey, viewer: viewer)

      expect(show).to be_nil
      expect(NpsSurveyView.count).to eq(0)
    end

    it "keeps asking others" do
      survey = create(:nps_survey, :active, project: project, frequency: :always)
      create(:nps_response, nps_survey: survey, viewer: "user:42")

      expect(show).to eq(survey)
    end

    it "moves on to the next survey" do
      older = create(:nps_survey, :active, project: project, created_at: now - 1.day)
      newer = create(:nps_survey, :active, project: project, frequency: :always, created_at: now - 1.hour)
      create(:nps_response, nps_survey: newer, viewer: viewer)

      expect(show).to eq(older)
    end
  end

  describe "who counts as one person" do
    let!(:survey) { create(:nps_survey, :active, project: project) }

    it "counts a verified user once across browsers, by their user id", :aggregate_failures do
      expect(show(as: verified_session)).to eq(survey)
      expect(show(as: verified_session)).to be_nil
      expect(survey.views.sole).to have_attributes(viewer: "user:42", views_count: 1)
    end

    it "treats a verified user's answer as theirs on any browser" do
      create(:nps_response, nps_survey: survey, viewer: "user:42")

      expect(show(as: verified_session)).to be_nil
    end
  end

  describe "roles" do
    let(:exhibitor) { create(:role, project: project, key: "exhibitor") }
    let!(:for_exhibitors) { create(:nps_survey, :active, project: project, audience: :restricted, roles: [ exhibitor ]) }

    it "asks a verified visitor with one of its roles" do
      expect(show(as: verified_session(roles: [ "exhibitor" ]))).to eq(for_exhibitors)
    end

    it "doesn't ask a verified visitor with other roles, or an anonymous one", :aggregate_failures do
      expect(show(as: verified_session(roles: [ "buyer" ]))).to be_nil
      expect(show).to be_nil
    end
  end

  it "asks the newest of several due surveys, one per page view", :aggregate_failures do
    create(:nps_survey, :active, project: project, created_at: now - 1.day)
    newer = create(:nps_survey, :active, project: project, created_at: now - 1.hour)

    expect { expect(show).to eq(newer) }.to change(NpsSurveyView, :count).by(1)
  end

  it "uses the real clock by default", :aggregate_failures do
    survey = create(:nps_survey, :active, project: project, starts_at: 1.minute.ago)
    create(:nps_survey, :active, project: project, starts_at: 1.minute.from_now)

    expect(described_class.call(project: project, session: session)).to eq(survey)
    expect(survey.views.sole.last_viewed_at).to be_within(1.minute).of(Time.current)
  end
end

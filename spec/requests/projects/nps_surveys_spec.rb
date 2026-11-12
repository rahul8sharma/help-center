require "rails_helper"

RSpec.describe "Project NPS surveys" do
  let(:project) { create(:project, name: "OneView") }
  let(:exhibitor) { create(:role, project: project, name: "Exhibitor", key: "exhibitor") }
  let(:valid_params) do
    { name: "Q4 NPS", question: "How likely are you to recommend OneView?", low_label: "Never", high_label: "Already have",
      detractor_follow_up: "What went wrong?", passive_follow_up: "What's missing?", promoter_follow_up: "What do you like?",
      thank_you_message: "Thanks a lot!", audience: "everyone", frequency: "once", max_views: "", starts_at: "", ends_at: "",
      active: "1" }
  end

  def answers(survey, *scores, **attributes) = scores.each { |score| create(:nps_response, nps_survey: survey, score: score, **attributes) }

  describe "GET index" do
    it "says when there are none", :aggregate_failures do
      get project_nps_surveys_path(project)

      expect(response).to have_http_status(:ok)
      assert_select "title", text: /NPS surveys · OneView/
      assert_select "p", text: "No surveys yet"
      assert_select "a[href=?]", new_project_nps_survey_path(project), text: "New survey"
      assert_select "table", count: 0
      assert_select "nav[aria-label=Pagination]", count: 0
    end

    it "lists each survey with its state, audience, frequency, answers, score and actions", :aggregate_failures do
      live = create(:nps_survey, :active, project: project, name: "Live one", question: "Recommend us?", frequency: :always)
      answers(live, 10, 9, 0)
      create_list(:nps_survey_view, 4, nps_survey: live)
      create(:nps_survey, :limited, project: project, name: "Quiet one", audience: :restricted, roles: [ exhibitor ])

      get project_nps_surveys_path(project)

      assert_select "tbody tr", count: 2
      assert_select "tr", text: /Live one/ do
        assert_select "a[href=?]", project_nps_survey_path(project, live), text: "Live one"
        assert_select ".badge", text: "Live"
        assert_select "p[title='Recommend us?']", text: "Recommend us?"
        assert_select "span.chip", text: "Everyone"
        assert_select "td", text: "On every page view"
        assert_select "td", text: /3 people\s+75% of 4 shown/
        assert_select "p", text: "+33"
        assert_select "[role=img][aria-label='67% promoters, 0% passives, 33% detractors']" do
          assert_select "span", count: 2
          assert_select "span.bg-nps-passive", count: 0
        end
        assert_select "a[aria-label='Results of Live one'][href=?]", project_nps_survey_path(project, live)
        assert_select "a[aria-label='Edit Live one'][href=?]", edit_project_nps_survey_path(project, live)
        assert_select "form[action=?][data-turbo-confirm='Delete Live one and all its responses?']", project_nps_survey_path(project, live)
        assert_select "button[aria-label^=Deactivate]", count: 0
      end
      assert_select "tr", text: /Quiet one/ do
        assert_select ".badge", text: "Inactive"
        assert_select "li.chip", text: "Exhibitor"
        assert_select "td", text: "Up to 3 times per person"
        assert_select "td", text: /0 people\s+Not shown yet/
        assert_select "span", text: "No answers yet"
      end
      assert_select "ul[aria-label=Legend] li", count: 3
      assert_select "nav[aria-label=Pagination]", text: /Showing 1–2 of 2 surveys/
    end

    it "shows a score of zero without a sign, and a negative one with it", :aggregate_failures do
      even = create(:nps_survey, project: project, name: "Even")
      answers(even, 10, 0)
      low = create(:nps_survey, project: project, name: "Low")
      answers(low, 1, 7)

      get project_nps_surveys_path(project)

      assert_select "tr", text: /Even/ do
        assert_select "p", text: "0"
      end
      assert_select "tr", text: /Low/ do
        assert_select "p", text: "-50"
      end
    end

    it "leaves out another project's surveys" do
      create(:nps_survey, name: "Elsewhere")
      get project_nps_surveys_path(project)

      expect(response.body).not_to include("Elsewhere")
    end

    it "shows 10 per page, newest first", :aggregate_failures do
      create_list(:nps_survey, 11, project: project)
      oldest = project.nps_surveys.order(:created_at, :id).first

      get project_nps_surveys_path(project)
      assert_select "tbody tr", count: 10
      assert_select "nav[aria-label=Pagination] a[rel=next][href=?]", project_nps_surveys_path(project, page: 2)
      expect(response.body).not_to include(">#{oldest.name}<")

      get project_nps_surveys_path(project, page: 2)
      assert_select "tbody tr", count: 1
      assert_select "tbody tr", text: /#{oldest.name}/
      assert_select "nav[aria-label=Pagination] a[rel=prev][href=?]", project_nps_surveys_path(project)
    end

    it "is a 404 for an unknown project" do
      get project_nps_surveys_path(project_slug: "missing")

      expect(response).to have_http_status(:not_found)
    end
  end

  describe "GET show" do
    let(:survey) do
      create(:nps_survey, :active, :worded, project: project, name: "Q4 NPS", question: "How likely are you to recommend OneView?")
    end

    it "heads the page with the survey's state, actions and tabs, Overview current", :aggregate_failures do
      get project_nps_survey_path(project, survey)

      expect(response).to have_http_status(:ok)
      assert_select "title", text: /Q4 NPS · OneView/
      assert_select "a[href=?]", project_nps_surveys_path(project), text: "NPS surveys"
      assert_select "h2", text: /Q4 NPS/ do
        assert_select ".badge", text: "Live"
      end
      assert_select "button[aria-label='Deactivate Q4 NPS']"
      assert_select "a[href=?]", edit_project_nps_survey_path(project, survey), text: "Edit"
      assert_select "form[action=?][data-turbo-confirm]", project_nps_survey_path(project, survey) do
        assert_select "button", text: "Delete"
      end
      assert_select "nav[aria-label='Survey results'] a", count: 2
      assert_select "nav[aria-label='Survey results'] a[aria-current=page][href=?]", project_nps_survey_path(project, survey), text: "Overview"
      assert_select "nav[aria-label='Survey results'] a[href=?]:not([aria-current])", project_nps_survey_responses_path(project, survey),
                    text: "Responses"
    end

    it "describes the survey: question, follow-ups, audience, frequency and schedule", :aggregate_failures do
      survey.update!(passive_follow_up: nil, frequency: :always, starts_at: Time.zone.local(2026, 12, 1, 9, 0))
      get project_nps_survey_path(project, survey)

      assert_select "section[aria-labelledby=setup_title]" do
        assert_select "dd", text: "How likely are you to recommend OneView?"
        assert_select "dt", text: "Follow-up, 0–6"
        assert_select "dd", text: "We're sorry to hear that. What could we do better?"
        assert_select "dt", text: "Follow-up, 7–8"
        assert_select "dd span", text: "None: thanks them straight away"
        assert_select "dd", text: "Great to hear! What do you like most?"
        assert_select "dd", text: "Everyone"
        assert_select "dd", text: "On every page view, until they answer"
        assert_select "dd", text: "From 01 Dec 09:00 UTC"
      end
    end

    it "says how many were shown a live survey nobody has answered", :aggregate_failures do
      create_list(:nps_survey_view, 2, nps_survey: survey)
      get project_nps_survey_path(project, survey)

      assert_select "p", text: "No answers yet"
      expect(response.body).to include("Shown to 2 people so far. Results appear here as people answer.")
      assert_select "svg[aria-label='NPS by week']", count: 0
    end

    it "asks to activate a survey that isn't live", :aggregate_failures do
      survey.update!(active: false)
      get project_nps_survey_path(project, survey)

      expect(response.body).to include("Activate the survey to start asking.")
      assert_select "button[aria-label='Activate Q4 NPS']"
    end

    describe "with answers" do
      let(:now) { Time.zone.local(2026, 11, 12, 12, 0) }

      before do
        travel_to(now)
        # Two weeks in a row, a gap, then one week alone: a line and a lone point.
        answers(survey, 10, 9, 9, 9, 9, 9, 9, 9, 9, 9, 7, 0, created_at: now - 1.hour)
        answers(survey, 3, created_at: now - 1.week)
        answers(survey, 10, created_at: now - 4.weeks)
        survey.responses.where(score: 0).update_all(comment: "Too slow")
        create_list(:nps_survey_view, 20, nps_survey: survey)
      end

      after { travel_back }

      it "shows the score, the counts behind it, the response rate and the comments", :aggregate_failures do
        get project_nps_survey_path(project, survey)

        assert_select "section[aria-labelledby=nps_label]" do
          assert_select "p.text-5xl", text: "+64"
          assert_select "[role=img][aria-label='79% promoters, 7% passives, 14% detractors']"
        end
        expect(response.body).to include("14", "20 people shown", "70%")
        assert_select "a[href=?]", project_nps_survey_responses_path(project, survey, comments: 1), text: "Read them"
      end

      it "splits the answers into the three groups, printing shares that fit", :aggregate_failures do
        get project_nps_survey_path(project, survey)

        assert_select "section[aria-labelledby=split_title]" do
          assert_select "div[title='Promoters: 11 (79%)']", text: "79%"
          assert_select "div[title='Detractors: 2 (14%)']", text: "14%"
          assert_select "div[title='Passives: 1 (7%)']", text: ""
          assert_select "dd", text: "1 (7%)"
        end
      end

      it "charts the answers per score, with a table", :aggregate_failures do
        get project_nps_survey_path(project, survey)

        assert_select "section[aria-labelledby=scores_title]" do
          assert_select "div[title='Score 9: 9 answers'] span.bg-nps-promoter"
          assert_select "div[title='Score 9: 9 answers'] span.absolute", text: "9"
          assert_select "div[title='Score 5: 0 answers'] span", count: 0
          assert_select "div[title='Score 0: 1 answer'] span.bg-nps-detractor"
          assert_select "tbody tr", count: 11
          assert_select "tbody tr", text: /7\s*Passive\s*1/
        end
      end

      it "charts the score week by week, joining consecutive weeks", :aggregate_failures do
        get project_nps_survey_path(project, survey)

        assert_select "svg[aria-label='NPS by week']" do
          assert_select "polyline", count: 1
          assert_select "circle", count: 3
          assert_select "circle title", text: "Week of Nov 09: NPS 75 from 12 answers"
          assert_select "circle title", text: "Week of Nov 02: NPS -100 from 1 answer"
          assert_select "text", text: "Aug 24"
          assert_select "text", text: "Nov 09"
        end
      end
    end

    it "shows no response rate when answers outlast the views counted" do
      answers(survey, 9)
      get project_nps_survey_path(project, survey)

      assert_select "section", text: /Response rate\s+—/
    end

    it "is a 404 for another project's survey" do
      get project_nps_survey_path(project, create(:nps_survey))

      expect(response).to have_http_status(:not_found)
    end
  end

  describe "GET new" do
    it "fills the form with the default wording beside a live preview", :aggregate_failures do
      exhibitor
      get new_project_nps_survey_path(project)

      expect(response).to have_http_status(:ok)
      assert_select "title", text: /New survey · OneView/
      assert_select "input[name='nps_survey[name]'][value='OneView NPS'][maxlength='80'][required]"
      assert_select "input[name='nps_survey[question]'][maxlength='160'][value=?]", "How likely are you to recommend OneView to a friend or colleague?"
      assert_select "input[name='nps_survey[low_label]'][value='Not likely'][maxlength='40']"
      assert_select "input[name='nps_survey[detractor_follow_up]'][data-group=detractor]"
      assert_select "input[name='nps_survey[thank_you_message]'][value='Thank you for your feedback!']"
      assert_select "input[name='nps_survey[role_ids][]'][value=?]", exhibitor.id.to_s
      assert_select "input[name='nps_survey[frequency]'][value=once][checked]"
      assert_select "input[name='nps_survey[max_views]'][min='2'][max='50']"
      assert_select "input[name='nps_survey[active]'][type=checkbox]"
      assert_select "input[type=submit][value='Create survey']"
      assert_select "a[href=?]", project_nps_surveys_path(project), text: "Cancel"
      expect(response.body).to include("Nobody is asked again once they&#39;ve answered.", "Only active surveys are shown.")
    end

    it "previews every step of the card, with nothing to submit", :aggregate_failures do
      get new_project_nps_survey_path(project)

      assert_select "[data-controller=survey-preview] .survey-preview" do
        assert_select "#popup", count: 0
        assert_select "[data-survey-step=score] h1[data-survey-preview-target=question]",
                      text: "How likely are you to recommend OneView to a friend or colleague?"
        assert_select "[data-survey-step=score] button[type=button][name=score][disabled]", count: 11
        assert_select "button[aria-label=Close][disabled]"
        assert_select "[data-survey-step=follow_up] [data-survey-preview-target=score]", text: "9"
        assert_select "[data-survey-step=follow_up] label[data-survey-preview-target=followUp]", text: "Great to hear! What do you like most?"
        assert_select "[data-survey-step=follow_up] textarea[disabled]"
        assert_select "[data-survey-step=thanks] [data-survey-preview-target=thanks]", text: "Thank you for your feedback!"
        assert_select "[data-auto-close]", count: 0
        assert_select "[data-popup-close]", count: 0
      end
      assert_select "input[type=radio][name=preview_step]", count: 3
      assert_select "input[type=radio][name=preview_step][value=score][checked]"
    end
  end

  describe "POST create" do
    it "creates an active survey, logging it", :aggregate_failures do
      expect { post project_nps_surveys_path(project), params: { nps_survey: valid_params } }.to change(project.nps_surveys, :count).by(1)

      survey = project.nps_surveys.sole
      expect(response).to redirect_to(project_nps_survey_path(project, survey))
      expect(flash[:notice]).to eq("Survey created and active.")
      expect(survey).to have_attributes(name: "Q4 NPS", question: "How likely are you to recommend OneView?", low_label: "Never",
                                        high_label: "Already have", detractor_follow_up: "What went wrong?",
                                        passive_follow_up: "What's missing?", promoter_follow_up: "What do you like?",
                                        thank_you_message: "Thanks a lot!", frequency: "once", max_views: nil, active: true)
      expect(AuditEvent.sole).to have_attributes(auditable_type: "NpsSurvey", auditable_id: survey.id, auditable_label: "Q4 NPS",
                                                 action: "created", source: "staff")
      expect(AuditEvent.sole.changeset).to include("name" => [ nil, "Q4 NPS" ], "active" => [ false, true ])
    end

    it "creates an inactive, limited, scheduled survey for some roles", :aggregate_failures do
      post project_nps_surveys_path(project), params: {
        nps_survey: valid_params.merge(active: "0", audience: "restricted", role_ids: [ "", exhibitor.id.to_s ], frequency: "limited",
                                       max_views: "4", starts_at: "2026-12-01T09:00", ends_at: "2026-12-02T17:30")
      }

      survey = project.nps_surveys.sole
      expect(flash[:notice]).to eq("Survey created. It's inactive until you activate it.")
      expect(survey).to have_attributes(active: false, frequency: "limited", max_views: 4, roles: [ exhibitor ],
                                        starts_at: Time.zone.local(2026, 12, 1, 9, 0), ends_at: Time.zone.local(2026, 12, 2, 17, 30))
      expect(AuditEvent.sole.changeset["roles"]).to eq([ [], %w[exhibitor] ])
    end

    it "re-renders the form with errors, logging nothing", :aggregate_failures do
      expect { post project_nps_surveys_path(project), params: { nps_survey: valid_params.merge(name: "", frequency: "limited") } }
        .not_to change(NpsSurvey, :count)

      expect(response).to have_http_status(:unprocessable_content)
      expect(response.body).to include("Name can&#39;t be blank", "Max views is not a number")
      assert_select "input[type=submit][value='Create survey']"
      assert_select "a[href=?]", project_nps_surveys_path(project), text: "Cancel"
      expect(AuditEvent.count).to eq(0)
    end

    it "is a 400 without survey params" do
      post project_nps_surveys_path(project), params: { name: "x" }

      expect(response).to have_http_status(:bad_request)
    end
  end

  describe "GET edit" do
    it "renders the form filled in, cancelling back to the survey", :aggregate_failures do
      survey = create(:nps_survey, :limited, project: project, name: "Q4 NPS", question: "Recommend us?")
      get edit_project_nps_survey_path(project, survey)

      expect(response).to have_http_status(:ok)
      assert_select "title", text: /Edit Q4 NPS · OneView/
      assert_select "input[name='nps_survey[name]'][value='Q4 NPS']"
      assert_select "input[name='nps_survey[frequency]'][value=limited][checked]"
      assert_select "input[name='nps_survey[max_views]'][value='3']"
      assert_select "input[type=submit][value='Save survey']"
      assert_select "a[href=?]", project_nps_survey_path(project, survey), text: "Cancel"
      assert_select ".survey-preview h1", text: "Recommend us?"
    end

    it "is a 404 for another project's survey" do
      get edit_project_nps_survey_path(project, create(:nps_survey))

      expect(response).to have_http_status(:not_found)
    end
  end

  describe "PATCH update" do
    let(:survey) { create(:nps_survey, :limited, project: project, name: "Old name") }

    it "updates the survey, logging the change", :aggregate_failures do
      patch project_nps_survey_path(project, survey), params: { nps_survey: { name: "New name", frequency: "always" } }

      expect(response).to redirect_to(project_nps_survey_path(project, survey))
      expect(flash[:notice]).to eq("Survey updated.")
      expect(survey.reload).to have_attributes(name: "New name", frequency: "always", max_views: nil)
      expect(AuditEvent.sole).to have_attributes(auditable_type: "NpsSurvey", action: "updated", auditable_label: "New name")
      expect(AuditEvent.sole.changeset).to eq("name" => [ "Old name", "New name" ], "frequency" => %w[limited always], "max_views" => [ 3, nil ])
    end

    it "re-renders the form with errors, logging nothing", :aggregate_failures do
      patch project_nps_survey_path(project, survey), params: { nps_survey: { starts_at: "2026-12-02T09:00", ends_at: "2026-12-01T09:00" } }

      expect(response).to have_http_status(:unprocessable_content)
      expect(response.body).to include("Ends at must be after the start")
      assert_select "input[type=submit][value='Save survey']"
      expect(survey.reload.starts_at).to be_nil
      expect(AuditEvent.count).to eq(0)
    end

    it "is a 404 for another project's survey", :aggregate_failures do
      other = create(:nps_survey, name: "Theirs")
      patch project_nps_survey_path(project, other), params: { nps_survey: { name: "Hijacked" } }

      expect(response).to have_http_status(:not_found)
      expect(other.reload.name).to eq("Theirs")
    end
  end

  describe "DELETE destroy" do
    it "deletes the survey with its responses, views and role links, logging it", :aggregate_failures do
      survey = create(:nps_survey, project: project, name: "Q4 NPS", audience: :restricted, roles: [ exhibitor ])
      create(:nps_survey_view, nps_survey: survey)
      create(:nps_response, nps_survey: survey)

      expect { delete project_nps_survey_path(project, survey) }
        .to change(NpsSurvey, :count).by(-1).and change(NpsSurveyView, :count).by(-1)
        .and change(NpsResponse, :count).by(-1).and change(NpsSurveyRole, :count).by(-1)
      expect(response).to redirect_to(project_nps_surveys_path(project))
      expect(response).to have_http_status(:see_other)
      expect(flash[:notice]).to eq("Survey deleted, with its responses.")
      expect(exhibitor.reload).to be_persisted
      expect(AuditEvent.sole).to have_attributes(auditable_type: "NpsSurvey", action: "deleted", auditable_label: "Q4 NPS", changeset: {})
    end

    it "is a 404 for another project's survey", :aggregate_failures do
      other = create(:nps_survey)

      expect { delete project_nps_survey_path(project, other) }.not_to change(NpsSurvey, :count)
      expect(response).to have_http_status(:not_found)
    end
  end
end

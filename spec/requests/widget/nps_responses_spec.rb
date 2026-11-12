require "rails_helper"

# Answering an NPS survey inside the popup iframe: POST the score, then PATCH the comment.
RSpec.describe "Widget NPS responses" do
  include_context "a widget project"

  let(:survey) do
    create(:nps_survey, :active, :worded, project: project, name: "Q4 NPS", question: "How likely are you to recommend OneView?")
  end
  let(:viewer) { "visitor:#{WidgetHelpers::VISITOR}" }

  # As in the popup spec, URL helpers here would pick up the last page's token and path, so they're cleared.
  def response_path(of = survey, widget_key: project.widget_key) = widget_nps_survey_response_path(widget_key, of, token: nil, path: nil)

  def answer(score, of: survey, as: token, **params) = post(response_path(of), params: { token: as, score: score, **params })

  def comment(text, of: survey, as: token) = patch(response_path(of), params: { token: as, comment: text })

  describe "POST create" do
    it "saves the score at once and asks the follow-up question of the score's group", :aggregate_failures do
      expect { answer(9, path: "/exhibitors/dashboard") }.to change(NpsResponse, :count).by(1)

      expect(response).to have_http_status(:ok)
      expect(survey.responses.sole).to have_attributes(score: 9, viewer: viewer, comment: nil, page_url: "/exhibitors/dashboard",
                                                       external_user_id: nil, user_name: nil, user_email: nil)
      assert_select "title", text: "Q4 NPS · OneView"
      assert_select "#popup[data-placement=corner]:not([data-auto-close])" do
        assert_select "button[data-popup-close]"
        assert_select "p", text: "You answered 9"
        assert_select "label[for=nps_comment]", text: "Great to hear! What do you like most?"
        assert_select "form[method=post] input[name=_method][value=patch]"
        assert_select "textarea#nps_comment[name=comment][maxlength='2000']"
        assert_select "button[type=submit][name=comment][value='']", text: "Skip"
        assert_select "button[type=submit]", text: "Send"
        assert_select "[role=alert]", count: 0
        assert_select "button[name=score]", count: 0
      end
      expect(response.headers["Set-Cookie"]).to be_blank
      expect(response.headers["Content-Security-Policy"]).to include("frame-ancestors https://portal.example.com")
    end

    { 0 => "We're sorry to hear that. What could we do better?", 6 => "We're sorry to hear that. What could we do better?",
      7 => "Thanks! What would make it a 10?", 8 => "Thanks! What would make it a 10?",
      10 => "Great to hear! What do you like most?" }.each do |score, question|
      it "asks a #{NpsSurvey.group_for(score)} who gave #{score}: #{question}" do
        answer(score)

        assert_select "label[for=nps_comment]", text: question
      end
    end

    it "thanks them straight away, closing itself, when their group has no follow-up", :aggregate_failures do
      survey.update!(passive_follow_up: nil, thank_you_message: "Cheers!")
      answer(7)

      expect(survey.responses.sole.score).to eq(7)
      assert_select "#popup[data-placement=corner][data-auto-close='4000']" do
        assert_select "p", text: "Cheers!"
        assert_select "textarea", count: 0
      end
    end

    it "thanks them with the default message when the survey has none" do
      survey.update!(detractor_follow_up: nil, thank_you_message: nil)
      answer(2)

      assert_select "#popup p", text: "Thank you for your feedback!"
    end

    [ "11", "-1", "", "great" ].each do |score|
      it "re-asks the score, saving nothing, for a score of #{score.inspect}", :aggregate_failures do
        expect { answer(score) }.not_to change(NpsResponse, :count)

        expect(response).to have_http_status(:unprocessable_content)
        assert_select "#popup h1", text: "How likely are you to recommend OneView?"
        assert_select "button[name=score]", count: 11
      end
    end

    it "keeps one answer per person, updating the score when they answer again", :aggregate_failures do
      answer(3)
      expect { answer(10) }.not_to change(NpsResponse, :count)

      expect(survey.responses.sole.score).to eq(10)
    end

    it "notes a verified user's id, name and email, as one person on every browser", :aggregate_failures do
      verified = widget_token(project, user_id: "42", name: "Asha Rao", email: "asha@example.com", verified: true)
      answer(8, as: verified)
      answer(9, as: widget_token(project, visitor_token: "visitor-fedcba9876543210", user_id: "42", verified: true))

      expect(survey.responses.sole).to have_attributes(viewer: "user:42", score: 9, external_user_id: "42")
    end

    it "notes the name and email of an unverified visitor, but not their claimed user id" do
      answer(8, as: widget_token(project, user_id: "42", name: "Asha Rao", email: "asha@example.com"))

      expect(survey.responses.sole).to have_attributes(viewer: viewer, external_user_id: nil, user_name: "Asha Rao",
                                                       user_email: "asha@example.com")
    end

    it "takes the visitor from the loader's parameters without a token" do
      post response_path, params: { visitor: WidgetHelpers::VISITOR, score: 5 }

      expect(survey.responses.sole.viewer).to eq(viewer)
    end

    describe "a restricted survey" do
      let(:exhibitor) { create(:role, project: project, key: "exhibitor") }

      before { survey.update!(audience: :restricted, roles: [ exhibitor ]) }

      it "takes an answer from a verified visitor with one of its roles" do
        answer(9, as: widget_token(project, user_id: "42", verified: true, roles: [ "exhibitor" ]))

        expect(response).to have_http_status(:ok)
      end

      it "is a 404 for anyone else", :aggregate_failures do
        [ token, widget_token(project, user_id: "42", verified: true, roles: [ "buyer" ]),
          widget_token(project, user_id: "42", roles: [ "exhibitor" ]) ].each do |as|
          answer(9, as: as)
          expect(response).to have_http_status(:not_found)
        end
        expect(NpsResponse.count).to eq(0)
      end
    end

    {
      "an inactive survey" => -> { create(:nps_survey, project: project) },
      "a survey that hasn't started" => -> { create(:nps_survey, :active, project: project, starts_at: 1.hour.from_now) },
      "a survey that has ended" => -> { create(:nps_survey, :active, project: project, ends_at: 1.minute.ago) },
      "another project's survey" => -> { create(:nps_survey, :active) }
    }.each do |what, build_survey|
      it "is a 404 for #{what}", :aggregate_failures do
        expect { answer(9, of: instance_exec(&build_survey)) }.not_to change(NpsResponse, :count)

        expect(response).to have_http_status(:not_found)
      end
    end

    it "is the unavailable page for a disabled project", :aggregate_failures do
      survey
      project.update!(enabled: false)

      expect { answer(9) }.not_to change(NpsResponse, :count)
      expect(response).to have_http_status(:not_found)
      assert_select "h1", text: "Help isn't available right now"
    end
  end

  describe "PATCH update" do
    before { create(:nps_response, nps_survey: survey, viewer: viewer, score: 4) }

    it "saves the comment and thanks them", :aggregate_failures do
      comment("  The badge scanner was slow.  ")

      expect(response).to have_http_status(:ok)
      expect(survey.responses.sole).to have_attributes(score: 4, comment: "The badge scanner was slow.")
      assert_select "#popup[data-auto-close='4000'] p", text: "Thank you for your feedback!"
    end

    it "saves no comment when they skip it", :aggregate_failures do
      survey.responses.sole.update!(comment: "Earlier words")
      comment("")

      expect(response).to have_http_status(:ok)
      expect(survey.responses.sole.comment).to be_nil
    end

    it "re-asks the follow-up with the error for a comment over 2,000 characters", :aggregate_failures do
      comment("x" * 2_001)

      expect(response).to have_http_status(:unprocessable_content)
      expect(survey.responses.sole.comment).to be_nil
      assert_select "#popup" do
        assert_select "p", text: "You answered 4"
        assert_select "label[for=nps_comment]", text: "We're sorry to hear that. What could we do better?"
        assert_select "[role=alert]", text: "Comment is too long (maximum is 2000 characters)"
      end
    end

    it "is a 404 for someone who hasn't given a score", :aggregate_failures do
      comment("Hello", as: widget_token(project, visitor_token: "visitor-fedcba9876543210"))

      expect(response).to have_http_status(:not_found)
      expect(survey.responses.sole.comment).to be_nil
    end

    it "is a 404 once the survey is switched off", :aggregate_failures do
      survey.update!(active: false)
      comment("Too late")

      expect(response).to have_http_status(:not_found)
      expect(survey.responses.sole.comment).to be_nil
    end
  end
end

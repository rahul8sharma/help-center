require "rails_helper"

RSpec.describe NpsSurvey do
  subject(:survey) { build(:nps_survey) }

  describe "associations" do
    it { is_expected.to belong_to(:project) }
    it { is_expected.to have_many(:nps_survey_roles).dependent(:delete_all) }
    it { is_expected.to have_many(:roles).through(:nps_survey_roles) }
    it { is_expected.to have_many(:views).class_name("NpsSurveyView").dependent(:delete_all) }
    it { is_expected.to have_many(:responses).class_name("NpsResponse").dependent(:delete_all) }

    it "deletes its role links, views and responses with it, but not the roles", :aggregate_failures do
      saved = create(:nps_survey, :restricted)
      create(:nps_survey_view, nps_survey: saved)
      create(:nps_response, nps_survey: saved)

      expect { saved.destroy! }.to change(NpsSurveyRole, :count).by(-1)
        .and change(NpsSurveyView, :count).by(-1).and change(NpsResponse, :count).by(-1)
      expect(Role.count).to eq(1)
    end
  end

  it_behaves_like "a role audience", label: :name

  it_behaves_like "display rules"

  describe "normalization" do
    it "squishes every text", :aggregate_failures do
      survey.assign_attributes(name: "  Q4   NPS ", question: " How  likely? \n", low_label: " Not  at all ", high_label: " Very ",
                               detractor_follow_up: " Why? ", passive_follow_up: " What  else? ", promoter_follow_up: "\tWhat do you like? ",
                               thank_you_message: "  Thanks! ")
      expect(survey).to have_attributes(name: "Q4 NPS", question: "How likely?", low_label: "Not at all", high_label: "Very",
                                        detractor_follow_up: "Why?", passive_follow_up: "What else?",
                                        promoter_follow_up: "What do you like?", thank_you_message: "Thanks!")
    end

    it "turns blank texts into nil", :aggregate_failures do
      survey.assign_attributes(name: " ", question: "", low_label: " ", high_label: "\n", detractor_follow_up: " ",
                               passive_follow_up: " ", promoter_follow_up: " ", thank_you_message: " ")
      expect(survey).to have_attributes(name: nil, question: nil, low_label: nil, high_label: nil, detractor_follow_up: nil,
                                        passive_follow_up: nil, promoter_follow_up: nil, thank_you_message: nil)
    end
  end

  describe "validations" do
    it { is_expected.to validate_presence_of(:name) }
    it { is_expected.to validate_length_of(:name).is_at_most(80) }
    it { is_expected.to validate_presence_of(:question) }
    it { is_expected.to validate_length_of(:question).is_at_most(160) }
    it { is_expected.to validate_length_of(:low_label).is_at_most(40) }
    it { is_expected.to validate_length_of(:high_label).is_at_most(40) }
    it { is_expected.to validate_length_of(:detractor_follow_up).is_at_most(160) }
    it { is_expected.to validate_length_of(:passive_follow_up).is_at_most(160) }
    it { is_expected.to validate_length_of(:promoter_follow_up).is_at_most(160) }
    it { is_expected.to validate_length_of(:thank_you_message).is_at_most(160) }

    it "needs no labels, follow-ups or thank-you message" do
      expect(build(:nps_survey, low_label: nil, high_label: nil, detractor_follow_up: nil, passive_follow_up: nil,
                                promoter_follow_up: nil, thank_you_message: nil)).to be_valid
    end
  end

  describe "database constraints" do
    let(:saved) { create(:nps_survey) }

    {
      "nps_surveys_name_length" => [ { name: "x" * 81 } ],
      "nps_surveys_question_length" => [ { question: "x" * 161 } ],
      "nps_surveys_label_length" => [ { low_label: "x" * 41 }, { high_label: "x" * 41 } ],
      "nps_surveys_text_length" => %i[detractor_follow_up passive_follow_up promoter_follow_up thank_you_message].map { |column| { column => "x" * 161 } },
      "nps_surveys_audience_check" => [ { audience: "staff" } ]
    }.each do |constraint, cases|
      cases.each do |columns|
        it "enforces #{constraint} for #{columns.keys.first} #{columns.values.first.first(3).inspect}" do
          expect { saved.update_columns(columns) }.to raise_error(ActiveRecord::StatementInvalid, /#{constraint}/)
        end
      end
    end

    # Raw SQL, as the model would turn an empty string into nil.
    %w[name question].each do |column|
      it "refuses an empty #{column}" do
        expect { described_class.where(id: saved.id).update_all("#{column} = ''") }
          .to raise_error(ActiveRecord::StatementInvalid, /nps_surveys_#{column}_length/)
      end
    end
  end

  describe ".unanswered_by" do
    it "leaves out the surveys this viewer has answered, whoever else has", :aggregate_failures do
      answered = create(:nps_survey)
      unanswered = create(:nps_survey)
      create(:nps_response, nps_survey: answered, viewer: "user:42")
      create(:nps_response, nps_survey: unanswered, viewer: "user:43")

      expect(described_class.unanswered_by("user:42")).to contain_exactly(unanswered)
      expect(described_class.unanswered_by("user:44")).to contain_exactly(answered, unanswered)
    end
  end

  describe ".group_for" do
    it "puts 0-6 in detractor, 7-8 in passive and 9-10 in promoter", :aggregate_failures do
      expect((0..10).map { |score| described_class.group_for(score) })
        .to eq(%w[detractor] * 7 + %w[passive] * 2 + %w[promoter] * 2)
    end

    it "is nil for a score outside 0-10", :aggregate_failures do
      expect(described_class.group_for(11)).to be_nil
      expect(described_class.group_for(-1)).to be_nil
      expect(described_class.group_for(nil)).to be_nil
    end
  end

  describe ".build_with_defaults" do
    it "builds an unsaved survey for the project with the default wording, naming the project", :aggregate_failures do
      project = create(:project, name: "OneView")
      built = described_class.build_with_defaults(project)

      expect(built).to be_new_record
      expect(built).to have_attributes(
        project: project, name: "OneView NPS", question: "How likely are you to recommend OneView to a friend or colleague?",
        low_label: "Not likely", high_label: "Very likely", detractor_follow_up: "We're sorry to hear that. What could we do better?",
        passive_follow_up: "Thanks! What would make it a 10?", promoter_follow_up: "Great to hear! What do you like most?",
        thank_you_message: "Thank you for your feedback!", active: false, frequency: "once", audience: "everyone"
      )
      expect(built).to be_valid
    end
  end

  describe "#follow_up_for" do
    let(:survey) { build(:nps_survey, detractor_follow_up: "Why?", passive_follow_up: "What else?", promoter_follow_up: "What do you like?") }

    it "asks the follow-up of the score's group", :aggregate_failures do
      expect(survey.follow_up_for(0)).to eq("Why?")
      expect(survey.follow_up_for(6)).to eq("Why?")
      expect(survey.follow_up_for(7)).to eq("What else?")
      expect(survey.follow_up_for(8)).to eq("What else?")
      expect(survey.follow_up_for(9)).to eq("What do you like?")
      expect(survey.follow_up_for(10)).to eq("What do you like?")
    end

    it "is nil when that group's follow-up was left blank" do
      survey.passive_follow_up = ""

      expect(survey.follow_up_for(8)).to be_nil
    end
  end

  describe "audit log" do
    it "is logged under its name" do
      project = create(:project)
      Current.set(actor: Actor.staff) { create(:nps_survey, project: project, name: "Q4 NPS") }

      expect(AuditEvent.sole).to have_attributes(auditable_type: "NpsSurvey", auditable_label: "Q4 NPS", action: "created")
    end
  end
end

require "rails_helper"

RSpec.describe NpsResponse do
  subject(:response) { build(:nps_response) }

  it { is_expected.to belong_to(:nps_survey) }

  describe "validations" do
    it { is_expected.to validate_presence_of(:viewer) }
    it { is_expected.to validate_uniqueness_of(:viewer).scoped_to(:nps_survey_id) }
    it { is_expected.to validate_length_of(:comment).is_at_most(2_000) }

    it "takes whole scores from 0 to 10", :aggregate_failures do
      { -1 => false, 0 => true, 10 => true, 11 => false, nil => false, "abc" => false, "7.5" => false, "7" => true }.each do |score, valid|
        response.score = score
        expect(response.valid?).to be(valid), "score #{score.inspect}"
      end
    end

    it "lets one viewer answer each survey once" do
      existing = create(:nps_response, viewer: "user:42")

      expect(build(:nps_response, viewer: "user:42")).to be_valid
      expect(build(:nps_response, nps_survey: existing.nps_survey, viewer: "user:42")).not_to be_valid
    end
  end

  describe "normalization" do
    it "strips the comment, keeping its inner lines" do
      response.comment = "  Great.\n\nMore maps, please.  \n"

      expect(response.comment).to eq("Great.\n\nMore maps, please.")
    end

    it "turns a blank comment into nil" do
      response.comment = " \n "

      expect(response.comment).to be_nil
    end
  end

  describe "database constraints" do
    let(:saved) { create(:nps_response) }

    [ -1, 11 ].each do |score|
      it "refuses a score of #{score}" do
        expect { saved.update_columns(score: score) }.to raise_error(ActiveRecord::StatementInvalid, /nps_responses_score_check/)
      end
    end

    it "enforces the comment length" do
      expect { saved.update_columns(comment: "x" * 2_001) }.to raise_error(ActiveRecord::StatementInvalid, /nps_responses_comment_length/)
    end

    it "keeps one answer per survey and viewer" do
      duplicate = build(:nps_response, nps_survey: saved.nps_survey, viewer: saved.viewer)

      expect { duplicate.save(validate: false) }.to raise_error(ActiveRecord::RecordNotUnique)
    end
  end

  describe "scopes" do
    let(:survey) { create(:nps_survey) }
    let(:now) { Time.zone.local(2026, 11, 12, 12, 0) }

    it ".newest_first orders by time, then by id" do
      older = create(:nps_response, nps_survey: survey, created_at: now - 1.day)
      tied_first = create(:nps_response, nps_survey: survey, created_at: now)
      tied_second = create(:nps_response, nps_survey: survey, created_at: now)

      expect(survey.responses.newest_first).to eq([ tied_second, tied_first, older ])
    end

    it ".in_group keeps the scores of one group", :aggregate_failures do
      by_score = (0..10).to_h { |score| [ score, create(:nps_response, nps_survey: survey, score: score) ] }

      expect(described_class.in_group("detractor")).to match_array(by_score.values_at(*0..6))
      expect(described_class.in_group("passive")).to match_array(by_score.values_at(7, 8))
      expect(described_class.in_group("promoter")).to match_array(by_score.values_at(9, 10))
    end

    it ".in_group refuses an unknown group" do
      expect { described_class.in_group("fan") }.to raise_error(KeyError)
    end

    it ".with_comment keeps the answers with a comment" do
      commented = create(:nps_response, :with_comment, nps_survey: survey)
      create(:nps_response, nps_survey: survey, comment: "  ")

      expect(described_class.with_comment).to eq([ commented ])
    end
  end

  describe "#group" do
    it "is the group of the score", :aggregate_failures do
      expect(build(:nps_response, :detractor).group).to eq("detractor")
      expect(build(:nps_response, :passive).group).to eq("passive")
      expect(build(:nps_response).group).to eq("promoter")
    end
  end

  describe "#respondent_name" do
    it "is the name, else the email, else an anonymous visitor", :aggregate_failures do
      expect(build(:nps_response, user_name: "Asha Rao", user_email: "asha@example.com").respondent_name).to eq("Asha Rao")
      expect(build(:nps_response, user_email: "asha@example.com").respondent_name).to eq("asha@example.com")
      expect(build(:nps_response).respondent_name).to eq("Anonymous visitor")
    end
  end
end

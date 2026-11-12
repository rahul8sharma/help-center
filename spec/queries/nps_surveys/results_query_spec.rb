require "rails_helper"

RSpec.describe NpsSurveys::ResultsQuery do
  let(:survey) { create(:nps_survey) }
  # A Thursday: this week began on Monday 9 November, and the last 12 weeks on Monday 24 August.
  let(:now) { Time.zone.local(2026, 11, 12, 12, 0) }
  let(:clock) { class_double(Time, current: now) }

  def answer(score, at: now - 1.hour, to: survey) = create(:nps_response, nps_survey: to, score: score, created_at: at)

  def shown(count, to: survey) = create_list(:nps_survey_view, count, nps_survey: to)

  def result(**attributes)
    NpsSurveys::ResultsQuery::Result.new(responses: 0, detractors: 0, passives: 0, promoters: 0, people_shown: 0, by_score: {}, weekly: [],
                                         **attributes)
  end

  describe "Result" do
    it "has no score, shares of 0 and no response rate before anyone answered or saw it", :aggregate_failures do
      empty = result

      expect(empty.nps).to be_nil
      expect(%w[detractor passive promoter].map { |group| empty.share(group) }).to eq([ 0, 0, 0 ])
      expect(empty.response_rate).to be_nil
    end

    it "scores % promoters minus % detractors, rounded", :aggregate_failures do
      expect(result(responses: 3, detractors: 0, passives: 2, promoters: 1).nps).to eq(33)
      expect(result(responses: 3, detractors: 2, passives: 0, promoters: 1).nps).to eq(-33)
      expect(result(responses: 4, detractors: 2, passives: 0, promoters: 2).nps).to eq(0)
      expect(result(responses: 2, promoters: 2).nps).to eq(100)
      expect(result(responses: 2, detractors: 2).nps).to eq(-100)
    end

    it "gives each group's share in whole percent, by name or symbol", :aggregate_failures do
      split = result(responses: 3, detractors: 1, passives: 1, promoters: 1)

      expect(split.share("detractor")).to eq(33)
      expect(split.share(:passive)).to eq(33)
      expect(split.share(:promoter)).to eq(33)
    end

    it "gives the answers as a share of the people shown, rounded", :aggregate_failures do
      expect(result(responses: 3, people_shown: 4).response_rate).to eq(75)
      expect(result(responses: 1, people_shown: 3).response_rate).to eq(33)
      expect(result(responses: 0, people_shown: 5).response_rate).to eq(0)
    end

    it "caps the response rate at 100, as answers can outnumber the views still counted" do
      expect(result(responses: 5, people_shown: 2).response_rate).to eq(100)
    end
  end

  describe "#call" do
    subject(:results) { described_class.new(survey, clock: clock).call }

    it "is all zeros and empty weeks for a survey nobody answered or saw", :aggregate_failures do
      expect(results).to have_attributes(responses: 0, detractors: 0, passives: 0, promoters: 0, people_shown: 0, nps: nil,
                                         response_rate: nil)
      expect(results.by_score).to eq((0..10).index_with(0))
      expect(results.weekly.size).to eq(12)
      expect(results.weekly).to all(include(responses: 0, nps: nil))
    end

    it "counts the answers by group and by score, and the people shown, of this survey only", :aggregate_failures do
      [ 0, 6, 6, 7, 9, 10, 10 ].each { |score| answer(score) }
      shown(10)
      other = create(:nps_survey, project: survey.project)
      answer(0, to: other)
      shown(3, to: other)

      expect(results).to have_attributes(responses: 7, detractors: 3, passives: 1, promoters: 3, people_shown: 10, nps: 0,
                                         response_rate: 70)
      expect(results.by_score).to eq(0 => 1, 1 => 0, 2 => 0, 3 => 0, 4 => 0, 5 => 0, 6 => 2, 7 => 1, 8 => 0, 9 => 1, 10 => 2)
    end

    describe "weekly" do
      it "lists the last 12 weeks by their Monday, oldest first", :aggregate_failures do
        expect(results.weekly.pluck(:week)).to eq((0..11).map { |index| Date.new(2026, 8, 24) + index.weeks })
        expect(results.weekly.pluck(:week)).to all(satisfy(&:monday?))
      end

      it "scores each week from its own answers, leaving weeks without answers empty", :aggregate_failures do
        answer(10, at: Time.zone.local(2026, 11, 9, 0, 0))          # this week's first moment
        answer(0, at: Time.zone.local(2026, 11, 12, 11, 0))
        answer(9, at: Time.zone.local(2026, 11, 12, 11, 30))
        answer(3, at: Time.zone.local(2026, 11, 8, 23, 59, 59))     # last week's last moment
        answer(8, at: Time.zone.local(2026, 8, 24, 0, 0))           # the first week shown
        answer(10, at: Time.zone.local(2026, 8, 23, 23, 59, 59))    # before the first week: not shown

        weeks = results.weekly.index_by { |week| week[:week] }
        expect(weeks[Date.new(2026, 11, 9)]).to eq(week: Date.new(2026, 11, 9), responses: 3, nps: 33)
        expect(weeks[Date.new(2026, 11, 2)]).to eq(week: Date.new(2026, 11, 2), responses: 1, nps: -100)
        expect(weeks[Date.new(2026, 8, 24)]).to eq(week: Date.new(2026, 8, 24), responses: 1, nps: 0)
        expect(weeks[Date.new(2026, 10, 26)]).to eq(week: Date.new(2026, 10, 26), responses: 0, nps: nil)
        expect(results.weekly.sum { |week| week[:responses] }).to eq(5)
        expect(results.responses).to eq(6)
      end
    end

    it "uses the real clock by default", :aggregate_failures do
      travel_to(now) do
        answer(9)

        weekly = described_class.new(survey).call.weekly
        expect(weekly.last).to eq(week: Date.new(2026, 11, 9), responses: 1, nps: 100)
        expect(weekly.first[:week]).to eq(Date.new(2026, 8, 24))
      end
    end
  end

  describe ".summaries" do
    it "is empty for no surveys" do
      expect(described_class.summaries([])).to eq({})
    end

    it "gives each survey's headline numbers, without scores or weeks", :aggregate_failures do
      answered = survey
      [ 2, 8, 9, 10 ].each { |score| answer(score, to: answered) }
      shown(5, to: answered)
      unseen = create(:nps_survey, project: survey.project)
      shown_only = create(:nps_survey, project: survey.project).tap { |seen| shown(2, to: seen) }
      create(:nps_survey).tap { |elsewhere| answer(0, to: elsewhere) }

      summaries = described_class.summaries([ answered, unseen, shown_only ])

      expect(summaries.keys).to eq([ answered.id, unseen.id, shown_only.id ])
      expect(summaries[answered.id]).to eq(result(responses: 4, detractors: 1, passives: 1, promoters: 2, people_shown: 5))
      expect(summaries[answered.id]).to have_attributes(nps: 25, response_rate: 80)
      expect(summaries[unseen.id]).to eq(result)
      expect(summaries[shown_only.id]).to have_attributes(responses: 0, people_shown: 2, nps: nil, response_rate: 0)
    end

    it "takes a relation as well as an array" do
      answer(9)

      expect(described_class.summaries(NpsSurvey.where(id: survey.id)).fetch(survey.id).promoters).to eq(1)
    end
  end
end

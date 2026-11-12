module NpsSurveys
  # An NPS survey's results: how many answered, the split into detractors (0-6),
  # passives (7-8) and promoters (9-10), the score (% promoters - % detractors, -100
  # to 100), how many people were shown it, every score's count, and the score week
  # by week. Pass `surveys` to get the headline numbers of many surveys in two queries.
  class ResultsQuery
    Result = Data.define(:responses, :detractors, :passives, :promoters, :people_shown, :by_score, :weekly) do
      def nps = responses.zero? ? nil : ((promoters - detractors) * 100.0 / responses).round

      def share(group) = responses.zero? ? 0 : (public_send(:"#{group}s") * 100.0 / responses).round

      # Answers as a share of the people shown the survey, or nil before anyone saw it.
      def response_rate = people_shown.zero? ? nil : [ (responses * 100.0 / people_shown).round, 100 ].min
    end

    WEEKS = 12

    def initialize(survey, clock: Time)
      @survey = survey
      @clock = clock
    end

    def call
      by_score = @survey.responses.group(:score).count
      counts = NpsSurvey::GROUPS.transform_values { |scores| scores.sum { |score| by_score.fetch(score, 0) } }
      Result.new(
        responses: by_score.values.sum, detractors: counts["detractor"], passives: counts["passive"], promoters: counts["promoter"],
        people_shown: @survey.views.count, by_score: (0..10).index_with { |score| by_score.fetch(score, 0) }, weekly: weekly
      )
    end

    # survey id => Result without by_score and weekly, for lists.
    def self.summaries(surveys)
      ids = surveys.map(&:id)
      shown = NpsSurveyView.where(nps_survey_id: ids).group(:nps_survey_id).count
      groups = NpsResponse.where(nps_survey_id: ids).group(:nps_survey_id).pluck(
        :nps_survey_id, Arel.sql("COUNT(*)"), Arel.sql("COUNT(*) FILTER (WHERE score <= 6)"),
        Arel.sql("COUNT(*) FILTER (WHERE score BETWEEN 7 AND 8)"), Arel.sql("COUNT(*) FILTER (WHERE score >= 9)")
      ).to_h { |id, *counts| [ id, counts ] }
      ids.index_with do |id|
        responses, detractors, passives, promoters = groups.fetch(id, [ 0, 0, 0, 0 ])
        Result.new(responses:, detractors:, passives:, promoters:, people_shown: shown.fetch(id, 0), by_score: {}, weekly: [])
      end
    end

    private

    # [ { week: Date (Monday), responses:, nps: } ] for the last WEEKS weeks, oldest first; nps nil for an empty week.
    def weekly
      start = (@clock.current.to_date.beginning_of_week - (WEEKS - 1).weeks)
      rows = @survey.responses.where(created_at: start.beginning_of_day..).group(Arel.sql("date_trunc('week', created_at)::date"))
                    .pluck(Arel.sql("date_trunc('week', created_at)::date"), Arel.sql("COUNT(*)"),
                           Arel.sql("COUNT(*) FILTER (WHERE score >= 9)"), Arel.sql("COUNT(*) FILTER (WHERE score <= 6)"))
                    .to_h { |week, total, promoters, detractors| [ week, [ total, promoters, detractors ] ] }
      Array.new(WEEKS) do |index|
        week = start + index.weeks
        total, promoters, detractors = rows.fetch(week, [ 0, 0, 0 ])
        { week: week, responses: total, nps: total.zero? ? nil : ((promoters - detractors) * 100.0 / total).round }
      end
    end
  end
end

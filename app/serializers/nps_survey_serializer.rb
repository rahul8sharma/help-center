# An NPS survey as the REST API shows it, with its results (NpsSurveys::ResultsQuery::Result).
class NpsSurveySerializer
  def self.call(survey, results:)
    {
      id: survey.id, name: survey.name, question: survey.question, low_label: survey.low_label, high_label: survey.high_label,
      follow_ups: NpsSurvey::GROUPS.keys.to_h { |group| [ group, survey.public_send(:"#{group}_follow_up") ] },
      thank_you_message: survey.thank_you_message, audience: survey.audience, roles: survey.roles.map(&:key).sort,
      frequency: survey.frequency, max_views: survey.max_views, starts_at: survey.starts_at, ends_at: survey.ends_at,
      active: survey.active?, state: survey.state,
      results: {
        nps: results.nps, responses: results.responses, people_shown: results.people_shown, response_rate: results.response_rate,
        detractors: results.detractors, passives: results.passives, promoters: results.promoters
      },
      created_at: survey.created_at, updated_at: survey.updated_at
    }
  end
end

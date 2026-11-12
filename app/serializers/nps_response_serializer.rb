# One answer to an NPS survey as the REST API shows it.
class NpsResponseSerializer
  def self.call(response)
    {
      id: response.id, score: response.score, group: response.group, comment: response.comment,
      user_id: response.external_user_id, name: response.user_name, email: response.user_email,
      page_url: response.page_url, created_at: response.created_at
    }
  end
end

# An article as the REST API shows it: a summary in lists, plus the body with `full: true`.
class ArticleSerializer
  def self.call(article, full: false)
    summary = {
      id: article.slug, title: article.title, summary: article.summary, status: article.status,
      collection: article.collection&.slug, audience: article.audience, roles: article.roles.map(&:key).sort,
      published_at: article.published_at, updated_at: article.updated_at
    }
    full ? summary.merge(body_html: RichTextHtml.call(article.body), body_text: article.body_plain) : summary
  end
end

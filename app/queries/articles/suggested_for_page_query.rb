module Articles
  # Published articles whose page rules match the page the visitor is on.
  class SuggestedForPageQuery
    def initialize(project:, path:, limit: 5)
      @project = project
      @path = path.to_s.split(/[?#]/).first.to_s
      @limit = limit
    end

    def call
      return Article.none if @path.empty?

      Article.published
        .where(project_id: @project.id)
        .where(id: ArticlePageRule.where("? LIKE article_page_rules.like_pattern", @path).select(:article_id))
        .ordered
        .limit(@limit)
    end
  end
end

module Articles
  class Unpublish < ApplicationService
    def initialize(article:)
      @article = article
    end

    def call
      @article.update!(status: :draft)
      @article
    end
  end
end

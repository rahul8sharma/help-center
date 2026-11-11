module Articles
  class Publish < ApplicationService
    def initialize(article:, clock: Time)
      @article = article
      @clock = clock
    end

    def call
      @article.update!(status: :published, published_at: @article.published_at || @clock.current)
      @article
    end
  end
end

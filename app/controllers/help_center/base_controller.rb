module HelpCenter
  class BaseController < ApplicationController
    include VisitorIdentification

    allow_unauthenticated_access
    layout "help_center"

    before_action :set_project

    private

    def set_project
      @project = Project.published.find_by!(slug: params[:project_slug])
    end

    def published_articles = @project.articles.published
  end
end

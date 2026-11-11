module Projects
  # Issues a new widget key and identity secret. Every host page embedding the
  # old key, and every server signing user hashes, must be updated afterwards.
  class RotateWidgetCredentials < ApplicationService
    def initialize(project:)
      @project = project
    end

    def call
      @project.identity_secret = Project.generate_identity_secret
      @project.regenerate_widget_key
      @project
    end
  end
end

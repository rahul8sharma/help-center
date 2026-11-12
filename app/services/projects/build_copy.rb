module Projects
  # An unsaved copy of a project's settings for the Copy form: named "<name> (copy)",
  # or "(copy 2)" and so on once that slug is taken, sharing the original's logo.
  # Attributes from the form override any of them.
  class BuildCopy < ApplicationService
    ATTRIBUTES = %w[description brand_color support_email allowed_origins widget_tabs].freeze

    def initialize(project:, attributes: {})
      @project = project
      @attributes = attributes
    end

    def call
      copy = Project.new(@project.attributes.slice(*ATTRIBUTES).merge(name: copy_name))
      copy.assign_attributes(@attributes)
      copy.logo.attach(@project.logo.blob) if @project.logo.attached? && !copy.logo.attached?
      copy
    end

    private

    def copy_name
      (1..).lazy
        .map { |n| n == 1 ? "#{@project.name} (copy)" : "#{@project.name} (copy #{n})" }
        .find { |name| !Project.exists?(slug: name.parameterize) }
    end
  end
end

# A project as the REST API shows it.
class ProjectSerializer
  def self.call(project)
    {
      id: project.public_id, name: project.name, description: project.description, enabled: project.enabled?,
      brand_color: project.brand_color, support_email: project.support_email, widget_key: project.widget_key,
      widget_tabs: project.widget_tabs, allowed_origins: project.allowed_origins,
      require_verified_identity: project.require_verified_identity?, created_at: project.created_at
    }
  end
end

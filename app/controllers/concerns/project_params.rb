# The project form's fields, shared by the create/edit and copy forms.
module ProjectParams
  private

  def project_params
    params.expect(project: [ :name, :description, :brand_color, :support_email, :allowed_origins_text, :logo, :remove_logo, widget_tabs: [] ])
  end
end

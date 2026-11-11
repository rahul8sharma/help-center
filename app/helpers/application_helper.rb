module ApplicationHelper
  # The project's brand colour as a CSS custom property; the stylesheets derive
  # every tint from it with color-mix().
  def brand_style(project) = "--brand: #{project.brand_color}"
end

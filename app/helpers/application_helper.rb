module ApplicationHelper
  # The project's brand colour as a CSS custom property; Tailwind's `brand`
  # colour reads it (see app/assets/tailwind/application.css).
  def brand_style(project) = "--brand: #{project.brand_color}"
end

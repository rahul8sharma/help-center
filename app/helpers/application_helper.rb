module ApplicationHelper
  # The project's brand colour as a CSS custom property; the stylesheets derive
  # every tint from it with color-mix().
  def brand_style(project) = "--brand: #{project.brand_color}"

  # [label, path, current?] for the development top bar (shared/_dev_nav).
  def dev_nav_links
    path = request.path
    [
      [ "Public site", root_path, !path.start_with?("/admin", "/demo", "/session", "/passwords") ],
      [ "Admin", admin_root_path, path.start_with?("/admin") ],
      [ "Widget demo", demo_path, path.start_with?("/demo") ]
    ]
  end
end

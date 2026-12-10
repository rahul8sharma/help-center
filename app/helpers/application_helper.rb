module ApplicationHelper
  # The project's logo, for an <img>. Built without the page's default URL options: in the widget those
  # carry the visitor's signed token, which mustn't travel in image URLs.
  def project_logo_path(project) = Rails.application.routes.url_helpers.rails_blob_path(project.logo, only_path: true)

  # The project's brand colour as a CSS custom property; Tailwind's `brand`
  # colour reads it (see app/assets/tailwind/application.css).
  def brand_style(project) = "--brand: #{project.brand_color}"

  # Dark or white text, whichever reads better on a "#rrggbb" background
  # (relative luminance, as in WCAG). CSS contrast-color() isn't in every browser yet.
  def text_color_on(hex)
    red, green, blue = hex.delete("#").scan(/../).map { |pair| linear_channel(pair.to_i(16) / 255.0) }
    luminance = (0.2126 * red) + (0.7152 * green) + (0.0722 * blue)
    luminance > 0.179 ? "#111827" : "#ffffff"
  end

  private

  def linear_channel(value) = value <= 0.03928 ? value / 12.92 : ((value + 0.055) / 1.055)**2.4
end

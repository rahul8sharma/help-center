# A rich-text field's HTML for the REST API: the content alone (no Action Text layout), sanitized.
module RichTextHtml
  SANITIZER = Rails::HTML5::SafeListSanitizer.new

  def self.call(rich_text) = SANITIZER.sanitize(rich_text.body&.to_html.to_s).strip
end

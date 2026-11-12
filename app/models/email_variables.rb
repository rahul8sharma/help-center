# Intercom-style personalisation: {{first_name}}, or {{first_name | fallback: "there"}} for
# when the contact has no first name, in an email's subject, preheader and body.
class EmailVariables
  # The variables staff can insert, with their labels.
  VARIABLES = { "first_name" => "First name", "last_name" => "Last name", "name" => "Full name", "email" => "Email",
                "user_id" => "User ID", "project_name" => "Project name" }.freeze
  # The fallback the insert buttons suggest.
  FALLBACKS = { "first_name" => "there" }.freeze
  # Trix stores quotes as typed; curly quotes come from pasting and some keyboards.
  QUOTE = /"|&quot;|“|”/
  PATTERN = /\{\{\s*(\w+)\s*(?:\|\s*fallback:\s*(?:#{QUOTE})(.*?)(?:#{QUOTE})\s*)?\}\}/

  def self.tag(name)
    fallback = FALLBACKS[name]
    fallback ? %({{#{name} | fallback: "#{fallback}"}}) : "{{#{name}}}"
  end

  # Names used in `text` that aren't variables, such as a typo like {{frist_name}}. `known` lets
  # another use add its own (SavedReply adds teammate_name).
  def self.unknown_in(text, known: VARIABLES.keys) = text.to_s.scan(PATTERN).map(&:first).uniq - known

  # `extra` adds values for variables of another use's own, by name.
  def initialize(contact:, project:, extra: {})
    @values = {
      "first_name" => contact.first_name, "last_name" => contact.last_name, "name" => contact.name, "email" => contact.email,
      "user_id" => contact.external_id, "project_name" => project.name
    }.merge(extra)
  end

  # For a subject or a plain-text body.
  def text(string) = fill(string) { |value| value }

  # For HTML from Action Text: the contact's values are escaped, as the site sent them. A
  # fallback is already HTML, as Trix wrote it.
  def html(string) = fill(string) { |value| ERB::Util.html_escape(value) }

  private

  def fill(string)
    string.to_s.gsub(PATTERN) do
      value = @values[Regexp.last_match(1)].presence
      value ? yield(value) : Regexp.last_match(2).to_s
    end
  end
end

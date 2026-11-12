# Shows an AI answer's light Markdown safely: paragraphs, bulleted and numbered lists, headings
# (as bold lines), **bold**, `code` and [links](https://…). Everything is escaped first. Only links
# to `link_hosts` (the project's own sites, GitHub) become links: a model can be steered by what it
# reads, so any other address stays plain text, never a one-click phishing link.
module AiTextHelper
  LIST_ITEM = /\A(?:[-*•]|\d+[.)])\s+/
  HEADING = /\A\#{1,6}\s+/
  LINK = %r{\[([^\]]+)\]\((https?://[^\s)]+)\)}

  def ai_text(text, link_hosts: [])
    @ai_link_hosts = link_hosts
    blocks = text.to_s.strip.split(/\n\s*\n/).map { |block| block.lines.map(&:strip).compact_blank }
    safe_join(blocks.flat_map { |lines| lines.chunk_while { |a, b| ai_list_item?(a) == ai_list_item?(b) }.map { |group| ai_group(group) } })
  end

  # The hosts an answer for this project may link to: its allowed websites, and GitHub for synced docs.
  def ai_link_hosts(project) = project.allowed_origins.filter_map { |origin| URI.parse(origin).host } + [ "github.com" ]

  private

  def ai_list_item?(line) = line.match?(LIST_ITEM)

  def ai_group(lines)
    return tag.p(safe_join(lines.map { |line| ai_inline(line) }, tag.br)) unless ai_list_item?(lines.first)

    numbered = lines.first.match?(/\A\d/)
    items = safe_join(lines.map { |line| tag.li(ai_inline(line.sub(LIST_ITEM, ""))) })
    content_tag(numbered ? :ol : :ul, items, class: numbered ? "list-decimal space-y-1 pl-5" : "list-disc space-y-1 pl-5")
  end

  def ai_inline(line)
    heading = line.match?(HEADING)
    html = ERB::Util.html_escape(line.sub(HEADING, "")).to_str
      .gsub(/\*\*(.+?)\*\*/, '<strong>\1</strong>')
      .gsub(/`([^`]+)`/, '<code class="rounded bg-gray-100 px-1 text-[0.9em] dark:bg-gray-800">\1</code>')
      .gsub(LINK) { ai_link($1, $2) }
      .html_safe # rubocop:disable Rails/OutputSafety -- escaped above; only fixed tags are added
    heading ? tag.strong(html) : html
  end

  # Both parts are already escaped.
  def ai_link(label, url)
    host = URI.parse(CGI.unescapeHTML(url)).host
    return "#{label} (#{url})" unless @ai_link_hosts.include?(host)

    %(<a href="#{url}" target="_blank" rel="noopener noreferrer" class="font-medium text-brand-ink underline underline-offset-2">#{label}</a>)
  rescue URI::InvalidURIError
    "#{label} (#{url})"
  end
end

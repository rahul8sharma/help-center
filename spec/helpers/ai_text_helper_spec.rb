require "rails_helper"

RSpec.describe AiTextHelper do
  def html(text, link_hosts: [ "example.com" ]) = Nokogiri::HTML5.fragment(helper.ai_text(text, link_hosts:))

  it "makes paragraphs, keeping single line breaks", :aggregate_failures do
    fragment = html("First line\nsecond line\n\nNext paragraph")

    expect(fragment.css("p").map(&:inner_html)).to eq([ "First line<br>second line", "Next paragraph" ])
  end

  it "makes bulleted and numbered lists, alongside text in the same block", :aggregate_failures do
    fragment = html("Here's how:\n1. Open Booth\n2) Press Edit\n\n- one\n* two\n• three")

    expect(fragment.at_css("p").text).to eq("Here's how:")
    expect(fragment.css("ol li").map(&:text)).to eq([ "Open Booth", "Press Edit" ])
    expect(fragment.css("ul li").map(&:text)).to eq(%w[one two three])
  end

  it "shows headings as bold lines and formats bold, code and web links", :aggregate_failures do
    fragment = html("## Your booth\n**B12** in `Hall 3`, see [the map](https://example.com/map?a=1&b=2)")

    expect(fragment.css("strong").map(&:text)).to eq([ "Your booth", "B12" ])
    expect(fragment.at_css("code").text).to eq("Hall 3")
    expect(fragment.at_css("a")).to have_attributes(text: "the map")
    expect(fragment.at_css("a")["href"]).to eq("https://example.com/map?a=1&b=2")
    expect(fragment.at_css("a")["rel"]).to eq("noopener noreferrer")
  end

  it "escapes everything else, and links only web addresses", :aggregate_failures do
    fragment = html(%(<script>alert(1)</script> [x](javascript:alert(1)) [y](https://e.com/"onmouseover="alert(1)) **<b>**))

    expect(fragment.css("script, b")).to be_empty
    expect(fragment.text).to include("<script>alert(1)</script>", "[x](javascript:alert(1))")
    expect(fragment.css("a").map { |a| a.attributes.keys }).to all(contain_exactly("href", "target", "rel", "class"))
  end

  it "links only to the given hosts, showing any other address as text", :aggregate_failures do
    fragment = html("[Help](https://example.com/help) [Prize](https://evil.example.net/claim) [Bad](https://exa%mple.com)")

    expect(fragment.css("a").map { |a| a["href"] }).to eq([ "https://example.com/help" ])
    expect(fragment.text).to include("Prize (https://evil.example.net/claim)", "Bad (https://exa%mple.com)")
  end

  it "links nowhere by default" do
    expect(Nokogiri::HTML5.fragment(helper.ai_text("[Help](https://example.com/help)")).css("a")).to be_empty
  end

  it "lets a project's answers link to its websites and GitHub" do
    project = build(:project, allowed_origins: [ "https://portal.example.com", "http://localhost:5000" ])

    expect(helper.ai_link_hosts(project)).to eq([ "portal.example.com", "localhost", "github.com" ])
  end

  it "is empty for a blank answer" do
    expect(helper.ai_text(nil)).to eq("")
  end
end

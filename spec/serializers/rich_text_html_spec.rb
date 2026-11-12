require "rails_helper"

RSpec.describe RichTextHtml do
  it "returns the content's HTML without the Action Text layout" do
    article = create(:article, body: "<p>Some <strong>helpful</strong> words.</p>")

    expect(described_class.call(article.body)).to eq("<p>Some <strong>helpful</strong> words.</p>")
  end

  it "strips scripts, event handlers and javascript: links" do
    article = create(:article, body: %(<p>Hi <script>alert(1)</script><a href="javascript:steal()" onclick="steal()">there</a></p>  ))

    expect(described_class.call(article.body)).to eq("<p>Hi alert(1)<a>there</a></p>")
  end

  it "is empty for an empty body" do
    expect(described_class.call(create(:article, body: "").body)).to eq("")
  end

  it "is empty when there is no body at all" do
    expect(described_class.call(create(:article, body: nil).body)).to eq("")
  end
end

require "rails_helper"

RSpec.describe ArticlesHelper do
  describe "#search_snippet" do
    def with_snippet(snippet)
      Article.instantiate(build(:article, summary: "The summary.").attributes.merge("snippet" => snippet))
    end

    it "highlights the matches of a real search result" do
      article = create(:article, :published, body: "<p>Download an invoice from the orders page.</p>")
      result = Articles::SearchQuery.new(project: article.project, query: "invoice").call.sole

      snippet = helper.search_snippet(result)

      aggregate_failures do
        expect(snippet).to be_html_safe
        expect(snippet).to include("<mark>invoice</mark>")
        expect(snippet).not_to include("⟦", "⟧")
      end
    end

    it "escapes the article text while marking the matches" do
      snippet = helper.search_snippet(with_snippet("<script>alert(1)</script> pay the ⟦bill⟧ & the ⟦fee⟧ now"))

      expect(snippet).to eq("&lt;script&gt;alert(1)&lt;/script&gt; pay the <mark>bill</mark> &amp; the <mark>fee</mark> now")
    end

    it "handles a snippet that starts with a match" do
      expect(helper.search_snippet(with_snippet("⟦bill⟧ of lading"))).to eq("<mark>bill</mark> of lading")
    end

    [ nil, "", "  " ].each do |blank|
      it "falls back to the summary when the snippet is #{blank.inspect}" do
        expect(helper.search_snippet(with_snippet(blank))).to eq("The summary.")
      end
    end

    it "falls back to the summary for an article that was not searched" do
      expect(helper.search_snippet(build(:article, summary: "Plain summary."))).to eq("Plain summary.")
    end

    it "returns nil when there is neither snippet nor summary" do
      expect(helper.search_snippet(build(:article, summary: nil))).to be_nil
    end
  end

  describe "#reaction_emoji and #reaction_label" do
    {
      "sad" => [ "😞", "No" ],
      "neutral" => [ "😐", "Somewhat" ],
      "happy" => [ "😃", "Yes" ]
    }.each do |reaction, (emoji, label)|
      it "maps #{reaction}" do
        aggregate_failures do
          expect(helper.reaction_emoji(reaction)).to eq(emoji)
          expect(helper.reaction_emoji(reaction.to_sym)).to eq(emoji)
          expect(helper.reaction_label(reaction)).to eq(label)
          expect(helper.reaction_label(reaction.to_sym)).to eq(label)
        end
      end
    end

    it "covers every feedback reaction" do
      aggregate_failures do
        expect(described_class::REACTION_EMOJI.keys).to match_array(ArticleFeedback.reactions.keys)
        expect(described_class::REACTION_LABELS.keys).to match_array(ArticleFeedback.reactions.keys)
      end
    end

    it "raises for an unknown reaction" do
      aggregate_failures do
        expect { helper.reaction_emoji("angry") }.to raise_error(KeyError)
        expect { helper.reaction_label(nil) }.to raise_error(KeyError)
      end
    end
  end
end

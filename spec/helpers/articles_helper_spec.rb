require "rails_helper"

RSpec.describe ArticlesHelper do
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

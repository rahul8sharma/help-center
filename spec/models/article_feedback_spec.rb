require "rails_helper"

RSpec.describe ArticleFeedback do
  subject(:feedback) { build(:article_feedback) }

  it { is_expected.to belong_to(:article) }
  it { is_expected.to validate_presence_of(:visitor_token) }
  it { is_expected.to validate_uniqueness_of(:visitor_token).scoped_to(:article_id) }

  it do
    expect(feedback).to define_enum_for(:reaction)
      .with_values(sad: "sad", neutral: "neutral", happy: "happy")
      .backed_by_column_of_type(:string)
      .validating
  end
end

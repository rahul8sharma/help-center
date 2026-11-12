require "rails_helper"

RSpec.describe ArticleRole do
  subject { create(:article_role) }

  it { is_expected.to belong_to(:article) }
  it { is_expected.to belong_to(:role) }
  it { is_expected.to validate_uniqueness_of(:role_id).scoped_to(:article_id) }
end

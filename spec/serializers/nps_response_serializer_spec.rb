require "rails_helper"

RSpec.describe NpsResponseSerializer do
  it "shows a verified user's answer with its group and comment" do
    response = create(:nps_response, :verified, :with_comment, score: 7, external_user_id: "42", page_url: "/exhibitors/dashboard")

    expect(described_class.call(response)).to eq(
      id: response.id, score: 7, group: "passive", comment: "The floor plan is easy to use.", user_id: "42", name: "Asha Rao",
      email: "asha@example.com", page_url: "/exhibitors/dashboard", created_at: response.created_at
    )
  end

  it "shows an anonymous answer without a comment" do
    response = create(:nps_response, :detractor)

    expect(described_class.call(response)).to include(score: 3, group: "detractor", comment: nil, user_id: nil, name: nil, email: nil,
                                                      page_url: nil)
  end
end

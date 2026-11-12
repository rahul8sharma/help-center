require "rails_helper"

RSpec.describe PopupSerializer do
  let(:project) { create(:project) }

  it "shows the popup, with its role keys sorted and the views it is given" do
    popup = create(:popup, :active, :limited, project: project, title: "Hall B is open", body: "<p>Come <em>early</em>.</p>",
                                              footer_text: "See you", link_url: "https://example.com/hall-b", link_label: "Map",
                                              audience: :restricted, starts_at: 1.day.ago, ends_at: 1.day.from_now,
                                              roles: [ create(:role, project: project, key: "sm"), create(:role, project: project, key: "buyer") ])

    expect(described_class.call(popup, views: { people: 2, views: 5 })).to eq(
      id: popup.id, title: "Hall B is open", body_html: "<p>Come <em>early</em>.</p>", footer_text: "See you",
      link_url: "https://example.com/hall-b", link_label: "Map", audience: "restricted", roles: %w[buyer sm],
      frequency: "limited", max_views: 3, starts_at: popup.starts_at, ends_at: popup.ends_at,
      active: true, state: "live", views: { people: 2, views: 5 }, created_at: popup.created_at, updated_at: popup.updated_at
    )
  end

  it "defaults to no views, and shows an inactive popup for everyone" do
    popup = create(:popup, project: project)

    expect(described_class.call(popup)).to include(views: { people: 0, views: 0 }, active: false, state: "inactive",
                                                   audience: "everyone", roles: [], link_url: nil, frequency: "once")
  end
end

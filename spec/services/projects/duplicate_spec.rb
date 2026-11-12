require "rails_helper"

RSpec.describe Projects::Duplicate do
  let(:project) do
    create(:project, name: "OneView", description: "Portal help", brand_color: "#112233",
                     support_email: "help@example.com", allowed_origins: [ "https://portal.example.com" ])
  end
  let!(:collection) { create(:collection, project: project, name: "Ordering", icon: "🛒", position: 2) }
  let!(:published) do
    create(:article, :published, project: project, collection: collection, title: "Paying", summary: "Card or invoice",
                                 body: "<p>Pay by <strong>card</strong>.</p>", position: 3)
  end
  let!(:draft) { create(:article, project: project, title: "Loose draft") }

  subject(:copy) { described_class.call(project: project) }

  it "copies the settings under a new name, with its own widget key and identity secret", :aggregate_failures do
    expect(copy).to be_persisted
    expect(copy).to have_attributes(name: "OneView (copy)", slug: "oneview-copy", description: "Portal help", brand_color: "#112233",
                                    support_email: "help@example.com", allowed_origins: [ "https://portal.example.com" ])
    expect(copy.widget_key).to be_present
    expect(copy.widget_key).not_to eq(project.widget_key)
    expect(copy.identity_secret).to match(/\A\h{64}\z/)
    expect(copy.identity_secret).not_to eq(project.identity_secret)
    expect(copy.logo).not_to be_attached
  end

  it "copies the collections and articles, keeping each article's collection, status and body", :aggregate_failures do
    copied_collection = copy.collections.sole
    expect(copied_collection).to have_attributes(name: "Ordering", slug: collection.slug, icon: "🛒", position: 2)
    expect(copied_collection.id).not_to eq(collection.id)

    paying = copy.articles.find_by!(slug: published.slug)
    expect(paying).to have_attributes(title: "Paying", summary: "Card or invoice", status: "published",
                                      published_at: published.published_at, position: 3, collection: copied_collection)
    expect(paying.body.to_s).to include("Pay by <strong>card</strong>.")
    expect(paying.body_plain).to eq("Pay by card.")
    expect(copy.articles.find_by!(slug: draft.slug)).to have_attributes(status: "draft", collection: nil)
  end

  it "copies the roles and keeps each limited article's roles", :aggregate_failures do
    role = create(:role, project: project, name: "Exhibitor", key: "exhibitor")
    create(:article, project: project, title: "Exhibitors only", audience: :restricted, roles: [ role ])

    copied_role = copy.roles.sole
    expect(copied_role).to have_attributes(name: "Exhibitor", key: "exhibitor")
    expect(copied_role.id).not_to eq(role.id)
    limited = copy.articles.find_by!(title: "Exhibitors only")
    expect(limited).to be_audience_restricted
    expect(limited.roles).to eq([ copied_role ])
    expect(copy.articles.find_by!(slug: draft.slug).roles).to be_empty
  end

  it "copies the popups with their settings, body and roles", :aggregate_failures do
    role = create(:role, project: project, name: "Exhibitor", key: "exhibitor")
    create(:role, project: project, name: "Buyer", key: "buyer")
    starts_at = Time.zone.local(2026, 12, 1, 9, 0)
    announcement = create(:popup, :active, :limited, project: project, title: "Badge pickup moved", max_views: 4,
                                                     body: "<p>Now in <strong>Hall B</strong>.</p>", footer_text: "Ask us.",
                                                     link_url: "https://example.com/badges", link_label: "See where",
                                                     audience: :restricted, roles: [ role ], starts_at: starts_at,
                                                     ends_at: starts_at + 1.day)
    create(:popup, project: project, title: "For everyone", frequency: :always)

    copied = copy.popups.find_by!(title: "Badge pickup moved")
    expect(copied.id).not_to eq(announcement.id)
    expect(copied).to have_attributes(footer_text: "Ask us.", link_url: "https://example.com/badges", link_label: "See where",
                                      audience: "restricted", frequency: "limited", max_views: 4, active: true,
                                      starts_at: starts_at, ends_at: starts_at + 1.day)
    expect(copied.body.to_s).to include("Now in <strong>Hall B</strong>.")
    expect(copied.roles).to eq([ copy.roles.find_by!(key: "exhibitor") ])
    expect(copy.popups.find_by!(title: "For everyone")).to have_attributes(audience: "everyone", frequency: "always", active: false, roles: [])
    expect(announcement.reload.roles).to eq([ role ])
  end

  it "copies a restricted popup whose roles have all been deleted" do
    popup = create(:popup, :restricted, project: project)
    popup.roles.sole.destroy!

    expect(copy.popups.sole).to be_audience_restricted
  end

  it "copies the NPS surveys with their wording, display rules and roles", :aggregate_failures do
    role = create(:role, project: project, name: "Exhibitor", key: "exhibitor")
    create(:role, project: project, name: "Buyer", key: "buyer")
    starts_at = Time.zone.local(2026, 12, 1, 9, 0)
    survey = create(:nps_survey, :active, :limited, :worded, project: project, name: "Exhibitor NPS", question: "Recommend us?",
                                                             max_views: 4, audience: :restricted, roles: [ role ],
                                                             starts_at: starts_at, ends_at: starts_at + 1.day)
    create(:nps_survey, project: project, name: "For everyone", frequency: :always)

    copied = copy.nps_surveys.find_by!(name: "Exhibitor NPS")
    expect(copied.id).not_to eq(survey.id)
    expect(copied).to have_attributes(
      question: "Recommend us?", low_label: "Not likely", high_label: "Very likely", detractor_follow_up: survey.detractor_follow_up,
      passive_follow_up: survey.passive_follow_up, promoter_follow_up: survey.promoter_follow_up,
      thank_you_message: "Thank you for your feedback!", audience: "restricted", frequency: "limited", max_views: 4, active: true,
      starts_at: starts_at, ends_at: starts_at + 1.day
    )
    expect(copied.roles).to eq([ copy.roles.find_by!(key: "exhibitor") ])
    expect(copy.nps_surveys.find_by!(name: "For everyone")).to have_attributes(audience: "everyone", frequency: "always", active: false,
                                                                               roles: [])
    expect(survey.reload.roles).to eq([ role ])
  end

  it "copies a restricted survey whose roles have all been deleted" do
    survey = create(:nps_survey, :restricted, project: project)
    survey.roles.sole.destroy!

    expect(copy.nps_surveys.sole).to have_attributes(audience: "restricted", roles: [])
  end

  it "copies a restricted article whose roles have all been deleted" do
    article = create(:article, :restricted, project: project, title: "Hidden now")
    article.roles.sole.destroy!

    expect(copy.articles.find_by!(title: "Hidden now")).to have_attributes(audience: "restricted", roles: [])
  end

  it "copies the AI agent's settings and repositories, without secrets, synced docs or data connectors", :aggregate_failures do
    create(:ai_agent, project:, name: "OneView AI", model: "qwen2.5:7b", tone: :professional, guidance: "Be brief.", api_key: "sk-secret")
    source = create(:knowledge_source, :ready, project:, repository: "acme/docs", branch: "next", paths: [ "docs/**" ], access_token: "ghp_x",
                                                chunks_count: 1)
    create(:knowledge_chunk, knowledge_source: source)
    create(:data_query, data_connector: create(:data_connector, project:))

    expect(copy.ai_agent).to have_attributes(name: "OneView AI", model: "qwen2.5:7b", tone: "professional", guidance: "Be brief.",
                                             enabled: true, api_key: nil)
    expect(copy.knowledge_sources.sole).to have_attributes(repository: "acme/docs", branch: "next", paths: [ "docs/**" ],
                                                           access_token: nil, status: "pending", chunks_count: 0)
    expect(copy.knowledge_chunks).to be_empty
    expect(copy.data_connectors).to be_empty
    expect(copy.data_queries).to be_empty
  end

  it "copies no AI agent when there is none" do
    expect(copy.ai_agent).to be_nil
  end

  it "leaves the original untouched and copies no visitor data", :aggregate_failures do
    create(:conversation, project: project)
    create(:popup_view, popup: create(:popup, project: project))
    survey = create(:nps_survey, project: project)
    create(:nps_survey_view, nps_survey: survey)
    create(:nps_response, nps_survey: survey)
    copy

    expect(project.reload.articles.count).to eq(2)
    expect(project.collections.count).to eq(1)
    expect(project.popups.count).to eq(1)
    expect(copy.conversations).to be_empty
    expect(PopupView.where(popup: copy.popups)).to be_empty
    expect(PopupView.count).to eq(1)
    expect(copy.nps_surveys.sole.views).to be_empty
    expect(copy.nps_surveys.sole.responses).to be_empty
    expect([ NpsSurveyView.count, NpsResponse.count ]).to eq([ 1, 1 ])
  end

  it "saves the form's changes" do
    copy = described_class.call(project: project, attributes: { name: "OneView EU", widget_tabs: %w[home ask] })

    expect(copy.reload).to have_attributes(name: "OneView EU", slug: "oneview-eu", widget_tabs: %w[home ask])
  end

  it "returns the unsaved copy with errors, copying nothing, when the attributes are invalid", :aggregate_failures do
    copy = nil
    expect { copy = described_class.call(project: project, attributes: { name: "" }) }
      .not_to change { [ Project.count, Collection.count, Article.count, Popup.count, NpsSurvey.count ] }

    expect(copy).to be_new_record
    expect(copy.errors[:name]).to include("can't be blank")
  end

  it "builds the copy with the injected builder" do
    builder = class_double(Projects::BuildCopy, call: Project.new(name: "Built"))
    copy = described_class.call(project: project, attributes: { name: "x" }, builder: builder)

    aggregate_failures do
      expect(builder).to have_received(:call).with(project: project, attributes: { name: "x" })
      expect(copy).to have_attributes(name: "Built", persisted?: true)
    end
  end
end

module WidgetHelpers
  VISITOR = "visitor-0123456789abcdef".freeze

  # A signed widget token, as the iframe carries between pages.
  def widget_token(project, visitor_token: VISITOR, **identity)
    WidgetSession.new(project_id: project.id, visitor_token: visitor_token, **identity).to_token
  end
end

RSpec.shared_context "a published widget project" do
  let(:project) { create(:project, name: "OneView") }
  let(:token) { widget_token(project) }
end

RSpec.configure do |config|
  config.include WidgetHelpers, type: :request
  config.include WidgetHelpers, type: :system
end

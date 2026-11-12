require "rails_helper"

# Articles shown only to visitors whose verified identity carries one of the
# article's role keys (Article.visible_to, WidgetSession#roles).
RSpec.describe "Widget restricted articles" do
  include_context "a widget project"

  let(:collection) { create(:collection, project: project, name: "Events") }
  let(:exhibitor) { create(:role, project: project, name: "Exhibitor") }
  let!(:public_article) { create(:article, :published, project: project, collection: collection, title: "Printing your badge") }
  let!(:restricted) do
    create(:article, :published, project: project, collection: collection, title: "Collecting exhibitor badges",
                                 audience: :restricted, roles: [ exhibitor ])
  end
  # How the visitor's requests carry who they are: a signed token, or the loader's parameters.
  let(:session_params) { { token: token } }

  def ask_about_badges
    post widget_conversation_messages_path(project.widget_key, **session_params), params: { message: { body: "badge" } }, as: :turbo_stream
    # The same session, so this shows the thread just asked (a verified user's thread is theirs alone).
    get widget_conversation_path(project.widget_key, **session_params)
  end

  shared_examples "hides the restricted article" do
    it "leaves it out of the Articles tab" do
      get widget_articles_path(project.widget_key, **session_params)

      aggregate_failures do
        expect(response.body).to include(public_article.title)
        expect(response.body).not_to include(restricted.title)
      end
    end

    it "is a 404 for its page" do
      get widget_article_path(project.widget_key, restricted, **session_params)

      expect(response).to have_http_status(:not_found)
    end

    it "takes no feedback on it", :aggregate_failures do
      expect { post widget_article_feedback_path(project.widget_key, restricted, reaction: "happy", **session_params), as: :turbo_stream }
        .not_to change(ArticleFeedback, :count)
      expect(response).to have_http_status(:not_found)
    end

    it "isn't suggested by the bot" do
      ask_about_badges

      aggregate_failures do
        assert_select "li[data-role=bot] a", text: /#{Regexp.escape(public_article.title)}/
        assert_select "li[data-role=bot] a", text: /#{Regexp.escape(restricted.title)}/, count: 0
      end
    end
  end

  shared_examples "shows the restricted article" do
    it "lists it in the Articles tab" do
      get widget_articles_path(project.widget_key, **session_params)

      expect(response.body).to include(public_article.title, restricted.title)
    end

    it "opens its page" do
      get widget_article_path(project.widget_key, restricted, **session_params)

      aggregate_failures do
        expect(response).to have_http_status(:ok)
        expect(response.body).to include(restricted.title)
      end
    end

    it "takes feedback on it" do
      expect { post widget_article_feedback_path(project.widget_key, restricted, reaction: "happy", **session_params), as: :turbo_stream }
        .to change(restricted.feedbacks, :count).by(1)
    end

    it "is suggested by the bot" do
      ask_about_badges

      aggregate_failures do
        assert_select "li[data-role=bot] a", text: /#{Regexp.escape(public_article.title)}/
        assert_select "li[data-role=bot] a", text: /#{Regexp.escape(restricted.title)}/
      end
    end
  end

  context "for an anonymous visitor" do
    it_behaves_like "hides the restricted article"
  end

  context "for an unverified visitor who claims the role" do
    let(:token) { widget_token(project, user_id: "42", roles: [ "exhibitor" ]) }

    it_behaves_like "hides the restricted article"
  end

  context "for a verified visitor with the role" do
    let(:token) { widget_token(project, user_id: "42", verified: true, roles: [ "exhibitor" ]) }

    it_behaves_like "shows the restricted article"
  end

  context "for a verified visitor with another role" do
    let(:token) { widget_token(project, user_id: "42", verified: true, roles: [ "buyer" ]) }

    it_behaves_like "hides the restricted article"
  end

  context "when the loader signs the role into the user hash" do
    let(:session_params) do
      { visitor: WidgetHelpers::VISITOR, user_id: "42", roles: "exhibitor",
        user_hash: Widget::VerifyIdentity.user_hash(project: project, user_id: "42", roles: [ "exhibitor" ]) }
    end

    it_behaves_like "shows the restricted article"
  end

  context "when the loader's user hash leaves the role out" do
    let(:session_params) do
      { visitor: WidgetHelpers::VISITOR, user_id: "42", roles: "exhibitor",
        user_hash: Widget::VerifyIdentity.user_hash(project: project, user_id: "42") }
    end

    it_behaves_like "hides the restricted article"
  end
end

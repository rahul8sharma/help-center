require "rails_helper"
require "cancan/matchers"

RSpec.describe Ability do
  subject(:ability) { described_class.new(user) }

  let(:staff_models) { [ Project, Collection, Article, SearchQuery, ArticleFeedback, ContactRequest, Conversation, User ] }

  context "without a user" do
    let(:user) { nil }

    it "can't do anything", :aggregate_failures do
      staff_models.each do |model|
        expect(ability).not_to be_able_to(:read, model)
        expect(ability).not_to be_able_to(:manage, model)
      end
    end
  end

  context "with an admin" do
    let(:user) { build_stubbed(:user, :admin) }

    it "can manage everything", :aggregate_failures do
      expect(ability).to be_able_to(:manage, :all)
      staff_models.each { |model| expect(ability).to be_able_to(:manage, model) }
      expect(ability).to be_able_to(:destroy, build_stubbed(:user))
    end
  end

  context "with an editor" do
    let(:user) { build_stubbed(:user) }

    it "can only read projects", :aggregate_failures do
      expect(ability).to be_able_to(:read, Project)
      %i[create update destroy].each { |action| expect(ability).not_to be_able_to(action, Project) }
    end

    it "can manage collections and articles", :aggregate_failures do
      expect(ability).to be_able_to(:manage, Collection)
      expect(ability).to be_able_to(:manage, Article)
    end

    it "can only read search queries, feedback, contact requests and conversations", :aggregate_failures do
      [ SearchQuery, ArticleFeedback, ContactRequest, Conversation ].each do |model|
        expect(ability).to be_able_to(:read, model)
        %i[create update destroy].each { |action| expect(ability).not_to be_able_to(action, model) }
      end
    end

    it "can read and update only their own user", :aggregate_failures do
      other = build_stubbed(:user)
      expect(ability).to be_able_to(:read, user)
      expect(ability).to be_able_to(:update, user)
      expect(ability).not_to be_able_to(:destroy, user)
      expect(ability).not_to be_able_to(:read, other)
      expect(ability).not_to be_able_to(:update, other)
      expect(ability).not_to be_able_to(:create, User)
    end

    it "can't manage everything" do
      expect(ability).not_to be_able_to(:manage, :all)
    end
  end
end

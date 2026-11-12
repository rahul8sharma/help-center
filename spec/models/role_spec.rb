require "rails_helper"

RSpec.describe Role do
  subject(:role) { build(:role, project: project, name: "Show manager") }

  let(:project) { create(:project) }

  describe "associations" do
    it { is_expected.to belong_to(:project) }
    it { is_expected.to have_many(:article_roles).dependent(:delete_all) }
    it { is_expected.to have_many(:articles).through(:article_roles) }
    it { is_expected.to have_many(:popup_roles).dependent(:delete_all) }
    it { is_expected.to have_many(:popups).through(:popup_roles) }
    it { is_expected.to have_many(:nps_survey_roles).dependent(:delete_all) }
    it { is_expected.to have_many(:nps_surveys).through(:nps_survey_roles) }
    it { is_expected.to have_many(:email_campaign_roles).dependent(:delete_all) }
    it { is_expected.to have_many(:email_campaigns).through(:email_campaign_roles) }

    it "unlinks its popups when deleted, keeping the popups", :aggregate_failures do
      popup = create(:popup, project: project, audience: :restricted, roles: [ role ])

      expect { role.destroy! }.to change(PopupRole, :count).by(-1)
      expect(popup.reload.roles).to be_empty
    end

    it "unlinks its NPS surveys when deleted, keeping the surveys", :aggregate_failures do
      survey = create(:nps_survey, project: project, audience: :restricted, roles: [ role ])

      expect { role.destroy! }.to change(NpsSurveyRole, :count).by(-1)
      expect(survey.reload.roles).to be_empty
    end
  end

  describe "key" do
    it "is made from the name when left blank", :aggregate_failures do
      role.validate
      expect(role.key).to eq("show_manager")
    end

    it "keeps a key that was given, trimmed and lowercased" do
      role.key = "  SM  "
      role.validate
      expect(role.key).to eq("sm")
    end

    it "accepts letters, numbers, dashes and underscores", :aggregate_failures do
      %w[csr csr_ro show-manager level2].each do |key|
        role.key = key
        expect(role).to be_valid, key
      end
    end

    it "rejects other characters", :aggregate_failures do
      role.key = "show manager!"
      expect(role).not_to be_valid
      expect(role.errors[:key]).to include("may only contain lowercase letters, numbers, dashes and underscores")
    end

    it "is unique within a project" do
      create(:role, project: project, name: "Other", key: "show_manager")
      expect(role).not_to be_valid
    end

    it "may repeat across projects" do
      create(:role, name: "Show manager")
      expect(role).to be_valid
    end
  end

  describe "name" do
    it "is required", :aggregate_failures do
      role.name = "  "
      expect(role).not_to be_valid
      expect(role.errors[:name]).to include("can't be blank")
    end

    it "is squished" do
      role.name = "  Show   manager "
      expect(role.name).to eq("Show manager")
    end

    it "is unique within a project, ignoring case", :aggregate_failures do
      create(:role, project: project, name: "SHOW MANAGER", key: "other")
      expect(role).not_to be_valid
      expect(role.errors[:name]).to include("has already been taken")
    end

    it "is unique in the database too" do
      create(:role, project: project, name: "show manager", key: "a")
      role.key = "b"
      expect { role.save(validate: false) }.to raise_error(ActiveRecord::RecordNotUnique)
    end
  end

  it ".ordered sorts by name" do
    project = create(:project)
    zulu = create(:role, project: project, name: "Zulu")
    alpha = create(:role, project: project, name: "Alpha")
    expect(project.roles.ordered).to eq([ alpha, zulu ])
  end
end

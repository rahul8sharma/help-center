# Behaviour of the RoleAudience concern (Article, Popup): a record is for everyone,
# or only for widget visitors with one of its roles.
RSpec.shared_examples "a role audience" do
  let(:factory) { described_class.model_name.singular.to_sym }
  let(:noun) { described_class.model_name.human.downcase }
  let(:audience_project) { create(:project) }
  let(:role) { create(:role, project: audience_project) }

  describe "audience" do
    it do
      expect(build(factory)).to define_enum_for(:audience)
        .with_values(everyone: "everyone", restricted: "restricted")
        .backed_by_column_of_type(:string)
        .with_prefix
        .validating
    end

    it "is everyone by default, with no roles", :aggregate_failures do
      record = build(factory, project: audience_project)
      expect(record).to be_audience_everyone
      expect(record.roles).to be_empty
      expect(record).to be_valid
    end

    it "keeps the chosen roles when restricted" do
      record = create(factory, project: audience_project, audience: :restricted, roles: [ role ])
      expect(record.reload.roles).to eq([ role ])
    end

    it "needs at least one role when restricted", :aggregate_failures do
      record = build(factory, project: audience_project, audience: :restricted)
      expect(record).not_to be_valid
      expect(record.errors[:roles]).to include("must include at least one role, or show the #{noun} to everyone")
    end

    it "refuses another project's roles", :aggregate_failures do
      record = build(factory, project: audience_project, audience: :restricted, roles: [ create(:role) ])
      expect(record).not_to be_valid
      expect(record.errors[:roles]).to include("must belong to the same project")
    end

    it "drops its roles when shown to everyone again" do
      record = create(factory, project: audience_project, audience: :restricted, roles: [ role ])
      record.update!(audience: :everyone)
      expect(record.reload.roles).to be_empty
    end

    it "keeps its roles when another change is invalid", :aggregate_failures do
      record = create(factory, project: audience_project, audience: :restricted, roles: [ role ])
      expect(record.update(title: "", role_ids: [])).to be(false)
      expect(record.reload.roles).to eq([ role ])
    end

    it "rejects unknown audiences" do
      record = build(factory, project: audience_project)
      record.audience = "staff"
      expect(record).not_to be_valid
    end
  end

  describe ".visible_to" do
    let(:exhibitor) { create(:role, project: audience_project, key: "exhibitor") }
    let(:manager) { create(:role, project: audience_project, key: "sm") }
    let!(:for_everyone) { create(factory, project: audience_project) }
    let!(:exhibitors_only) { create(factory, project: audience_project, audience: :restricted, roles: [ exhibitor ]) }
    let!(:managers_only) { create(factory, project: audience_project, audience: :restricted, roles: [ manager ]) }

    it "shows only everyone's records to a visitor without roles", :aggregate_failures do
      expect(described_class.visible_to([])).to contain_exactly(for_everyone)
      expect(described_class.visible_to(nil)).to contain_exactly(for_everyone)
    end

    it "adds the records shared with any of the visitor's roles", :aggregate_failures do
      expect(described_class.visible_to(%w[exhibitor])).to contain_exactly(for_everyone, exhibitors_only)
      expect(described_class.visible_to(%w[exhibitor sm])).to contain_exactly(for_everyone, exhibitors_only, managers_only)
      expect(audience_project.public_send(described_class.model_name.plural).visible_to("sm"))
        .to contain_exactly(for_everyone, managers_only)
    end

    it "ignores role keys the project doesn't have" do
      expect(described_class.visible_to(%w[buyer])).to contain_exactly(for_everyone)
    end
  end
end

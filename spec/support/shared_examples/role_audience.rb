# Behaviour of the RoleAudience concern (Article, Popup, NpsSurvey): a record is for everyone,
# or only for widget visitors with one of its roles. `label` is the required text attribute
# the log names the record by (title, or name).
RSpec.shared_examples "a role audience" do |label: :title|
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
      expect(record.update(label => "", role_ids: [])).to be(false)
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

  describe "role changes in the audit log" do
    let!(:exhibitor) { create(:role, project: audience_project, key: "exhibitor") }
    let!(:buyer) { create(:role, project: audience_project, key: "buyer") }
    let!(:manager) { create(:role, project: audience_project, key: "sm") }

    def as_staff(&) = Current.set(actor: Actor.staff, &)

    def logged_roles = AuditEvent.order(:id).last.changeset["roles"]

    # Loaded afresh, as a request would load it.
    def restricted_to(*roles) = described_class.find(create(factory, project: audience_project, audience: :restricted, roles: roles).id)

    it "logs the roles it was created with" do
      as_staff { create(factory, project: audience_project, audience: :restricted, roles: [ exhibitor, buyer ]) }

      expect(logged_roles).to eq([ [], %w[buyer exhibitor] ])
    end

    it "logs the roles before and after a change, sorted by key" do
      record = restricted_to(exhibitor)
      as_staff { record.update!(role_ids: [ manager.id, buyer.id ]) }

      expect(logged_roles).to eq([ %w[exhibitor], %w[buyer sm] ])
    end

    it "logs dropping every role when shown to everyone again", :aggregate_failures do
      record = restricted_to(exhibitor)
      as_staff { record.update!(audience: :everyone) }

      expect(AuditEvent.last.changeset).to eq("audience" => %w[restricted everyone], "roles" => [ %w[exhibitor], [] ])
      expect(AuditEvent.last.changes_list).to include([ "Roles", "exhibitor", "(empty)" ])
    end

    it "logs no roles when they weren't touched" do
      record = restricted_to(exhibitor)
      as_staff { record.update!(label => "Renamed") }

      expect(AuditEvent.last.changeset).to eq(label.to_s => [ record.attribute_previously_was(label), "Renamed" ])
    end

    it "logs nothing when the roles end up as they started" do
      record = restricted_to(exhibitor)

      expect do
        as_staff do
          record.roles = [ buyer ]
          record.roles = [ exhibitor ]
          record.save!
        end
      end.not_to change(AuditEvent, :count)
    end

    it "logs the next role change on its own once one has been logged" do
      record = restricted_to(exhibitor)
      as_staff do
        record.update!(role_ids: [ buyer.id ])
        record.update!(role_ids: [ buyer.id, manager.id ])
      end

      expect(logged_roles).to eq([ %w[buyer], %w[buyer sm] ])
    end

    it "doesn't log roles changed while no one was credited (seeds, the console) with a later change" do
      record = create(factory, project: audience_project, audience: :restricted, roles: [ exhibitor ])
      as_staff { record.update!(label => "Renamed") }

      expect(AuditEvent.last.changeset).not_to have_key("roles")
    end
  end
end

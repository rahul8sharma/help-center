# Behaviour of the ViewTally concern (PopupView, NpsSurveyView): how many times one viewer
# has been shown one record, counted with a single upsert. The model belongs to one owner,
# built by the factory of the same name.
RSpec.shared_examples "a view tally" do
  let(:owner_name) { described_class.reflect_on_all_associations(:belongs_to).sole.name }
  let(:owner_key) { :"#{owner_name}_id" }
  let(:owner) { create(owner_name) }
  let(:tally_at) { Time.zone.local(2026, 11, 12, 9, 30) }

  describe "validations" do
    subject { build(described_class.model_name.singular.to_sym) }

    it { is_expected.to belong_to(owner_name) }
    it { is_expected.to validate_presence_of(:viewer) }
    it { is_expected.to validate_numericality_of(:views_count).only_integer.is_greater_than_or_equal_to(0) }
  end

  describe "view tally constraints" do
    let(:factory) { described_class.model_name.singular.to_sym }

    it "keeps one row per owner and viewer" do
      create(factory, owner_name => owner, viewer: "user:42")

      expect { build(factory, owner_name => owner, viewer: "user:42").save(validate: false) }.to raise_error(ActiveRecord::RecordNotUnique)
    end

    it "refuses a negative count" do
      expect { create(factory).update_columns(views_count: -1) }
        .to raise_error(ActiveRecord::StatementInvalid, /#{described_class.table_name}_views_count_check/)
    end
  end

  describe ".record" do
    it "counts a first view", :aggregate_failures do
      expect { described_class.record(owner, viewer: "user:42", at: tally_at) }.to change(described_class, :count).by(1)

      expect(described_class.sole).to have_attributes(owner_name => owner, viewer: "user:42", views_count: 1,
                                                     last_viewed_at: tally_at, created_at: tally_at, updated_at: tally_at)
    end

    it "adds to the count of a viewer who has seen it before, keeping when they first did", :aggregate_failures do
      described_class.record(owner, viewer: "user:42", at: tally_at)
      later = tally_at + 1.day

      expect { described_class.record(owner, viewer: "user:42", at: later) }.not_to change(described_class, :count)
      expect(described_class.sole).to have_attributes(views_count: 2, last_viewed_at: later, created_at: tally_at, updated_at: later)
    end

    it "counts each viewer and owner separately" do
      other = create(owner_name, project: owner.project)
      described_class.record(owner, viewer: "user:42", at: tally_at)
      described_class.record(owner, viewer: "visitor:abc", at: tally_at)
      described_class.record(other, viewer: "user:42", at: tally_at)
      described_class.record(owner, viewer: "user:42", at: tally_at)

      expect(described_class.order(:id).pluck(owner_key, :viewer, :views_count))
        .to eq([ [ owner.id, "user:42", 2 ], [ owner.id, "visitor:abc", 1 ], [ other.id, "user:42", 1 ] ])
    end

    it "uses the current time by default" do
      travel_to(tally_at) { described_class.record(owner, viewer: "user:42") }

      expect(described_class.sole.last_viewed_at).to eq(tally_at)
    end
  end
end

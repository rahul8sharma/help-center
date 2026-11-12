# Behaviour of the DisplayRules concern (Popup, NpsSurvey): switched on, inside an optional
# schedule, and shown once, a limited number of times or always per person. The model's
# factory has :active and :limited traits, and its views come from the "<factory>_view" factory.
RSpec.shared_examples "display rules" do
  let(:factory) { described_class.model_name.singular.to_sym }
  let(:view_factory) { :"#{factory}_view" }
  let(:rules_now) { Time.zone.local(2026, 11, 12, 12, 0, 0) }
  let(:record) { build(factory) }

  def viewed(record, times, by: "user:42") = create(view_factory, factory => record, viewer: by, views_count: times)

  describe "frequency" do
    it do
      expect(record).to define_enum_for(:frequency)
        .with_values(once: "once", limited: "limited", always: "always")
        .backed_by_column_of_type(:string)
        .with_prefix
        .validating
    end

    it "is inactive, once per person, with no schedule by default", :aggregate_failures do
      expect(described_class.new).to have_attributes(active: false, frequency: "once", max_views: nil, starts_at: nil, ends_at: nil)
      expect(record).to be_valid
    end
  end

  describe "max views" do
    it "is needed when limited", :aggregate_failures do
      record.frequency = :limited
      expect(record).not_to be_valid
      expect(record.errors[:max_views]).to include("is not a number")
    end

    it "is between 2 and 50 when limited", :aggregate_failures do
      record.frequency = :limited
      { 1 => false, 2 => true, 50 => true, 51 => false }.each do |max_views, valid|
        record.max_views = max_views
        expect(record.valid?).to be(valid), "max_views #{max_views}"
      end
      expect(record.errors[:max_views]).to include("must be in 2..50")
      expect(DisplayRules::MAX_VIEWS).to eq(2..50)
    end

    it "is a whole number", :aggregate_failures do
      record.assign_attributes(frequency: :limited, max_views: "2.5")
      expect(record).not_to be_valid
      expect(record.errors[:max_views]).to include("must be an integer")
    end

    it "is kept when limited" do
      expect(create(factory, :limited, max_views: 7).reload.max_views).to eq(7)
    end

    %i[once always].each do |frequency|
      it "is cleared when shown #{frequency}", :aggregate_failures do
        record.assign_attributes(frequency: frequency, max_views: 99)
        expect(record).to be_valid
        expect(record.max_views).to be_nil
      end
    end
  end

  describe "schedule" do
    it "may have only a start, only an end, or neither", :aggregate_failures do
      expect(build(factory, starts_at: rules_now)).to be_valid
      expect(build(factory, ends_at: rules_now)).to be_valid
      expect(build(factory, starts_at: nil, ends_at: nil)).to be_valid
    end

    it "ends after it starts", :aggregate_failures do
      record.assign_attributes(starts_at: rules_now, ends_at: rules_now + 1.minute)
      expect(record).to be_valid

      [ rules_now, rules_now - 1.minute ].each do |ends_at|
        record.ends_at = ends_at
        expect(record).not_to be_valid
        expect(record.errors[:ends_at]).to include("must be after the start")
      end
    end
  end

  describe "display rule constraints" do
    let(:saved) { create(factory) }
    let(:table) { described_class.table_name }

    it "enforces the frequencies" do
      expect { saved.update_columns(frequency: "daily") }.to raise_error(ActiveRecord::StatementInvalid, /#{table}_frequency_check/)
    end

    it "enforces no view limit unless limited" do
      expect { saved.update_columns(max_views: 3) }.to raise_error(ActiveRecord::StatementInvalid, /#{table}_max_views_check/)
    end

    it "enforces a view limit when limited" do
      expect { saved.update_columns(frequency: "limited") }.to raise_error(ActiveRecord::StatementInvalid, /#{table}_max_views_check/)
    end

    it "enforces the view limit range" do
      expect { saved.update_columns(frequency: "limited", max_views: 51) }
        .to raise_error(ActiveRecord::StatementInvalid, /#{table}_max_views_check/)
    end

    it "enforces the schedule" do
      expect { saved.update_columns(starts_at: rules_now, ends_at: rules_now) }
        .to raise_error(ActiveRecord::StatementInvalid, /#{table}_schedule_check/)
    end
  end

  describe ".newest_first" do
    it "orders by creation, newest first, then by id" do
      older = create(factory, created_at: rules_now - 1.day)
      tied_first = create(factory, created_at: rules_now)
      tied_second = create(factory, created_at: rules_now)

      expect(described_class.newest_first).to eq([ tied_second, tied_first, older ])
    end
  end

  describe ".live" do
    def active_with(**attributes) = create(factory, :active, **attributes)

    it "includes active records inside their schedule at the given time" do
      always_on = active_with
      started = active_with(starts_at: rules_now - 1.hour)
      starting_now = active_with(starts_at: rules_now)
      not_ended = active_with(ends_at: rules_now + 1.second)
      within = active_with(starts_at: rules_now - 1.day, ends_at: rules_now + 1.day)
      active_with(starts_at: rules_now + 1.second)
      active_with(ends_at: rules_now)
      active_with(starts_at: rules_now - 2.days, ends_at: rules_now - 1.day)
      create(factory)

      expect(described_class.live(rules_now)).to contain_exactly(always_on, started, starting_now, not_ended, within)
    end

    it "uses the current time by default" do
      travel_to(rules_now) do
        current = active_with(starts_at: rules_now - 1.minute)
        active_with(starts_at: rules_now + 1.minute)

        expect(described_class.live).to contain_exactly(current)
      end
    end

    it "can be joined to another table without ambiguous columns" do
      record = create(factory, :active, :restricted)

      expect(described_class.joins(:roles).live(rules_now)).to eq([ record ])
    end
  end

  describe ".due_for" do
    it "includes a once record until the viewer has seen it", :aggregate_failures do
      unseen = create(factory)
      seen = create(factory).tap { |record| viewed(record, 1) }

      expect(described_class.due_for("user:42")).to contain_exactly(unseen)
      expect(described_class.due_for("user:43")).to contain_exactly(unseen, seen)
    end

    it "includes a limited record until the viewer has seen it max_views times" do
      under = create(factory, :limited, max_views: 3).tap { |record| viewed(record, 2) }
      create(factory, :limited, max_views: 3).tap { |record| viewed(record, 3) }
      fresh = create(factory, :limited)

      expect(described_class.due_for("user:42")).to contain_exactly(under, fresh)
    end

    it "always includes an always record" do
      always = create(factory, frequency: :always).tap { |record| viewed(record, 500) }

      expect(described_class.due_for("user:42")).to contain_exactly(always)
    end

    it "counts a record viewed zero times as unseen" do
      zero = create(factory).tap { |record| viewed(record, 0) }

      expect(described_class.due_for("user:42")).to contain_exactly(zero)
    end
  end

  describe "#frequency_text" do
    it "describes each frequency", :aggregate_failures do
      expect(build(factory).frequency_text).to eq("Once per person")
      expect(build(factory, :limited, max_views: 5).frequency_text).to eq("Up to 5 times per person")
      expect(build(factory, frequency: :always).frequency_text).to eq("On every page view")
    end
  end

  describe "#state" do
    it "is inactive when switched off, whatever the schedule" do
      expect(build(factory, starts_at: rules_now - 1.day, ends_at: rules_now + 1.day).state(rules_now)).to eq("inactive")
    end

    it "is live when active with no schedule" do
      expect(build(factory, :active).state(rules_now)).to eq("live")
    end

    it "is scheduled before it starts, and live from the start", :aggregate_failures do
      expect(build(factory, :active, starts_at: rules_now + 1.second).state(rules_now)).to eq("scheduled")
      expect(build(factory, :active, starts_at: rules_now).state(rules_now)).to eq("live")
    end

    it "is ended from its end, and live before it", :aggregate_failures do
      expect(build(factory, :active, ends_at: rules_now).state(rules_now)).to eq("ended")
      expect(build(factory, :active, starts_at: rules_now - 1.day, ends_at: rules_now + 1.second).state(rules_now)).to eq("live")
    end

    it "uses the current time by default" do
      travel_to(rules_now) do
        expect(build(factory, :active, ends_at: rules_now).state).to eq("ended")
      end
    end
  end

  describe "#view_counts" do
    it "is zero people and zero views before anyone saw it" do
      expect(create(factory).view_counts).to eq(people: 0, views: 0)
    end

    it "counts the people shown it and their views, of this record only" do
      saved = create(factory)
      viewed(saved, 3, by: "user:1")
      viewed(saved, 2, by: "user:2")
      viewed(create(factory), 9, by: "user:1")

      expect(saved.view_counts).to eq(people: 2, views: 5)
    end
  end
end

require "rails_helper"

RSpec.describe EmailVariables do
  let(:project) { build(:project, name: "OneView") }
  let(:contact) { build(:contact, project: project, name: "Ada King Lovelace", email: "ada@example.com", external_id: "42") }
  let(:nameless) { build(:contact, project: project, name: nil, email: nil, external_id: "7") }

  subject(:variables) { described_class.new(contact: contact, project: project) }

  describe ".tag" do
    it "suggests a fallback where there is one", :aggregate_failures do
      expect(described_class.tag("first_name")).to eq(%({{first_name | fallback: "there"}}))
      expect(described_class.tag("email")).to eq("{{email}}")
    end

    it "has a label for every variable" do
      expect(described_class::VARIABLES.keys).to eq(%w[first_name last_name name email user_id project_name])
    end
  end

  describe ".unknown_in" do
    it "lists names that aren't variables, once each", :aggregate_failures do
      expect(described_class.unknown_in("{{frist_name}} {{ company }} {{frist_name}} {{email}}")).to eq(%w[frist_name company])
      expect(described_class.unknown_in(%({{plan | fallback: "free"}}))).to eq(%w[plan])
    end

    it "is empty for known variables, plain text, or nothing", :aggregate_failures do
      expect(described_class.unknown_in("Hi {{first_name}}, from {{project_name}}")).to eq([])
      expect(described_class.unknown_in("No variables {here}")).to eq([])
      expect(described_class.unknown_in(nil)).to eq([])
    end
  end

  describe "#text" do
    it "fills in each variable", :aggregate_failures do
      expect(variables.text("{{first_name}} / {{last_name}} / {{name}} / {{email}} / {{user_id}} / {{project_name}}"))
        .to eq("Ada / King Lovelace / Ada King Lovelace / ada@example.com / 42 / OneView")
      expect(variables.text("Hi {{ first_name }}!")).to eq("Hi Ada!")
    end

    it "uses the value over the fallback" do
      expect(variables.text(%(Hi {{first_name | fallback: "there"}}))).to eq("Hi Ada")
    end

    it "uses the fallback, with straight, HTML or curly quotes, when there's no value", :aggregate_failures do
      nameless_variables = described_class.new(contact: nameless, project: project)

      expect(nameless_variables.text(%(Hi {{first_name | fallback: "there"}}))).to eq("Hi there")
      expect(nameless_variables.text("Hi {{first_name|fallback:&quot;friend&quot;}}")).to eq("Hi friend")
      expect(nameless_variables.text("Hi {{ first_name | fallback: “you” }}")).to eq("Hi you")
    end

    it "leaves a variable with no value and no fallback empty" do
      expect(described_class.new(contact: nameless, project: project).text("Hi {{first_name}}, {{email}}.")).to eq("Hi , .")
    end

    it "leaves unknown variables empty and nil as empty", :aggregate_failures do
      expect(variables.text("{{company}}x")).to eq("x")
      expect(variables.text(nil)).to eq("")
    end

    it "keeps the contact's values raw" do
      contact.name = "<b>x</b> & co"

      expect(variables.text("{{name}}")).to eq("<b>x</b> & co")
    end
  end

  describe "#html" do
    it "escapes the contact's values" do
      contact.name = "<b>x</b> & co"

      expect(variables.html("<div>Hi {{name}}</div>")).to eq("<div>Hi &lt;b&gt;x&lt;/b&gt; &amp; co</div>")
    end

    it "keeps a fallback as Trix wrote it, already HTML" do
      html = described_class.new(contact: nameless, project: project).html("<div>Hi {{first_name | fallback: &quot;Tom &amp; Jo&quot;}}</div>")

      expect(html).to eq("<div>Hi Tom &amp; Jo</div>")
    end
  end
end

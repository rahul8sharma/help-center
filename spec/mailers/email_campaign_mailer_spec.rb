require "rails_helper"

RSpec.describe EmailCampaignMailer do
  let(:project) { create(:project, name: "OneView", brand_color: "#0f766e", support_email: "help@example.com") }
  let(:links) do
    %(<a href="https://example.com/new?a=1&amp;b=2">What's new</a> <a href="HTTP://example.com/caps">Caps</a> ) +
      %(<a href="mailto:help@example.com">Mail us</a> <a href="{{name}}">Odd</a> <a href="/relative">Here</a>)
  end
  let(:campaign) do
    create(:email_campaign, project: project, from_name: "The OneView team", reply_to: "team@example.com",
                            subject: %(Hi {{first_name | fallback: "there"}}), preheader: "News for {{name}}",
                            body: "<div>Hello {{first_name}}, from {{project_name}}.</div><div>#{links}</div>")
  end
  let(:contact) { create(:contact, project: project, name: "Eve Lovelace", email: "eve@example.com") }

  def html(mail) = mail.html_part.body.decoded

  def text(mail) = mail.text_part.body.decoded

  def hrefs(mail) = Nokogiri::HTML5(html(mail)).css(".email-body a").map { |link| [ link.text, link["href"] ] }.to_h

  describe "#campaign" do
    let(:delivery) { create(:email_delivery, email_campaign: campaign, contact: contact) }

    subject(:mail) { described_class.with(delivery:).campaign }

    it "goes to the contact, from the email's sender, replying to its reply-to address", :aggregate_failures do
      expect(mail[:to].value).to eq("Eve Lovelace <eve@example.com>")
      expect(mail[:from].value).to eq("The OneView team <no-reply@help-center.localhost>")
      expect(mail.reply_to).to eq([ "team@example.com" ])
      expect(mail.subject).to eq("Hi Eve")
    end

    it "asks mail apps to show one-click unsubscribe", :aggregate_failures do
      expect(mail["List-Unsubscribe"].value).to eq("<http://example.com/email/unsubscribe?token=#{delivery.token}>")
      expect(mail["List-Unsubscribe-Post"].value).to eq("List-Unsubscribe=One-Click")
    end

    it "is personalised, with the preheader, an unsubscribe link and an open-tracking image", :aggregate_failures do
      body = html(mail)
      expect(body).to include("Hello Eve, from OneView.", "News for Eve Lovelace", "<title>Hi Eve</title>")
      expect(body).to include(%(href="http://example.com/email/unsubscribe?token=#{delivery.token}"))
      expect(body).to include(%(<img src="http://example.com/email/open.gif?token=#{delivery.token}"))
      expect(text(mail)).to include("Hello Eve, from OneView.", "Unsubscribe: http://example.com/email/unsubscribe?token=#{delivery.token}")
    end

    it "sends web links through the click counter, signed for this delivery", :aggregate_failures do
      links = hrefs(mail)
      [ [ "What's new", "https://example.com/new?a=1&b=2" ], [ "Caps", "HTTP://example.com/caps" ] ].each do |label, url|
        click = URI.parse(links.fetch(label))
        query = Rack::Utils.parse_query(click.query)
        expect(click.path).to eq("/email/click")
        expect(query["token"]).to eq(delivery.token)
        expect(EmailDelivery.link_verifier.verified(query["url"], purpose: delivery.link_purpose)).to eq(url)
      end
    end

    it "leaves mailto links, and drops links that aren't web or mailto once filled in", :aggregate_failures do
      links = hrefs(mail)
      expect(links["Mail us"]).to eq("mailto:help@example.com")
      expect(links["Odd"]).to be_nil
      expect(links["Here"]).to be_nil
    end

    it "is branded by default, with the project's name in its colour" do
      expect(html(mail)).to include("background:#0f766e;border-radius:12px 12px 0 0")
    end

    it "is plain text-like with the plain template", :aggregate_failures do
      campaign.update!(template: :plain, preheader: nil)

      expect(html(mail)).not_to include("border-radius:12px 12px 0 0")
      expect(html(mail)).not_to include("display:none;max-height:0")
    end

    it "uses the project's name and support email when the email has none", :aggregate_failures do
      campaign.update!(from_name: nil, reply_to: nil)

      expect(mail[:from].value).to eq("OneView <no-reply@help-center.localhost>")
      expect(mail.reply_to).to eq([ "help@example.com" ])
    end

    it "has no reply-to when there's nowhere for replies to go" do
      project.update!(support_email: nil)
      campaign.update!(reply_to: nil)

      expect(mail.reply_to).to be_nil
    end

    it "fills in the name the email was sent to when the contact has been deleted", :aggregate_failures do
      delivery
      contact.destroy!
      mail = described_class.with(delivery: delivery.reload).campaign

      expect(mail[:to].value).to eq("Eve Lovelace <eve@example.com>")
      expect(mail.subject).to eq("Hi Eve")
    end

    it "is addressed to just the email when there's no name", :aggregate_failures do
      nameless = create(:email_delivery, email_campaign: campaign, contact: create(:contact, project: project, name: nil, email: "x@example.com"))
      mail = described_class.with(delivery: nameless).campaign

      expect(mail[:to].value).to eq("x@example.com")
      expect(mail.subject).to eq("Hi there")
    end
  end

  describe "#preview" do
    it "is the email as the given contact gets it, untracked", :aggregate_failures do
      mail = described_class.with(campaign:, contact:, to: "staff@example.com").preview

      expect(mail.to).to eq([ "staff@example.com" ])
      expect(mail.subject).to eq("Hi Eve")
      expect(mail["List-Unsubscribe"]).to be_nil
      expect(html(mail)).not_to include("open.gif")
      expect(html(mail)).to include(%(href="#"))
      expect(hrefs(mail)).to include("What's new" => "https://example.com/new?a=1&b=2", "Mail us" => "mailto:help@example.com",
                                     "Odd" => nil, "Here" => nil)
    end

    it "finds the contact by id, as a queued test email does" do
      mail = described_class.with(campaign:, contact_id: contact.id, to: "staff@example.com").preview

      expect(mail.subject).to eq("Hi Eve")
    end

    it "uses the sample contact for a blank id" do
      mail = described_class.with(campaign:, contact_id: "", to: "staff@example.com").preview

      expect(mail.subject).to eq("Hi Alex")
    end

    it "marks a test in the subject" do
      mail = described_class.with(campaign:, contact:, to: "staff@example.com", test: true).preview

      expect(mail.subject).to eq("[Test] Hi Eve")
    end
  end
end

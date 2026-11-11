require "rails_helper"

RSpec.describe PasswordsMailer do
  subject(:mail) { described_class.reset(user) }

  let(:user) { create(:user, email_address: "editor@example.com") }

  it "sends the reset link to the user from the default address" do
    aggregate_failures do
      expect(mail.to).to eq([ "editor@example.com" ])
      expect(mail.from).to eq([ "no-reply@help-center.localhost" ])
      expect(mail.subject).to eq("Reset your password")
    end
  end

  it "links to the reset page and says when it expires in both parts" do
    [ mail.html_part, mail.text_part ].each do |part|
      body = part.body.decoded

      aggregate_failures(part.content_type) do
        expect(body).to match(%r{http://example\.com/passwords/[^/\s"]+/edit})
        expect(body).to include("15 minutes")
      end
    end
  end

  it "delivers through the test adapter" do
    expect { mail.deliver_now }.to change(ActionMailer::Base.deliveries, :size).by(1)
  end
end

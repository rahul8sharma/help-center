require "rails_helper"

RSpec.describe "Passwords" do
  let(:user) { create(:user) }

  describe "GET /passwords/new" do
    it "renders the form" do
      get new_password_path

      expect(response).to have_http_status(:ok)
    end
  end

  describe "POST /passwords" do
    it "emails reset instructions to a known address" do
      expect { post passwords_path, params: { email_address: user.email_address } }
        .to have_enqueued_mail(PasswordsMailer, :reset)
      expect(response).to redirect_to(new_session_path)
    end

    it "says the same for an unknown address without sending mail" do
      expect { post passwords_path, params: { email_address: "nobody@example.com" } }
        .not_to have_enqueued_mail
      expect(response).to redirect_to(new_session_path)
    end
  end

  describe "GET /passwords/:token/edit" do
    it "renders the form for a valid token" do
      get edit_password_path(user.password_reset_token)

      expect(response).to have_http_status(:ok)
    end

    it "redirects for an invalid token" do
      get edit_password_path("nope")

      aggregate_failures do
        expect(response).to redirect_to(new_password_path)
        expect(flash[:alert]).to include("invalid or has expired")
      end
    end
  end

  describe "PUT /passwords/:token" do
    it "changes the password and signs out every session" do
      create(:session, user: user)
      put password_path(user.password_reset_token), params: { password: "new-password", password_confirmation: "new-password" }

      aggregate_failures do
        expect(response).to redirect_to(new_session_path)
        expect(user.reload.authenticate("new-password")).to be_truthy
        expect(user.sessions).to be_empty
      end
    end

    it "redirects back when the passwords don't match" do
      token = user.password_reset_token
      put password_path(token), params: { password: "new-password", password_confirmation: "other" }

      expect(response).to redirect_to(edit_password_path(token))
    end
  end
end

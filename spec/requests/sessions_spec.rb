require "rails_helper"

RSpec.describe "Sessions" do
  let(:user) { create(:user) }

  describe "GET /session/new" do
    it "renders the sign-in form" do
      get new_session_path

      aggregate_failures do
        expect(response).to have_http_status(:ok)
        expect(response.body).to include("Sign in")
      end
    end
  end

  describe "POST /session" do
    it "signs in and returns to the page that asked for it" do
      get admin_projects_path
      sign_in user

      expect(response).to redirect_to(admin_projects_url)
    end

    it "goes to the admin without a stored page" do
      sign_in user

      expect(response).to redirect_to(admin_root_url)
    end

    it "rejects a wrong password" do
      sign_in user, password: "wrong"

      aggregate_failures do
        expect(response).to redirect_to(new_session_path)
        expect(flash[:alert]).to eq("Try another email address or password.")
      end
    end
  end

  describe "DELETE /session" do
    it "signs out" do
      sign_in user

      expect { delete session_path }.to change(Session, :count).by(-1)
      expect(response).to redirect_to(new_session_path)
    end
  end

  describe "a stale session cookie" do
    it "asks to sign in again" do
      sign_in user
      Session.delete_all

      get admin_projects_path

      expect(response).to redirect_to(new_session_path)
    end
  end
end

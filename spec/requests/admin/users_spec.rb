require "rails_helper"

RSpec.describe "Admin users" do
  describe "as an admin" do
    include_context "signed in as an admin"

    let!(:other) { create(:user, name: "Zed") }

    it "lists users with edit and delete for others" do
      get admin_users_path

      aggregate_failures do
        expect(response).to have_http_status(:ok)
        expect(response.body).to include("Zed", "New user", admin_user_path(other))
        expect(response.body).not_to include(%(action="#{admin_user_path(current_user)}"))
      end
    end

    it "renders the new form with a role picker" do
      get new_admin_user_path

      expect(response.body).to include("Role")
    end

    it "creates a user" do
      expect {
        post admin_users_path, params: { user: { name: "New", email_address: "new@example.com", role: "admin", password: "secret123", password_confirmation: "secret123" } }
      }.to change(User, :count).by(1)

      aggregate_failures do
        expect(response).to redirect_to(admin_users_path)
        expect(User.find_by!(email_address: "new@example.com")).to be_admin
      end
    end

    it "re-renders the new form with errors" do
      post admin_users_path, params: { user: { name: "", email_address: "bad", password: "" } }

      expect(response).to have_http_status(:unprocessable_content)
    end

    it "renders the edit form" do
      get edit_admin_user_path(other)

      expect(response.body).to include("Edit Zed", "Leave blank to keep the current password.")
    end

    it "keeps the password when it is left blank" do
      patch admin_user_path(other), params: { user: { name: "Zoe", password: "", password_confirmation: "" } }

      aggregate_failures do
        expect(response).to redirect_to(admin_users_path)
        expect(other.reload.name).to eq("Zoe")
        expect(other.authenticate("password")).to be_truthy
      end
    end

    it "changes the password when one is given" do
      patch admin_user_path(other), params: { user: { password: "changed123", password_confirmation: "changed123" } }

      expect(other.reload.authenticate("changed123")).to be_truthy
    end

    it "re-renders the edit form with errors" do
      patch admin_user_path(other), params: { user: { email_address: "bad" } }

      aggregate_failures do
        expect(response).to have_http_status(:unprocessable_content)
        expect(response.body).to include("Edit Zed")
      end
    end

    it "deletes another user" do
      expect { delete admin_user_path(other) }.to change(User, :count).by(-1)
      expect(flash[:notice]).to eq("User deleted.")
    end

    it "won't delete the signed-in user" do
      expect { delete admin_user_path(current_user) }.not_to change(User, :count)
      expect(flash[:alert]).to eq("You can't delete yourself.")
    end

    it "won't delete an author" do
      create(:article, author: other)

      expect { delete admin_user_path(other) }.not_to change(User, :count)
      expect(flash[:alert]).to include("articles")
    end
  end

  describe "as an editor" do
    include_context "signed in as an editor"

    it "lists only themselves" do
      create(:user, name: "Someone else")
      get admin_users_path

      aggregate_failures do
        expect(response.body).to include(current_user.name)
        expect(response.body).not_to include("Someone else", "New user")
      end
    end

    it "edits their own account without a role picker" do
      get edit_admin_user_path(current_user)

      expect(response.body).not_to include("Role")
    end

    it "can't promote themselves" do
      patch admin_user_path(current_user), params: { user: { name: "Me", role: "admin" } }

      aggregate_failures do
        expect(current_user.reload.name).to eq("Me")
        expect(current_user).to be_editor
      end
    end

    it_behaves_like "an action editors may not take" do
      let(:perform) { get edit_admin_user_path(create(:user)) }
    end
  end
end

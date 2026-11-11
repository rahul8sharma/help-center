RSpec.shared_context "signed in as an admin" do
  let(:current_user) { create(:user, :admin) }

  before { sign_in current_user }
end

RSpec.shared_context "signed in as an editor" do
  let(:current_user) { create(:user) }

  before { sign_in current_user }
end

RSpec.shared_examples "an action that requires signing in" do
  it "redirects to the sign-in page" do
    perform

    expect(response).to redirect_to(new_session_path)
  end
end

RSpec.shared_examples "an action editors may not take" do
  include_context "signed in as an editor"

  it "redirects to the admin home with an alert" do
    perform

    aggregate_failures do
      expect(response).to redirect_to(admin_root_path)
      expect(flash[:alert]).to be_present
    end
  end
end

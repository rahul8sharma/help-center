require "rails_helper"

RSpec.describe "Popup activation" do
  let(:project) { create(:project) }

  describe "POST" do
    let(:popup) { create(:popup, project: project, title: "Badge pickup") }

    it "activates the popup and returns to it", :aggregate_failures do
      post project_popup_activation_path(project, popup)

      expect(response).to redirect_to(project_popup_path(project, popup))
      expect(popup.reload).to be_active
      expect(flash[:notice]).to eq("“Badge pickup” is active.")
    end

    it "returns to the page it was switched on from" do
      post project_popup_activation_path(project, popup), headers: { "HTTP_REFERER" => project_popups_url(project, page: 2) }

      expect(response).to redirect_to(project_popups_url(project, page: 2))
    end

    it "is a 404 for another project's popup", :aggregate_failures do
      other = create(:popup)
      post project_popup_activation_path(project, other)

      expect(response).to have_http_status(:not_found)
      expect(other.reload).not_to be_active
    end
  end

  describe "DELETE" do
    let(:popup) { create(:popup, :active, project: project, title: "Badge pickup") }

    it "deactivates the popup and returns to it", :aggregate_failures do
      delete project_popup_activation_path(project, popup)

      expect(response).to redirect_to(project_popup_path(project, popup))
      expect(response).to have_http_status(:see_other)
      expect(popup.reload).not_to be_active
      expect(flash[:notice]).to eq("“Badge pickup” is inactive.")
    end

    it "deactivates a restricted popup whose roles have all been deleted", :aggregate_failures do
      popup.update!(audience: :restricted, roles: [ create(:role, project: project) ])
      popup.roles.sole.destroy!
      delete project_popup_activation_path(project, popup)

      expect(response).to redirect_to(project_popup_path(project, popup))
      expect(popup.reload).not_to be_active
    end

    it "returns to the page it was switched off from" do
      delete project_popup_activation_path(project, popup), headers: { "HTTP_REFERER" => project_popups_url(project) }

      expect(response).to redirect_to(project_popups_url(project))
    end

    it "is a 404 for another project's popup", :aggregate_failures do
      other = create(:popup, :active)
      delete project_popup_activation_path(project, other)

      expect(response).to have_http_status(:not_found)
      expect(other.reload).to be_active
    end
  end
end

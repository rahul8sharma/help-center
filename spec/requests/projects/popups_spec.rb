require "rails_helper"

RSpec.describe "Project popups" do
  let(:project) { create(:project, name: "OneView") }
  let(:exhibitor) { create(:role, project: project, name: "Exhibitor", key: "exhibitor") }
  let(:valid_params) do
    { title: "Badge pickup moved", body: "<p>Now in <strong>Hall B</strong>.</p>", footer_text: "Questions? Ask us.",
      link_url: "https://example.com/badges", link_label: "See where", audience: "everyone", frequency: "once",
      max_views: "", starts_at: "", ends_at: "", active: "1" }
  end

  describe "GET index" do
    it "says when there are none", :aggregate_failures do
      get project_popups_path(project)

      expect(response).to have_http_status(:ok)
      expect(response.body).to include("No popups yet")
      assert_select "a[href=?]", new_project_popup_path(project), text: "New popup"
      assert_select "nav[aria-label=Pagination]", count: 0
    end

    it "lists each popup with its audience, frequency, reach, status and actions", :aggregate_failures do
      live = create(:popup, :active, project: project, title: "Live one", frequency: :always)
      create(:popup_view, popup: live, viewer: "user:1", views_count: 3)
      create(:popup_view, popup: live, viewer: "user:2", views_count: 2)
      create(:popup, project: project, title: "Quiet one", audience: :restricted, roles: [ exhibitor ])

      get project_popups_path(project)

      assert_select "tbody tr", count: 2
      assert_select "tr", text: /Live one/ do
        assert_select "a[href=?]", project_popup_path(project, live), text: "Live one"
        assert_select "p", text: "Any time"
        assert_select "span.chip", text: "Everyone"
        assert_select "td", text: "On every page view"
        assert_select "td[title='5 views']", text: "2 people"
        assert_select ".badge", text: "Live"
        assert_select "button[aria-label='Deactivate Live one']"
        assert_select "a[aria-label='Edit Live one'][href=?]", edit_project_popup_path(project, live)
      end
      assert_select "tr", text: /Quiet one/ do
        assert_select "li.chip", text: "Exhibitor"
        assert_select "td", text: "Once per person"
        assert_select "td[title='0 views']", text: "0 people"
        assert_select ".badge", text: "Inactive"
        assert_select "button[aria-label='Activate Quiet one']"
      end
      assert_select "nav[aria-label=Pagination]", text: /Showing 1–2 of 2 popups/
    end

    it "shows each popup's schedule and whether it has started or ended", :aggregate_failures do
      travel_to(Time.zone.local(2026, 11, 12, 12, 0)) do
        create(:popup, :active, project: project, title: "Later", starts_at: Time.zone.local(2026, 12, 1, 9, 0),
                                ends_at: Time.zone.local(2026, 12, 2, 17, 30))
        create(:popup, :active, project: project, title: "Over", ends_at: Time.zone.local(2026, 11, 1, 9, 0))
        create(:popup, :active, :limited, project: project, title: "Started", starts_at: Time.zone.local(2026, 11, 1, 9, 0))

        get project_popups_path(project)
      end

      assert_select "tr", text: /Later/ do
        assert_select "p", text: "From 01 Dec 09:00 until 02 Dec 17:30 UTC"
        assert_select ".badge", text: "Scheduled"
      end
      assert_select "tr", text: /Over/ do
        assert_select "p", text: "Until 01 Nov 09:00 UTC"
        assert_select ".badge", text: "Ended"
      end
      assert_select "tr", text: /Started/ do
        assert_select "p", text: "From 01 Nov 09:00 UTC"
        assert_select "td", text: "Up to 3 times per person"
        assert_select ".badge", text: "Live"
      end
    end

    it "sums up a popup shown to every role" do
      second = create(:role, project: project, name: "Buyer")
      create(:popup, project: project, audience: :restricted, roles: [ exhibitor, second ])

      get project_popups_path(project)

      assert_select "span.chip[title='Buyer, Exhibitor']", text: "All roles (2)"
    end

    describe "pagination" do
      before { create_list(:popup, 11, project: project) }

      it "shows 10 per page, newest first", :aggregate_failures do
        oldest = project.popups.order(:created_at, :id).first

        get project_popups_path(project)
        assert_select "tbody tr", count: 10
        assert_select "nav[aria-label=Pagination] a[rel=next][href=?]", project_popups_path(project, page: 2)
        expect(response.body).not_to include(">#{oldest.title}<")

        get project_popups_path(project, page: 2)
        assert_select "tbody tr", count: 1
        assert_select "tbody tr", text: /#{oldest.title}/
        assert_select "nav[aria-label=Pagination] a[rel=prev][href=?]", project_popups_path(project)
      end
    end

    it "is a 404 for an unknown project" do
      get project_popups_path(project_slug: "missing")

      expect(response).to have_http_status(:not_found)
    end
  end

  describe "GET show" do
    let(:popup) do
      create(:popup, :active, project: project, title: "Badge pickup moved", body: "<p>Now in <strong>Hall B</strong>.</p>",
                              footer_text: "Questions? Ask us.", link_url: "https://example.com/badges")
    end

    it "previews the popup, without a close button, with its settings and reach", :aggregate_failures do
      create(:popup_view, popup: popup, views_count: 2)
      get project_popup_path(project, popup)

      expect(response).to have_http_status(:ok)
      assert_select "title", text: /Badge pickup moved · OneView/
      assert_select "section #popup" do
        assert_select "h1", text: "Badge pickup moved"
        assert_select "strong", text: "Hall B"
        assert_select "a[href='https://example.com/badges']", text: /Learn more/
        assert_select "[data-popup-close]", count: 0
      end
      assert_select "dd", text: "Live"
      assert_select "dd", text: "Everyone"
      assert_select "dd", text: "Once per person"
      assert_select "dd", text: "Any time"
      assert_select "dd", text: "1 person, 2 views"
      assert_select "button", text: "Deactivate"
      assert_select "a[href=?]", edit_project_popup_path(project, popup), text: "Edit"
      assert_select "form[action=?][data-turbo-confirm]", project_popup_path(project, popup) do
        assert_select "button", text: "Delete"
      end
    end

    it "says nobody has seen a new popup", :aggregate_failures do
      popup.update!(active: false)
      get project_popup_path(project, popup)

      assert_select "dd", text: "0 people, 0 views"
      assert_select "button", text: "Activate"
    end

    it "lists the roles of a restricted popup" do
      popup.update!(audience: :restricted, roles: [ exhibitor ])
      get project_popup_path(project, popup)

      assert_select "dd ul[aria-label=Roles] li", text: "Exhibitor"
    end

    it "is a 404 for another project's popup" do
      get project_popup_path(project, create(:popup))

      expect(response).to have_http_status(:not_found)
    end
  end

  describe "GET new" do
    it "renders the form, with the roles to choose from", :aggregate_failures do
      exhibitor
      get new_project_popup_path(project)

      expect(response).to have_http_status(:ok)
      assert_select "input[name='popup[title]'][maxlength='80'][required]"
      assert_select "input[name='popup[audience]'][value=restricted]:not([disabled])"
      assert_select "input[name='popup[role_ids][]'][value=?]", exhibitor.id.to_s
      assert_select "input[name='popup[frequency]'][value=once][checked]"
      assert_select "input[name='popup[max_views]'][min='2'][max='50']"
      assert_select "input[name='popup[active]'][type=checkbox]"
      assert_select "a[href=?]", project_popups_path(project), text: "Cancel"
      expect(response.body).to include("Visitors see the popup if it's for everyone")
    end

    it "points to the Roles tab when the project has no roles", :aggregate_failures do
      get new_project_popup_path(project)

      assert_select "input[name='popup[audience]'][value=restricted][disabled]"
      assert_select "a[href=?]", project_roles_path(project), text: "Roles"
      expect(response.body).to include("to limit popups to them")
    end
  end

  describe "POST create" do
    it "creates an active popup", :aggregate_failures do
      expect { post project_popups_path(project), params: { popup: valid_params } }.to change(project.popups, :count).by(1)

      popup = project.popups.sole
      expect(response).to redirect_to(project_popup_path(project, popup))
      expect(flash[:notice]).to eq("Popup created and active.")
      expect(popup).to have_attributes(title: "Badge pickup moved", footer_text: "Questions? Ask us.", link_url: "https://example.com/badges",
                                       link_label: "See where", frequency: "once", max_views: nil, active: true,
                                       starts_at: nil, ends_at: nil)
      expect(popup.body.to_s).to include("<strong>Hall B</strong>")
    end

    it "creates an inactive, limited, scheduled popup for some roles", :aggregate_failures do
      post project_popups_path(project), params: {
        popup: valid_params.merge(active: "0", audience: "restricted", role_ids: [ "", exhibitor.id.to_s ], frequency: "limited",
                                  max_views: "4", starts_at: "2026-12-01T09:00", ends_at: "2026-12-02T17:30")
      }

      popup = project.popups.sole
      expect(flash[:notice]).to eq("Popup created. It's inactive until you activate it.")
      expect(popup).to have_attributes(active: false, frequency: "limited", max_views: 4, roles: [ exhibitor ],
                                       starts_at: Time.zone.local(2026, 12, 1, 9, 0), ends_at: Time.zone.local(2026, 12, 2, 17, 30))
    end

    it "re-renders the form with errors", :aggregate_failures do
      expect { post project_popups_path(project), params: { popup: valid_params.merge(title: "", link_url: "example.com") } }
        .not_to change(Popup, :count)

      expect(response).to have_http_status(:unprocessable_content)
      expect(response.body).to include("Title can&#39;t be blank", "must be a full web address")
      assert_select "a[href=?]", project_popups_path(project), text: "Cancel"
    end

    it "is a 400 without popup params" do
      post project_popups_path(project), params: { title: "x" }

      expect(response).to have_http_status(:bad_request)
    end
  end

  describe "GET edit" do
    it "renders the form filled in, cancelling back to the popup", :aggregate_failures do
      popup = create(:popup, :limited, project: project, title: "Badge pickup moved")
      get edit_project_popup_path(project, popup)

      expect(response).to have_http_status(:ok)
      assert_select "title", text: /Edit Badge pickup moved/
      assert_select "input[name='popup[title]'][value='Badge pickup moved']"
      assert_select "input[name='popup[frequency]'][value=limited][checked]"
      assert_select "input[name='popup[max_views]'][value='3']"
      assert_select "a[href=?]", project_popup_path(project, popup), text: "Cancel"
    end
  end

  describe "PATCH update" do
    let(:popup) { create(:popup, :limited, project: project, title: "Old title") }

    it "updates the popup", :aggregate_failures do
      patch project_popup_path(project, popup), params: { popup: { title: "New title", frequency: "always" } }

      expect(response).to redirect_to(project_popup_path(project, popup))
      expect(flash[:notice]).to eq("Popup updated.")
      expect(popup.reload).to have_attributes(title: "New title", frequency: "always", max_views: nil)
    end

    it "re-renders the form with errors", :aggregate_failures do
      patch project_popup_path(project, popup), params: { popup: { starts_at: "2026-12-02T09:00", ends_at: "2026-12-01T09:00" } }

      expect(response).to have_http_status(:unprocessable_content)
      expect(response.body).to include("Ends at must be after the start")
      expect(popup.reload.starts_at).to be_nil
    end

    it "is a 404 for another project's popup" do
      patch project_popup_path(project, create(:popup)), params: { popup: { title: "Hijacked" } }

      expect(response).to have_http_status(:not_found)
    end
  end

  describe "DELETE destroy" do
    it "deletes the popup with its views and role links", :aggregate_failures do
      popup = create(:popup, project: project, audience: :restricted, roles: [ exhibitor ])
      create(:popup_view, popup: popup)

      expect { delete project_popup_path(project, popup) }
        .to change(Popup, :count).by(-1).and change(PopupView, :count).by(-1).and change(PopupRole, :count).by(-1)
      expect(response).to redirect_to(project_popups_path(project))
      expect(response).to have_http_status(:see_other)
      expect(flash[:notice]).to eq("Popup deleted.")
      expect(exhibitor.reload).to be_persisted
    end

    it "is a 404 for another project's popup", :aggregate_failures do
      other = create(:popup)

      expect { delete project_popup_path(project, other) }.not_to change(Popup, :count)
      expect(response).to have_http_status(:not_found)
    end
  end
end

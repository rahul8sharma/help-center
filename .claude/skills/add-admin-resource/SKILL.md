---
name: add-admin-resource
description: Recipe for adding a new staff-managed resource to the help-center admin (usually nested under a project, like collections or articles), end to end - migration, model, ability, routes, controller, Bootstrap views, factory, model and request specs, seeds and docs. Use when the user asks for a new admin screen, entity or CRUD.
argument-hint: "<resource name and fields>"
---

# Add an admin resource

Follow `change-workflow`. Copy the shape of `collections`, the simplest nested resource:
`app/controllers/admin/projects/collections_controller.rb`, `app/views/admin/projects/collections/`, `spec/requests/admin/projects/collections_spec.rb`.

## Checklist
1. **Migration.** A new `create_<things>` file is allowed here, because it's a new table. Use:
   - `t.references :project, null: false, foreign_key: true`
   - `null: false` on required columns
   - unique indexes that mirror uniqueness validations
   - a check constraint for any string enum

   Then rebuild all the databases with `rewrite-migrations` step 3.
2. **Model** (`app/models/<thing>.rb`):
   - `belongs_to :project`
   - validations that mirror the DB
   - `include Sluggable` + `slug_from :name` if it has public URLs
   - scopes such as `ordered`

   Add `has_many :<things>, dependent:` to `Project`.
3. **Ability** (`app/abilities/ability.rb`). Admins get `:manage, :all` already. Decide what editors get and add it explicitly.
4. **Routes** (`config/routes.rb`): go inside `resources :projects ... scope module: :projects do`, using `param: :slug` when the resource is sluggable. Admin routes must come before the public `:project_slug` scope at the end of the file.
5. **Controller.** Create `Admin::Projects::<Things>Controller < BaseController`:
   - `load_and_authorize_resource through: :project` (+ `find_by: :slug, id_param: :slug`)
   - `params.expect(<thing>: [...])`
   - `render :new/:edit, status: :unprocessable_content` when a save fails
   - `redirect_to ..., status: :see_other` after destroy
6. **Views.** Bootstrap 5.3 in the admin layout.
   - Start each page with `<%= render "admin/projects/tabs", project: @project %>`. Add a tab to `_tabs.html.erb` if the resource deserves one.
   - Forms use `form_with model: [ :admin, project, thing ]`, `render "admin/shared/errors", record:`, and Bootstrap classes.
   - Use `button_to ... method: :delete` with `form: { data: { turbo_confirm: } }` for destroy.
   - Show empty states.
7. **Factory** in `spec/factories/`, with valid defaults. `spec/factories_spec.rb` builds every factory and trait automatically.
8. **Specs:**
   - A model spec: validations, associations, scopes, and the `"sluggable"` shared example if it applies.
   - Ability examples for editors.
   - A request spec covering every action: success, validation failure, a 404 for another project's record, and denial for editors where it applies, via `it_behaves_like "an action editors may not take"`.
9. **Seeds.** Add sample data if the demo should show it, and keep `db/seeds.rb` idempotent.
10. **Verify and document.** Run the full suite, rubocop, brakeman, and run-app screenshots with `--login`. Update CLAUDE.md's app layout notes if the structure changed, and README if staff-facing behaviour changed. Then offer a commit.

---
name: add-resource
description: Recipe for adding a new staff-managed resource to the help-center staff area (usually nested under a project, like collections or articles), end to end - migration, model, routes, controller, Tailwind views, factory, model and request specs, seeds and docs. Use when the user asks for a new staff screen, entity or CRUD.
argument-hint: "<resource name and fields>"
---

# Add a staff resource

Follow `change-workflow`. Copy the shape of `collections`, the simplest nested resource:
- `app/controllers/projects/collections_controller.rb`
- `app/views/projects/collections/`
- `spec/requests/projects/collections_spec.rb`

There is **no login or authorization** for now. Don't add CanCanCan, `authorize!` or user checks; scoping through `@project` is the protection that exists.

## Checklist
1. **Migration.** A new `create_<things>` file is allowed here, because it's a new table. Use:
   - `t.references :project, null: false, foreign_key: true`
   - `null: false` on required columns
   - unique indexes that mirror uniqueness validations
   - a check constraint for any string enum

   Then rebuild every database with `rewrite-migrations` step 3.
2. **Model** (`app/models/<thing>.rb`):
   - `belongs_to :project`
   - validations that mirror the DB
   - `include Sluggable` + `slug_from :name` if it has URLs
   - scopes such as `ordered`

   Add `has_many :<things>, dependent:` to `Project`.
3. **Routes** (`config/routes.rb`): go inside `resources :projects ... scope module: :projects do`, using `param: :slug` when the resource is sluggable.
4. **Controller.** Create `Projects::<Things>Controller < BaseController`:
   - `before_action :set_<thing>`, finding through `@project.<things>.find_by!(slug: params[:slug])` so another project's record is a 404
   - `params.expect(<thing>: [...])`
   - `render :new/:edit, status: :unprocessable_content` when a save fails
   - `redirect_to ..., status: :see_other` after destroy
5. **Views.** Tailwind. Controllers inheriting `Projects::BaseController` get the `project` layout (project sidebar beside the page, nested in `application`), so views render only their own content:
   - If the resource deserves a sidebar item, add it to `nav_items` in `app/views/layouts/project.html.erb`, with the `controller_name`s that should mark it current, and extend `spec/requests/projects/sidebar_spec.rb`. If it belongs with articles instead, add a tab to `app/views/projects/_articles_tabs.html.erb` and its controller name to the layout's `%w[articles collections]` lists.
   - Forms use `form_with model: [ project, thing ], class: "card"`, then `render "shared/errors", record:` (no wrapper), then a `grid gap-5 p-6` of fields with `label`/`input`/`hint`, then a footer with `btn btn-primary` and `btn btn-secondary`.
   - Tables go in a `card relative overflow-x-auto`. `relative` keeps an `sr-only` header (absolutely positioned) inside the scroll box; without it, it widens the whole page on phones.
   - Index lists paginate 10 per page: `@pagination = Pagination.new(scope, page: params[:page])` in the controller, iterate `@pagination.records`, and render `shared/pagination` after the table with `noun:` and a `path:` lambda that keeps the list's filters (`page: (page if page > 1)`). Request specs cover page 2 and the links.
   - Use `button_to ... method: :delete, class: "btn btn-danger btn-sm"` with `form: { data: { turbo_confirm: } }` for destroy.
   - Show empty states.
6. **Factory** in `spec/factories/`, with valid defaults. `spec/factories_spec.rb` builds every factory and trait automatically.
7. **Specs:**
   - A model spec: validations, associations, scopes, and the `"sluggable"` shared example if it applies.
   - A request spec covering every action: success, validation failure, and a 404 for another project's record.
8. **Seeds.** Add sample data if it helps, and keep `db/seeds.rb` idempotent.
9. **Verify and document.**
   - Run the full suite, rubocop and brakeman, plus run-app screenshots of the new pages.
   - Update CLAUDE.md "Layout of the app" if the structure changed, and the README if behaviour changed.
   - Then offer a commit.

## Audit log
A staff-managed resource belongs in the project's Activity page: `include Audited` in the model, add its class to `AuditEvent::TYPES` (with a label) and to the `audit_events_auditable_type_check` constraint in `create_audit_events` (a rewrite of that migration, then rebuild the databases), and cover the logged event in its request spec. Secret columns go in `Audited::SECRETS`; noise columns in `Audited::IGNORED`.

# This file is auto-generated from the current state of the database. Instead
# of editing this file, please use the migrations feature of Active Record to
# incrementally modify your database, and then regenerate this schema definition.
#
# This file is the source Rails uses to define your schema when running `bin/rails
# db:schema:load`. When creating a new database, `bin/rails db:schema:load` tends to
# be faster and is potentially less error prone than running all of your
# migrations from scratch. Old migrations may fail to apply correctly if those
# migrations use external dependencies or application code.
#
# It's strongly recommended that you check this file into your version control system.

ActiveRecord::Schema[8.1].define(version: 2026_11_11_130900) do
  # These are extensions that must be enabled in order to support this database
  enable_extension "pg_catalog.plpgsql"
  enable_extension "pg_trgm"

  create_table "action_text_rich_texts", force: :cascade do |t|
    t.string "name", null: false
    t.text "body"
    t.string "record_type", null: false
    t.bigint "record_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["record_type", "record_id", "name"], name: "index_action_text_rich_texts_uniqueness", unique: true
  end

  create_table "active_storage_attachments", force: :cascade do |t|
    t.string "name", null: false
    t.string "record_type", null: false
    t.bigint "record_id", null: false
    t.bigint "blob_id", null: false
    t.datetime "created_at", null: false
    t.index ["blob_id"], name: "index_active_storage_attachments_on_blob_id"
    t.index ["record_type", "record_id", "name", "blob_id"], name: "index_active_storage_attachments_uniqueness", unique: true
  end

  create_table "active_storage_blobs", force: :cascade do |t|
    t.string "key", null: false
    t.string "filename", null: false
    t.string "content_type"
    t.text "metadata"
    t.string "service_name", null: false
    t.bigint "byte_size", null: false
    t.string "checksum"
    t.datetime "created_at", null: false
    t.index ["key"], name: "index_active_storage_blobs_on_key", unique: true
  end

  create_table "active_storage_variant_records", force: :cascade do |t|
    t.bigint "blob_id", null: false
    t.string "variation_digest", null: false
    t.index ["blob_id", "variation_digest"], name: "index_active_storage_variant_records_uniqueness", unique: true
  end

  create_table "article_feedbacks", force: :cascade do |t|
    t.bigint "article_id", null: false
    t.string "visitor_token", null: false
    t.string "reaction", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["article_id", "visitor_token"], name: "index_article_feedbacks_on_article_id_and_visitor_token", unique: true
    t.check_constraint "reaction::text = ANY (ARRAY['sad'::character varying, 'neutral'::character varying, 'happy'::character varying]::text[])", name: "article_feedbacks_reaction_check"
  end

  create_table "article_page_rules", force: :cascade do |t|
    t.bigint "article_id", null: false
    t.string "path_pattern", null: false
    t.string "like_pattern", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["article_id", "path_pattern"], name: "index_article_page_rules_on_article_id_and_path_pattern", unique: true
  end

  create_table "articles", force: :cascade do |t|
    t.bigint "project_id", null: false
    t.bigint "collection_id"
    t.bigint "author_id", null: false
    t.string "title", null: false
    t.string "slug", null: false
    t.text "summary"
    t.text "body_plain", default: "", null: false
    t.string "status", default: "draft", null: false
    t.datetime "published_at"
    t.integer "position", default: 0, null: false
    t.virtual "search_vector", type: :tsvector, as: "((setweight(to_tsvector('english'::regconfig, (COALESCE(title, ''::character varying))::text), 'A'::\"char\") || setweight(to_tsvector('english'::regconfig, COALESCE(summary, ''::text)), 'B'::\"char\")) || setweight(to_tsvector('english'::regconfig, COALESCE(body_plain, ''::text)), 'C'::\"char\"))", stored: true
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["author_id"], name: "index_articles_on_author_id"
    t.index ["collection_id"], name: "index_articles_on_collection_id"
    t.index ["project_id", "slug"], name: "index_articles_on_project_id_and_slug", unique: true
    t.index ["project_id", "status", "position"], name: "index_articles_on_project_id_and_status_and_position"
    t.index ["search_vector"], name: "index_articles_on_search_vector", using: :gin
    t.index ["title"], name: "index_articles_on_title", opclass: :gin_trgm_ops, using: :gin
    t.check_constraint "status::text = ANY (ARRAY['draft'::character varying, 'published'::character varying, 'archived'::character varying]::text[])", name: "articles_status_check"
  end

  create_table "collections", force: :cascade do |t|
    t.bigint "project_id", null: false
    t.string "name", null: false
    t.string "slug", null: false
    t.text "description"
    t.string "icon"
    t.integer "position", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["project_id", "position"], name: "index_collections_on_project_id_and_position"
    t.index ["project_id", "slug"], name: "index_collections_on_project_id_and_slug", unique: true
  end

  create_table "contact_requests", force: :cascade do |t|
    t.bigint "project_id", null: false
    t.bigint "conversation_id"
    t.string "name", null: false
    t.string "email", null: false
    t.text "message", null: false
    t.string "page_url"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["conversation_id"], name: "index_contact_requests_on_conversation_id"
    t.index ["project_id", "created_at"], name: "index_contact_requests_on_project_id_and_created_at"
  end

  create_table "conversations", force: :cascade do |t|
    t.bigint "project_id", null: false
    t.string "visitor_token", null: false
    t.string "external_user_id"
    t.boolean "identity_verified", default: false, null: false
    t.string "user_name"
    t.string "user_email"
    t.string "page_url"
    t.datetime "resolved_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["project_id", "visitor_token"], name: "index_conversations_on_project_id_and_visitor_token", unique: true
  end

  create_table "messages", force: :cascade do |t|
    t.bigint "conversation_id", null: false
    t.string "role", null: false
    t.text "body", null: false
    t.bigint "article_ids", default: [], null: false, array: true
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["conversation_id"], name: "index_messages_on_conversation_id"
    t.check_constraint "role::text = ANY (ARRAY['visitor'::character varying, 'bot'::character varying]::text[])", name: "messages_role_check"
  end

  create_table "projects", force: :cascade do |t|
    t.string "name", null: false
    t.string "slug", null: false
    t.text "description"
    t.string "brand_color", default: "#2563eb", null: false
    t.string "support_email"
    t.string "widget_key", null: false
    t.string "identity_secret", null: false
    t.string "allowed_origins", default: [], null: false, array: true
    t.boolean "published", default: false, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["slug"], name: "index_projects_on_slug", unique: true
    t.index ["widget_key"], name: "index_projects_on_widget_key", unique: true
  end

  create_table "search_queries", force: :cascade do |t|
    t.bigint "project_id", null: false
    t.bigint "clicked_article_id"
    t.string "source", null: false
    t.string "query", null: false
    t.integer "results_count", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["clicked_article_id"], name: "index_search_queries_on_clicked_article_id"
    t.index ["project_id", "created_at"], name: "index_search_queries_on_project_id_and_created_at"
    t.check_constraint "source::text = ANY (ARRAY['site'::character varying, 'widget'::character varying]::text[])", name: "search_queries_source_check"
  end

  create_table "sessions", force: :cascade do |t|
    t.bigint "user_id", null: false
    t.string "ip_address"
    t.string "user_agent"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["user_id"], name: "index_sessions_on_user_id"
  end

  create_table "users", force: :cascade do |t|
    t.string "name", null: false
    t.string "email_address", null: false
    t.string "role", default: "editor", null: false
    t.string "password_digest", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["email_address"], name: "index_users_on_email_address", unique: true
  end

  add_foreign_key "active_storage_attachments", "active_storage_blobs", column: "blob_id"
  add_foreign_key "active_storage_variant_records", "active_storage_blobs", column: "blob_id"
  add_foreign_key "article_feedbacks", "articles", on_delete: :cascade
  add_foreign_key "article_page_rules", "articles", on_delete: :cascade
  add_foreign_key "articles", "collections", on_delete: :nullify
  add_foreign_key "articles", "projects"
  add_foreign_key "articles", "users", column: "author_id"
  add_foreign_key "collections", "projects"
  add_foreign_key "contact_requests", "conversations", on_delete: :nullify
  add_foreign_key "contact_requests", "projects"
  add_foreign_key "conversations", "projects"
  add_foreign_key "messages", "conversations", on_delete: :cascade
  add_foreign_key "search_queries", "articles", column: "clicked_article_id", on_delete: :nullify
  add_foreign_key "search_queries", "projects"
  add_foreign_key "sessions", "users"
end

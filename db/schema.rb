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

ActiveRecord::Schema[8.1].define(version: 2026_11_11_133300) do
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

  create_table "ai_agents", force: :cascade do |t|
    t.bigint "project_id", null: false
    t.boolean "enabled", default: false, null: false
    t.string "name", null: false
    t.string "endpoint_url", null: false
    t.string "model", null: false
    t.string "api_key"
    t.string "tone", default: "friendly", null: false
    t.text "guidance", default: "", null: false
    t.boolean "use_articles", default: true, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["project_id"], name: "index_ai_agents_on_project_id", unique: true
    t.check_constraint "tone::text = ANY (ARRAY['friendly'::character varying, 'neutral'::character varying, 'professional'::character varying]::text[])", name: "ai_agents_tone_check"
  end

  create_table "article_feedbacks", force: :cascade do |t|
    t.bigint "article_id", null: false
    t.string "visitor_token", null: false
    t.string "reaction", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["article_id", "visitor_token"], name: "index_article_feedbacks_on_article_id_and_visitor_token", unique: true
    t.check_constraint "reaction::text = ANY (ARRAY['sad'::character varying::text, 'neutral'::character varying::text, 'happy'::character varying::text])", name: "article_feedbacks_reaction_check"
  end

  create_table "article_roles", force: :cascade do |t|
    t.bigint "article_id", null: false
    t.bigint "role_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["article_id", "role_id"], name: "index_article_roles_on_article_id_and_role_id", unique: true
    t.index ["role_id"], name: "index_article_roles_on_role_id"
  end

  create_table "articles", force: :cascade do |t|
    t.bigint "project_id", null: false
    t.bigint "collection_id"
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
    t.string "audience", default: "everyone", null: false
    t.index ["collection_id"], name: "index_articles_on_collection_id"
    t.index ["project_id", "slug"], name: "index_articles_on_project_id_and_slug", unique: true
    t.index ["project_id", "status", "position"], name: "index_articles_on_project_id_and_status_and_position"
    t.index ["search_vector"], name: "index_articles_on_search_vector", using: :gin
    t.index ["title"], name: "index_articles_on_title", opclass: :gin_trgm_ops, using: :gin
    t.check_constraint "audience::text = ANY (ARRAY['everyone'::character varying, 'restricted'::character varying]::text[])", name: "articles_audience_check"
    t.check_constraint "status::text = ANY (ARRAY['draft'::character varying::text, 'published'::character varying::text, 'archived'::character varying::text])", name: "articles_status_check"
  end

  create_table "audit_events", force: :cascade do |t|
    t.bigint "project_id", null: false
    t.string "auditable_type", null: false
    t.bigint "auditable_id", null: false
    t.string "auditable_label", null: false
    t.string "action", null: false
    t.jsonb "changeset", default: {}, null: false
    t.string "actor_name", null: false
    t.string "actor_email"
    t.string "source", null: false
    t.datetime "created_at", null: false
    t.index ["auditable_type", "auditable_id"], name: "index_audit_events_on_auditable_type_and_auditable_id"
    t.index ["project_id", "created_at"], name: "index_audit_events_on_project_id_and_created_at"
    t.check_constraint "action::text = ANY (ARRAY['created'::character varying, 'updated'::character varying, 'deleted'::character varying]::text[])", name: "audit_events_action_check"
    t.check_constraint "auditable_type::text = ANY (ARRAY['Article'::character varying, 'Collection'::character varying, 'Popup'::character varying, 'NpsSurvey'::character varying, 'EmailCampaign'::character varying, 'Contact'::character varying, 'SavedReply'::character varying, 'Role'::character varying, 'AiAgent'::character varying, 'KnowledgeSource'::character varying, 'DataConnector'::character varying, 'DataQuery'::character varying, 'Ticket'::character varying, 'Project'::character varying]::text[])", name: "audit_events_auditable_type_check"
    t.check_constraint "source::text = ANY (ARRAY['staff'::character varying, 'api'::character varying]::text[])", name: "audit_events_source_check"
  end

  create_table "chat_messages", force: :cascade do |t|
    t.bigint "chat_id", null: false
    t.string "author", null: false
    t.bigint "teammate_id"
    t.text "body", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["chat_id", "created_at"], name: "index_chat_messages_on_chat_id_and_created_at"
    t.index ["teammate_id"], name: "index_chat_messages_on_teammate_id"
    t.check_constraint "author::text = ANY (ARRAY['visitor'::character varying, 'teammate'::character varying, 'note'::character varying, 'event'::character varying]::text[])", name: "chat_messages_author_check"
    t.check_constraint "char_length(body) >= 1 AND char_length(body) <= 5000", name: "chat_messages_body_length"
  end

  create_table "chats", force: :cascade do |t|
    t.bigint "project_id", null: false
    t.string "viewer", null: false
    t.string "visitor_token", null: false
    t.bigint "contact_id"
    t.string "external_user_id"
    t.boolean "identity_verified", default: false, null: false
    t.string "name"
    t.string "email"
    t.string "page_url"
    t.string "status", default: "open", null: false
    t.bigint "assignee_id"
    t.boolean "priority", default: false, null: false
    t.string "preview", default: "", null: false
    t.datetime "last_message_at", null: false
    t.datetime "last_visitor_message_at"
    t.datetime "last_agent_message_at"
    t.datetime "agent_last_read_at"
    t.datetime "visitor_last_read_at"
    t.datetime "closed_at"
    t.string "closed_by"
    t.integer "rating"
    t.datetime "rated_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["assignee_id"], name: "index_chats_on_assignee_id"
    t.index ["contact_id"], name: "index_chats_on_contact_id"
    t.index ["project_id", "viewer", "created_at"], name: "index_chats_on_project_id_and_viewer_and_created_at"
    t.index ["project_id", "viewer"], name: "index_chats_one_open_per_viewer", unique: true, where: "((status)::text = 'open'::text)"
    t.index ["status", "last_message_at"], name: "index_chats_on_status_and_last_message_at"
    t.check_constraint "(status::text = 'closed'::text) = (closed_at IS NOT NULL) AND (status::text = 'closed'::text) = (closed_by IS NOT NULL)", name: "chats_closed_check"
    t.check_constraint "char_length(name::text) <= 120 AND char_length(email::text) <= 255 AND char_length(preview::text) <= 160", name: "chats_text_length"
    t.check_constraint "closed_by::text = ANY (ARRAY['visitor'::character varying, 'teammate'::character varying]::text[])", name: "chats_closed_by_check"
    t.check_constraint "rating IS NULL OR rating >= 1 AND rating <= 3 AND rated_at IS NOT NULL", name: "chats_rating_check"
    t.check_constraint "status::text = ANY (ARRAY['open'::character varying, 'closed'::character varying]::text[])", name: "chats_status_check"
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

  create_table "contacts", force: :cascade do |t|
    t.bigint "project_id", null: false
    t.string "external_id", null: false
    t.string "email"
    t.string "name"
    t.string "role_keys", default: [], null: false, array: true
    t.datetime "first_seen_at"
    t.datetime "last_seen_at"
    t.datetime "unsubscribed_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["project_id", "external_id"], name: "index_contacts_on_project_id_and_external_id", unique: true
    t.index ["project_id", "last_seen_at"], name: "index_contacts_on_project_id_and_last_seen_at"
    t.index ["role_keys"], name: "index_contacts_on_role_keys", using: :gin
    t.check_constraint "char_length(email::text) <= 255 AND email::text ~ '^[^@[:space:]]+@[^@[:space:]]+$'::text", name: "contacts_email_format"
    t.check_constraint "char_length(external_id::text) >= 1 AND char_length(external_id::text) <= 255", name: "contacts_external_id_length"
    t.check_constraint "char_length(name::text) <= 120", name: "contacts_name_length"
  end

  create_table "conversations", force: :cascade do |t|
    t.bigint "project_id", null: false
    t.string "viewer", null: false
    t.string "external_user_id"
    t.boolean "identity_verified", default: false, null: false
    t.string "user_name"
    t.string "user_email"
    t.string "page_url"
    t.datetime "resolved_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["project_id", "viewer"], name: "index_conversations_on_project_id_and_viewer", unique: true
  end

  create_table "data_connectors", force: :cascade do |t|
    t.bigint "project_id", null: false
    t.string "name", null: false
    t.string "kind", null: false
    t.string "connection_url", null: false
    t.string "signing_secret"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["project_id"], name: "index_data_connectors_on_project_id"
    t.check_constraint "kind::text = ANY (ARRAY['postgres'::character varying, 'api'::character varying]::text[])", name: "data_connectors_kind_check"
  end

  create_table "data_queries", force: :cascade do |t|
    t.bigint "data_connector_id", null: false
    t.bigint "project_id", null: false
    t.string "name", null: false
    t.text "description", null: false
    t.text "statement", null: false
    t.boolean "enabled", default: true, null: false
    t.integer "position", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["data_connector_id"], name: "index_data_queries_on_data_connector_id"
    t.index ["project_id", "enabled"], name: "index_data_queries_on_project_id_and_enabled"
  end

  create_table "email_campaign_roles", force: :cascade do |t|
    t.bigint "email_campaign_id", null: false
    t.bigint "role_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["email_campaign_id", "role_id"], name: "index_email_campaign_roles_on_email_campaign_id_and_role_id", unique: true
    t.index ["role_id"], name: "index_email_campaign_roles_on_role_id"
  end

  create_table "email_campaigns", force: :cascade do |t|
    t.bigint "project_id", null: false
    t.string "name", null: false
    t.string "subject", null: false
    t.string "preheader"
    t.string "from_name"
    t.string "reply_to"
    t.string "template", default: "branded", null: false
    t.string "audience", default: "everyone", null: false
    t.string "status", default: "draft", null: false
    t.datetime "scheduled_at"
    t.datetime "sent_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["project_id"], name: "index_email_campaigns_on_project_id"
    t.check_constraint "(status::text = 'scheduled'::text) = (scheduled_at IS NOT NULL)", name: "email_campaigns_schedule_check"
    t.check_constraint "(status::text = 'sent'::text) = (sent_at IS NOT NULL)", name: "email_campaigns_sent_check"
    t.check_constraint "audience::text = ANY (ARRAY['everyone'::character varying, 'restricted'::character varying]::text[])", name: "email_campaigns_audience_check"
    t.check_constraint "char_length(name::text) >= 1 AND char_length(name::text) <= 80", name: "email_campaigns_name_length"
    t.check_constraint "char_length(preheader::text) <= 150 AND char_length(from_name::text) <= 80 AND char_length(reply_to::text) <= 255", name: "email_campaigns_text_length"
    t.check_constraint "char_length(subject::text) >= 1 AND char_length(subject::text) <= 150", name: "email_campaigns_subject_length"
    t.check_constraint "status::text = ANY (ARRAY['draft'::character varying, 'scheduled'::character varying, 'sending'::character varying, 'sent'::character varying]::text[])", name: "email_campaigns_status_check"
    t.check_constraint "template::text = ANY (ARRAY['branded'::character varying, 'plain'::character varying]::text[])", name: "email_campaigns_template_check"
  end

  create_table "email_deliveries", force: :cascade do |t|
    t.bigint "email_campaign_id", null: false
    t.bigint "contact_id"
    t.string "email", null: false
    t.string "name"
    t.string "token", null: false
    t.string "status", default: "pending", null: false
    t.string "error"
    t.datetime "sent_at"
    t.datetime "opened_at"
    t.datetime "clicked_at"
    t.datetime "unsubscribed_at"
    t.integer "opens_count", default: 0, null: false
    t.integer "clicks_count", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["contact_id"], name: "index_email_deliveries_on_contact_id"
    t.index ["email_campaign_id", "contact_id"], name: "index_email_deliveries_on_email_campaign_id_and_contact_id", unique: true
    t.index ["email_campaign_id", "status"], name: "index_email_deliveries_on_email_campaign_id_and_status"
    t.index ["token"], name: "index_email_deliveries_on_token", unique: true
    t.check_constraint "opens_count >= 0 AND clicks_count >= 0", name: "email_deliveries_counts_check"
    t.check_constraint "status::text = ANY (ARRAY['pending'::character varying, 'sent'::character varying, 'failed'::character varying]::text[])", name: "email_deliveries_status_check"
  end

  create_table "knowledge_chunks", force: :cascade do |t|
    t.bigint "knowledge_source_id", null: false
    t.bigint "project_id", null: false
    t.string "path", null: false
    t.string "heading", null: false
    t.text "content", null: false
    t.integer "position", null: false
    t.virtual "search_vector", type: :tsvector, as: "(setweight(to_tsvector('english'::regconfig, (COALESCE(heading, ''::character varying))::text), 'A'::\"char\") || setweight(to_tsvector('english'::regconfig, COALESCE(content, ''::text)), 'C'::\"char\"))", stored: true
    t.datetime "created_at", null: false
    t.index ["knowledge_source_id"], name: "index_knowledge_chunks_on_knowledge_source_id"
    t.index ["project_id"], name: "index_knowledge_chunks_on_project_id"
    t.index ["search_vector"], name: "index_knowledge_chunks_on_search_vector", using: :gin
  end

  create_table "knowledge_sources", force: :cascade do |t|
    t.bigint "project_id", null: false
    t.string "name", null: false
    t.string "repository", null: false
    t.string "branch", default: "main", null: false
    t.string "paths", default: ["README.md", "docs/**"], null: false, array: true
    t.string "access_token"
    t.string "status", default: "pending", null: false
    t.datetime "last_synced_at"
    t.text "last_error"
    t.integer "chunks_count", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["project_id", "repository", "branch"], name: "idx_on_project_id_repository_branch_27294f3f6c", unique: true
    t.index ["project_id"], name: "index_knowledge_sources_on_project_id"
    t.check_constraint "status::text = ANY (ARRAY['pending'::character varying, 'syncing'::character varying, 'ready'::character varying, 'failed'::character varying]::text[])", name: "knowledge_sources_status_check"
  end

  create_table "messages", force: :cascade do |t|
    t.bigint "conversation_id", null: false
    t.string "role", null: false
    t.text "body", default: "", null: false
    t.bigint "article_ids", default: [], null: false, array: true
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "status", default: "done", null: false
    t.jsonb "sources", default: {}, null: false
    t.index ["conversation_id"], name: "index_messages_on_conversation_id"
    t.check_constraint "role::text = ANY (ARRAY['visitor'::character varying, 'bot'::character varying, 'ai'::character varying]::text[])", name: "messages_role_check"
    t.check_constraint "status::text = ANY (ARRAY['pending'::character varying, 'streaming'::character varying, 'done'::character varying, 'failed'::character varying]::text[])", name: "messages_status_check"
  end

  create_table "nps_responses", force: :cascade do |t|
    t.bigint "nps_survey_id", null: false
    t.string "viewer", null: false
    t.integer "score", null: false
    t.text "comment"
    t.string "external_user_id"
    t.string "user_name"
    t.string "user_email"
    t.string "page_url"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["nps_survey_id", "created_at"], name: "index_nps_responses_on_nps_survey_id_and_created_at"
    t.index ["nps_survey_id", "viewer"], name: "index_nps_responses_on_nps_survey_id_and_viewer", unique: true
    t.check_constraint "char_length(comment) <= 2000", name: "nps_responses_comment_length"
    t.check_constraint "score >= 0 AND score <= 10", name: "nps_responses_score_check"
  end

  create_table "nps_survey_roles", force: :cascade do |t|
    t.bigint "nps_survey_id", null: false
    t.bigint "role_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["nps_survey_id", "role_id"], name: "index_nps_survey_roles_on_nps_survey_id_and_role_id", unique: true
    t.index ["role_id"], name: "index_nps_survey_roles_on_role_id"
  end

  create_table "nps_survey_views", force: :cascade do |t|
    t.bigint "nps_survey_id", null: false
    t.string "viewer", null: false
    t.integer "views_count", default: 0, null: false
    t.datetime "last_viewed_at", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["nps_survey_id", "viewer"], name: "index_nps_survey_views_on_nps_survey_id_and_viewer", unique: true
    t.check_constraint "views_count >= 0", name: "nps_survey_views_views_count_check"
  end

  create_table "nps_surveys", force: :cascade do |t|
    t.bigint "project_id", null: false
    t.string "name", null: false
    t.string "question", null: false
    t.string "low_label"
    t.string "high_label"
    t.string "detractor_follow_up"
    t.string "passive_follow_up"
    t.string "promoter_follow_up"
    t.string "thank_you_message"
    t.string "audience", default: "everyone", null: false
    t.string "frequency", default: "once", null: false
    t.integer "max_views"
    t.datetime "starts_at"
    t.datetime "ends_at"
    t.boolean "active", default: false, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["project_id"], name: "index_nps_surveys_on_project_id"
    t.check_constraint "(frequency::text = 'limited'::text) = (max_views IS NOT NULL) AND (max_views IS NULL OR max_views >= 2 AND max_views <= 50)", name: "nps_surveys_max_views_check"
    t.check_constraint "audience::text = ANY (ARRAY['everyone'::character varying, 'restricted'::character varying]::text[])", name: "nps_surveys_audience_check"
    t.check_constraint "char_length(detractor_follow_up::text) <= 160 AND char_length(passive_follow_up::text) <= 160 AND char_length(promoter_follow_up::text) <= 160 AND char_length(thank_you_message::text) <= 160", name: "nps_surveys_text_length"
    t.check_constraint "char_length(low_label::text) <= 40 AND char_length(high_label::text) <= 40", name: "nps_surveys_label_length"
    t.check_constraint "char_length(name::text) >= 1 AND char_length(name::text) <= 80", name: "nps_surveys_name_length"
    t.check_constraint "char_length(question::text) >= 1 AND char_length(question::text) <= 160", name: "nps_surveys_question_length"
    t.check_constraint "frequency::text = ANY (ARRAY['once'::character varying, 'limited'::character varying, 'always'::character varying]::text[])", name: "nps_surveys_frequency_check"
    t.check_constraint "starts_at IS NULL OR ends_at IS NULL OR ends_at > starts_at", name: "nps_surveys_schedule_check"
  end

  create_table "popup_roles", force: :cascade do |t|
    t.bigint "popup_id", null: false
    t.bigint "role_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["popup_id", "role_id"], name: "index_popup_roles_on_popup_id_and_role_id", unique: true
    t.index ["role_id"], name: "index_popup_roles_on_role_id"
  end

  create_table "popup_views", force: :cascade do |t|
    t.bigint "popup_id", null: false
    t.string "viewer", null: false
    t.integer "views_count", default: 0, null: false
    t.datetime "last_viewed_at", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["popup_id", "viewer"], name: "index_popup_views_on_popup_id_and_viewer", unique: true
    t.check_constraint "views_count >= 0", name: "popup_views_views_count_check"
  end

  create_table "popups", force: :cascade do |t|
    t.bigint "project_id", null: false
    t.string "title", null: false
    t.string "footer_text"
    t.string "link_label"
    t.string "link_url"
    t.string "audience", default: "everyone", null: false
    t.string "frequency", default: "once", null: false
    t.integer "max_views"
    t.datetime "starts_at"
    t.datetime "ends_at"
    t.boolean "active", default: false, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["project_id"], name: "index_popups_on_project_id"
    t.check_constraint "(frequency::text = 'limited'::text) = (max_views IS NOT NULL) AND (max_views IS NULL OR max_views >= 2 AND max_views <= 50)", name: "popups_max_views_check"
    t.check_constraint "audience::text = ANY (ARRAY['everyone'::character varying, 'restricted'::character varying]::text[])", name: "popups_audience_check"
    t.check_constraint "char_length(footer_text::text) <= 160", name: "popups_footer_text_length"
    t.check_constraint "char_length(link_label::text) <= 40", name: "popups_link_label_length"
    t.check_constraint "char_length(link_url::text) <= 2000", name: "popups_link_url_length"
    t.check_constraint "char_length(title::text) >= 1 AND char_length(title::text) <= 80", name: "popups_title_length"
    t.check_constraint "frequency::text = ANY (ARRAY['once'::character varying, 'limited'::character varying, 'always'::character varying]::text[])", name: "popups_frequency_check"
    t.check_constraint "link_url::text ~* '^https?://[^[:space:]/]+[^[:space:]]*$'::text", name: "popups_link_url_format"
    t.check_constraint "starts_at IS NULL OR ends_at IS NULL OR ends_at > starts_at", name: "popups_schedule_check"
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
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "widget_tabs", default: ["home", "ask", "articles", "support"], null: false, array: true
    t.boolean "enabled", default: true, null: false
    t.string "api_key", null: false
    t.datetime "api_key_last_used_at"
    t.boolean "require_verified_identity", default: false, null: false
    t.index ["api_key"], name: "index_projects_on_api_key", unique: true
    t.index ["slug"], name: "index_projects_on_slug", unique: true
    t.index ["widget_key"], name: "index_projects_on_widget_key", unique: true
    t.check_constraint "cardinality(widget_tabs) > 0 AND widget_tabs <@ ARRAY['home'::character varying, 'ask'::character varying, 'articles'::character varying, 'support'::character varying]", name: "projects_widget_tabs_check"
  end

  create_table "roles", force: :cascade do |t|
    t.bigint "project_id", null: false
    t.string "name", null: false
    t.string "key", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index "project_id, lower((name)::text)", name: "index_roles_on_project_id_and_lower_name", unique: true
    t.index ["project_id", "key"], name: "index_roles_on_project_id_and_key", unique: true
  end

  create_table "saved_replies", force: :cascade do |t|
    t.bigint "project_id", null: false
    t.string "title", null: false
    t.text "body", null: false
    t.integer "position", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index "project_id, lower((title)::text)", name: "index_saved_replies_on_project_id_and_lower_title", unique: true
    t.index ["project_id", "position"], name: "index_saved_replies_on_project_id_and_position"
    t.check_constraint "char_length(body) >= 1 AND char_length(body) <= 2000", name: "saved_replies_body_length"
    t.check_constraint "char_length(title::text) >= 1 AND char_length(title::text) <= 80", name: "saved_replies_title_length"
  end

  create_table "search_queries", force: :cascade do |t|
    t.bigint "project_id", null: false
    t.string "query", null: false
    t.integer "results_count", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["project_id", "created_at"], name: "index_search_queries_on_project_id_and_created_at"
  end

  create_table "teammates", force: :cascade do |t|
    t.string "name", null: false
    t.string "email", null: false
    t.boolean "away", default: false, null: false
    t.datetime "last_active_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["email"], name: "index_teammates_on_email", unique: true
    t.check_constraint "char_length(name::text) >= 1 AND char_length(name::text) <= 80", name: "teammates_name_length"
    t.check_constraint "email::text ~ '^[^@[:space:]]+@[^@[:space:]]+$'::text", name: "teammates_email_format"
  end

  create_table "tickets", force: :cascade do |t|
    t.bigint "project_id", null: false
    t.bigint "chat_id", null: false
    t.bigint "teammate_id"
    t.string "work_item_type", null: false
    t.string "title", null: false
    t.text "description", null: false
    t.integer "priority", default: 2, null: false
    t.string "tags", default: [], null: false, array: true
    t.boolean "ai_drafted", default: false, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["chat_id"], name: "index_tickets_on_chat_id"
    t.index ["project_id", "created_at"], name: "index_tickets_on_project_id_and_created_at"
    t.index ["teammate_id"], name: "index_tickets_on_teammate_id"
    t.check_constraint "char_length(title::text) <= 255 AND char_length(description) <= 10000 AND cardinality(tags) <= 10", name: "tickets_text_length"
    t.check_constraint "priority >= 1 AND priority <= 4", name: "tickets_priority_check"
    t.check_constraint "work_item_type::text = ANY (ARRAY['bug'::character varying, 'task'::character varying, 'user_story'::character varying, 'issue'::character varying]::text[])", name: "tickets_work_item_type_check"
  end

  add_foreign_key "active_storage_attachments", "active_storage_blobs", column: "blob_id"
  add_foreign_key "active_storage_variant_records", "active_storage_blobs", column: "blob_id"
  add_foreign_key "ai_agents", "projects"
  add_foreign_key "article_feedbacks", "articles", on_delete: :cascade
  add_foreign_key "article_roles", "articles", on_delete: :cascade
  add_foreign_key "article_roles", "roles", on_delete: :cascade
  add_foreign_key "articles", "collections", on_delete: :nullify
  add_foreign_key "articles", "projects"
  add_foreign_key "audit_events", "projects"
  add_foreign_key "chat_messages", "chats", on_delete: :cascade
  add_foreign_key "chat_messages", "teammates", on_delete: :nullify
  add_foreign_key "chats", "contacts", on_delete: :nullify
  add_foreign_key "chats", "projects"
  add_foreign_key "chats", "teammates", column: "assignee_id", on_delete: :nullify
  add_foreign_key "collections", "projects"
  add_foreign_key "contact_requests", "conversations", on_delete: :nullify
  add_foreign_key "contact_requests", "projects"
  add_foreign_key "contacts", "projects"
  add_foreign_key "conversations", "projects"
  add_foreign_key "data_connectors", "projects"
  add_foreign_key "data_queries", "data_connectors", on_delete: :cascade
  add_foreign_key "data_queries", "projects"
  add_foreign_key "email_campaign_roles", "email_campaigns", on_delete: :cascade
  add_foreign_key "email_campaign_roles", "roles", on_delete: :cascade
  add_foreign_key "email_campaigns", "projects"
  add_foreign_key "email_deliveries", "contacts", on_delete: :nullify
  add_foreign_key "email_deliveries", "email_campaigns", on_delete: :cascade
  add_foreign_key "knowledge_chunks", "knowledge_sources", on_delete: :cascade
  add_foreign_key "knowledge_chunks", "projects"
  add_foreign_key "knowledge_sources", "projects"
  add_foreign_key "messages", "conversations", on_delete: :cascade
  add_foreign_key "nps_responses", "nps_surveys", on_delete: :cascade
  add_foreign_key "nps_survey_roles", "nps_surveys", on_delete: :cascade
  add_foreign_key "nps_survey_roles", "roles", on_delete: :cascade
  add_foreign_key "nps_survey_views", "nps_surveys", on_delete: :cascade
  add_foreign_key "nps_surveys", "projects"
  add_foreign_key "popup_roles", "popups", on_delete: :cascade
  add_foreign_key "popup_roles", "roles", on_delete: :cascade
  add_foreign_key "popup_views", "popups", on_delete: :cascade
  add_foreign_key "popups", "projects"
  add_foreign_key "roles", "projects"
  add_foreign_key "saved_replies", "projects"
  add_foreign_key "search_queries", "projects"
  add_foreign_key "tickets", "chats"
  add_foreign_key "tickets", "projects"
  add_foreign_key "tickets", "teammates", on_delete: :nullify
end

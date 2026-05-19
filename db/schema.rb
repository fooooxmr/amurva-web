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

ActiveRecord::Schema[8.1].define(version: 2026_05_20_030000) do
  # These are extensions that must be enabled in order to support this database
  enable_extension "pg_catalog.plpgsql"

  create_table "admin_users", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.string "email", default: "", null: false
    t.string "encrypted_password", default: "", null: false
    t.datetime "remember_created_at"
    t.datetime "reset_password_sent_at"
    t.string "reset_password_token"
    t.datetime "updated_at", null: false
    t.index ["email"], name: "index_admin_users_on_email", unique: true
    t.index ["reset_password_token"], name: "index_admin_users_on_reset_password_token", unique: true
  end

  create_table "content_reports", primary_key: "public_id", id: :string, force: :cascade do |t|
    t.string "category", null: false
    t.string "contact_email"
    t.datetime "created_at", null: false
    t.text "description", null: false
    t.boolean "good_faith", default: false, null: false
    t.datetime "incident_at"
    t.string "reporter_country"
    t.string "reporter_ip_hash"
    t.text "resolution_note"
    t.datetime "resolved_at"
    t.string "status", default: "received", null: false
    t.string "target_locator"
    t.datetime "updated_at", null: false
    t.index ["category"], name: "index_content_reports_on_category"
    t.index ["created_at"], name: "index_content_reports_on_created_at"
    t.index ["reporter_ip_hash"], name: "index_content_reports_on_reporter_ip_hash"
    t.index ["status"], name: "index_content_reports_on_status"
  end

  create_table "conversations", id: :string, force: :cascade do |t|
    t.datetime "created_at", null: false
    t.string "end_reason"
    t.datetime "ended_at"
    t.boolean "flagged", default: false, null: false
    t.string "mood", null: false
    t.string "peer_a_anon_id", null: false
    t.string "peer_b_anon_id", null: false
    t.boolean "persistent", default: false, null: false
    t.string "reveal_state", default: "anon", null: false
    t.integer "self_destruct_seconds"
    t.datetime "started_at"
    t.datetime "updated_at", null: false
    t.index ["peer_a_anon_id"], name: "index_conversations_on_peer_a_anon_id"
    t.index ["peer_b_anon_id"], name: "index_conversations_on_peer_b_anon_id"
    t.index ["persistent"], name: "index_conversations_on_persistent", where: "(persistent = true)"
  end

  create_table "dsr_requests", primary_key: "public_id", id: :string, force: :cascade do |t|
    t.string "anon_id"
    t.string "contact_email", null: false
    t.datetime "created_at", null: false
    t.datetime "deadline_at", null: false
    t.text "description", null: false
    t.string "jurisdiction", null: false
    t.string "request_type", null: false
    t.string "requester_country"
    t.string "requester_ip_hash"
    t.text "resolution_note"
    t.datetime "resolved_at"
    t.string "status", default: "received", null: false
    t.datetime "updated_at", null: false
    t.index ["created_at"], name: "index_dsr_requests_on_created_at"
    t.index ["deadline_at"], name: "index_dsr_requests_on_deadline_at"
    t.index ["requester_ip_hash"], name: "index_dsr_requests_on_requester_ip_hash"
    t.index ["status"], name: "index_dsr_requests_on_status"
  end

  create_table "favorites", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.datetime "last_message_at"
    t.string "peer_anon_id", null: false
    t.datetime "removed_at"
    t.integer "slot"
    t.datetime "updated_at", null: false
    t.string "user_anon_id", null: false
    t.index ["peer_anon_id"], name: "index_favorites_on_peer_anon_id"
    t.index ["user_anon_id", "peer_anon_id"], name: "index_favorites_on_pair_alive", unique: true, where: "(removed_at IS NULL)"
  end

  create_table "feedbacks", force: :cascade do |t|
    t.text "admin_note"
    t.datetime "admin_replied_at"
    t.string "admin_replied_by_id"
    t.text "admin_reply"
    t.string "author_anon_id"
    t.text "body", null: false
    t.datetime "created_at", null: false
    t.string "kind", null: false
    t.string "public_token"
    t.datetime "resolved_at"
    t.string "resolved_by_admin_id"
    t.string "status", default: "open", null: false
    t.datetime "updated_at", null: false
    t.index ["author_anon_id"], name: "index_feedbacks_on_author_anon_id"
    t.index ["created_at"], name: "index_feedbacks_on_created_at"
    t.index ["kind"], name: "index_feedbacks_on_kind"
    t.index ["public_token"], name: "index_feedbacks_on_public_token", unique: true
    t.index ["resolved_at"], name: "index_feedbacks_on_resolved_at"
    t.index ["status"], name: "index_feedbacks_on_status"
  end

  create_table "flagged_messages", force: :cascade do |t|
    t.text "body_ciphertext", null: false
    t.string "conversation_id", null: false
    t.datetime "created_at", null: false
    t.datetime "flagged_at"
    t.string "reason"
    t.string "sender_anon_id", null: false
    t.datetime "updated_at", null: false
    t.index ["conversation_id"], name: "index_flagged_messages_on_conversation_id"
    t.index ["sender_anon_id"], name: "index_flagged_messages_on_sender_anon_id"
  end

  create_table "message_reactions", id: :string, force: :cascade do |t|
    t.string "anon_id", limit: 26, null: false
    t.string "conversation_id", limit: 26, null: false
    t.datetime "created_at", null: false
    t.string "emoji", limit: 16, null: false
    t.string "mid", limit: 26, null: false
    t.datetime "updated_at", null: false
    t.index ["conversation_id"], name: "index_message_reactions_on_conversation_id"
    t.index ["mid", "anon_id", "emoji"], name: "idx_reactions_unique", unique: true
    t.index ["mid"], name: "index_message_reactions_on_mid"
  end

  create_table "moderation_actions", force: :cascade do |t|
    t.string "action", null: false
    t.string "actor_type", null: false
    t.datetime "created_at", null: false
    t.jsonb "metadata", default: {}, null: false
    t.text "reason"
    t.string "target_anon_id", null: false
    t.datetime "updated_at", null: false
    t.index ["target_anon_id"], name: "index_moderation_actions_on_target_anon_id"
  end

  create_table "peer_ratings", id: :string, force: :cascade do |t|
    t.string "conversation_id", limit: 26, null: false
    t.datetime "created_at", null: false
    t.string "rater_anon_id", limit: 26, null: false
    t.string "sentiment", limit: 16, null: false
    t.jsonb "tags", default: [], null: false
    t.string "target_anon_id", limit: 26, null: false
    t.datetime "updated_at", null: false
    t.index ["rater_anon_id", "target_anon_id", "conversation_id"], name: "idx_peer_ratings_unique", unique: true
    t.index ["tags"], name: "index_peer_ratings_on_tags", using: :gin
    t.index ["target_anon_id"], name: "index_peer_ratings_on_target_anon_id"
  end

  create_table "persistent_messages", id: :string, force: :cascade do |t|
    t.text "body_ciphertext", null: false
    t.string "conversation_id", limit: 26, null: false
    t.datetime "created_at", null: false
    t.datetime "deleted_at"
    t.datetime "edited_at"
    t.datetime "expires_at"
    t.jsonb "hidden_for", default: [], null: false
    t.string "kind", default: "text", null: false
    t.string "mid", limit: 26
    t.string "reply_to_mid", limit: 26
    t.text "reply_to_preview"
    t.string "reply_to_sender", limit: 26
    t.string "sender_anon_id", null: false
    t.index ["conversation_id", "created_at"], name: "index_persistent_messages_on_conversation_id_and_created_at"
    t.index ["expires_at"], name: "index_persistent_messages_on_expires_at", where: "(expires_at IS NOT NULL)"
    t.index ["mid"], name: "index_persistent_messages_on_mid", unique: true, where: "(mid IS NOT NULL)"
    t.index ["reply_to_mid"], name: "index_persistent_messages_on_reply_to_mid"
    t.index ["sender_anon_id"], name: "index_persistent_messages_on_sender_anon_id"
  end

  create_table "reports", force: :cascade do |t|
    t.string "action_taken"
    t.string "conversation_id", null: false
    t.datetime "created_at", null: false
    t.string "reason", null: false
    t.string "reporter_anon_id", null: false
    t.datetime "reviewed_at"
    t.string "status", default: "pending", null: false
    t.string "target_anon_id", null: false
    t.datetime "updated_at", null: false
    t.index ["conversation_id"], name: "index_reports_on_conversation_id"
    t.index ["reporter_anon_id"], name: "index_reports_on_reporter_anon_id"
    t.index ["status"], name: "index_reports_on_status"
    t.index ["target_anon_id"], name: "index_reports_on_target_anon_id"
  end

  create_table "users", force: :cascade do |t|
    t.integer "abuse_score", default: 0, null: false
    t.boolean "age_confirmed", default: false, null: false
    t.datetime "age_confirmed_at"
    t.string "anon_id", null: false
    t.datetime "banned_until"
    t.string "bio", limit: 280
    t.datetime "created_at", null: false
    t.string "fingerprint_hash"
    t.jsonb "interest_tags", default: [], null: false
    t.string "last_ip_hash", limit: 64
    t.datetime "last_seen_at"
    t.string "locale", default: "ru", null: false
    t.string "mood"
    t.string "nickname", null: false
    t.integer "nickname_seed", null: false
    t.jsonb "preferred_languages", default: ["ru"], null: false
    t.integer "reputation_score", default: 50, null: false
    t.datetime "updated_at", null: false
    t.index ["anon_id"], name: "index_users_on_anon_id", unique: true
    t.index ["last_ip_hash"], name: "index_users_on_last_ip_hash", where: "(last_ip_hash IS NOT NULL)"
    t.index ["last_seen_at"], name: "index_users_on_last_seen_at"
    t.index ["preferred_languages"], name: "index_users_on_preferred_languages", using: :gin
  end

  add_foreign_key "flagged_messages", "conversations"
  add_foreign_key "persistent_messages", "conversations"
  add_foreign_key "reports", "conversations"
end

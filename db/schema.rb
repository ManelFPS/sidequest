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

ActiveRecord::Schema[8.1].define(version: 2026_12_17_143955) do
  # These are extensions that must be enabled in order to support this database
  enable_extension "pg_catalog.plpgsql"

  create_table "activities", force: :cascade do |t|
    t.bigint "event_id", null: false
    t.string "title", null: false
    t.text "description"
    t.string "location"
    t.decimal "price", precision: 10, scale: 2
    t.text "reasoning"
    t.integer "source", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "category", default: "other", null: false
    t.string "google_place_id"
    t.string "booking_url"
    t.bigint "suggested_by_id"
    t.index ["event_id"], name: "index_activities_on_event_id"
    t.index ["suggested_by_id"], name: "index_activities_on_suggested_by_id"
  end

  create_table "ai_chats", force: :cascade do |t|
    t.bigint "event_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["event_id"], name: "index_ai_chats_on_event_id", unique: true
  end

  create_table "ai_messages", force: :cascade do |t|
    t.bigint "ai_chat_id", null: false
    t.string "role", null: false
    t.text "content", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.jsonb "suggestions", default: [], null: false
    t.index ["ai_chat_id"], name: "index_ai_messages_on_ai_chat_id"
  end

  create_table "availabilities", force: :cascade do |t|
    t.bigint "participant_id", null: false
    t.date "available_on", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["participant_id", "available_on"], name: "index_availabilities_on_participant_id_and_available_on", unique: true
    t.index ["participant_id"], name: "index_availabilities_on_participant_id"
  end

  create_table "events", force: :cascade do |t|
    t.bigint "group_id", null: false
    t.string "name", null: false
    t.text "description"
    t.integer "status", default: 0, null: false
    t.date "earliest_date", null: false
    t.date "latest_date", null: false
    t.datetime "scheduled_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.bigint "selected_activity_id"
    t.string "location"
    t.string "currency", default: "EUR", null: false
    t.index ["group_id"], name: "index_events_on_group_id"
    t.index ["selected_activity_id"], name: "index_events_on_selected_activity_id"
  end

  create_table "group_photos", force: :cascade do |t|
    t.bigint "group_id", null: false
    t.binary "data", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["group_id"], name: "index_group_photos_on_group_id", unique: true
  end

  create_table "groups", force: :cascade do |t|
    t.bigint "user_id", null: false
    t.string "name", null: false
    t.text "description"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "picture", default: "friends", null: false
    t.index ["user_id"], name: "index_groups_on_user_id"
  end

  create_table "participants", force: :cascade do |t|
    t.bigint "event_id", null: false
    t.bigint "user_id"
    t.string "name", null: false
    t.text "preferences"
    t.decimal "budget", precision: 10, scale: 2
    t.string "preferred_location"
    t.integer "access_version", default: 0, null: false
    t.datetime "access_revoked_at"
    t.datetime "submitted_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "token", null: false
    t.integer "rsvp"
    t.integer "rating"
    t.text "rating_comment"
    t.index ["event_id", "user_id"], name: "index_participants_on_event_id_and_user_id", unique: true
    t.index ["event_id"], name: "index_participants_on_event_id"
    t.index ["token"], name: "index_participants_on_token", unique: true
    t.index ["user_id"], name: "index_participants_on_user_id"
  end

  create_table "poll_choices", force: :cascade do |t|
    t.bigint "poll_response_id", null: false
    t.bigint "poll_option_id", null: false
    t.integer "rank", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["poll_option_id"], name: "index_poll_choices_on_poll_option_id"
    t.index ["poll_response_id", "poll_option_id"], name: "index_poll_choices_on_poll_response_id_and_poll_option_id", unique: true
    t.index ["poll_response_id"], name: "index_poll_choices_on_poll_response_id"
  end

  create_table "poll_options", force: :cascade do |t|
    t.bigint "poll_id", null: false
    t.bigint "activity_id"
    t.datetime "starts_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["activity_id"], name: "index_poll_options_on_activity_id"
    t.index ["poll_id", "activity_id"], name: "index_poll_options_on_poll_id_and_activity_id", unique: true
    t.index ["poll_id", "starts_at"], name: "index_poll_options_on_poll_id_and_starts_at", unique: true
    t.index ["poll_id"], name: "index_poll_options_on_poll_id"
  end

  create_table "poll_responses", force: :cascade do |t|
    t.bigint "poll_id", null: false
    t.bigint "participant_id", null: false
    t.boolean "none_of_the_above", default: false, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["participant_id"], name: "index_poll_responses_on_participant_id"
    t.index ["poll_id", "participant_id"], name: "index_poll_responses_on_poll_id_and_participant_id", unique: true
    t.index ["poll_id"], name: "index_poll_responses_on_poll_id"
  end

  create_table "polls", force: :cascade do |t|
    t.bigint "event_id", null: false
    t.string "question", null: false
    t.integer "kind", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["event_id"], name: "index_polls_on_event_id"
  end

  create_table "solid_cable_messages", force: :cascade do |t|
    t.binary "channel", null: false
    t.binary "payload", null: false
    t.datetime "created_at", null: false
    t.bigint "channel_hash", null: false
    t.index ["channel_hash"], name: "index_solid_cable_messages_on_channel_hash"
    t.index ["created_at"], name: "index_solid_cable_messages_on_created_at"
  end

  create_table "user_photos", force: :cascade do |t|
    t.bigint "user_id", null: false
    t.binary "data", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["user_id"], name: "index_user_photos_on_user_id", unique: true
  end

  create_table "users", force: :cascade do |t|
    t.string "email", default: "", null: false
    t.string "encrypted_password", default: "", null: false
    t.string "reset_password_token"
    t.datetime "reset_password_sent_at"
    t.datetime "remember_created_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "name"
    t.string "avatar"
    t.index ["email"], name: "index_users_on_email", unique: true
    t.index ["reset_password_token"], name: "index_users_on_reset_password_token", unique: true
  end

  add_foreign_key "activities", "events"
  add_foreign_key "activities", "participants", column: "suggested_by_id", on_delete: :nullify
  add_foreign_key "ai_chats", "events"
  add_foreign_key "ai_messages", "ai_chats"
  add_foreign_key "availabilities", "participants"
  add_foreign_key "events", "activities", column: "selected_activity_id"
  add_foreign_key "events", "groups"
  add_foreign_key "group_photos", "groups"
  add_foreign_key "groups", "users"
  add_foreign_key "participants", "events"
  add_foreign_key "participants", "users"
  add_foreign_key "poll_choices", "poll_options"
  add_foreign_key "poll_choices", "poll_responses"
  add_foreign_key "poll_options", "activities"
  add_foreign_key "poll_options", "polls"
  add_foreign_key "poll_responses", "participants"
  add_foreign_key "poll_responses", "polls"
  add_foreign_key "polls", "events"
  add_foreign_key "user_photos", "users"
end

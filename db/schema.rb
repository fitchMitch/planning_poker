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

ActiveRecord::Schema[8.1].define(version: 2026_10_25_000003) do
  # These are extensions that must be enabled in order to support this database
  enable_extension "pg_catalog.plpgsql"

  create_table "game_types", force: :cascade do |t|
    t.string "name", null: false
    t.string "slug", null: false
    t.text "description", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["name"], name: "index_game_types_on_name", unique: true
    t.index ["slug"], name: "index_game_types_on_slug", unique: true
  end

  create_table "games", force: :cascade do |t|
    t.bigint "game_type_id", null: false
    t.string "name", null: false
    t.text "description"
    t.string "state", default: "lobby", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["game_type_id"], name: "index_games_on_game_type_id"
    t.index ["name"], name: "index_games_on_name", unique: true
  end

  create_table "join_requests", force: :cascade do |t|
    t.bigint "game_id", null: false
    t.bigint "user_id", null: false
    t.string "status", default: "pending", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["game_id"], name: "index_join_requests_on_game_id"
    t.index ["user_id"], name: "index_join_requests_on_user_id"
  end

  create_table "letter_thief_email_messages", force: :cascade do |t|
    t.string "to", array: true
    t.string "from", array: true
    t.string "sender", array: true
    t.string "cc", array: true
    t.string "bcc", array: true
    t.string "subject"
    t.text "body_text"
    t.text "body_html"
    t.text "headers"
    t.string "content_type"
    t.datetime "intercepted_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["intercepted_at"], name: "index_letter_thief_email_messages_on_intercepted_at"
  end

  create_table "participants", force: :cascade do |t|
    t.bigint "game_id", null: false
    t.bigint "user_id", null: false
    t.boolean "creator", default: false, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.datetime "left_at"
    t.index ["game_id"], name: "index_participants_on_game_id"
    t.index ["user_id"], name: "index_participants_on_user_id"
    t.index ["user_id"], name: "index_participants_on_user_id_active", unique: true, where: "(left_at IS NULL)"
  end

  create_table "users", force: :cascade do |t|
    t.string "email", default: "", null: false
    t.string "encrypted_password", default: "", null: false
    t.string "reset_password_token"
    t.datetime "reset_password_sent_at"
    t.datetime "remember_created_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.integer "role", default: 0, null: false
    t.index ["email"], name: "index_users_on_email", unique: true
    t.index ["reset_password_token"], name: "index_users_on_reset_password_token", unique: true
  end

  add_foreign_key "games", "game_types"
  add_foreign_key "join_requests", "games"
  add_foreign_key "join_requests", "users"
  add_foreign_key "participants", "games"
  add_foreign_key "participants", "users"
end

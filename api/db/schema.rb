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

ActiveRecord::Schema[8.1].define(version: 2026_12_14_200001) do
  # These are extensions that must be enabled in order to support this database
  enable_extension "pg_catalog.plpgsql"

  create_table "admin_users", force: :cascade do |t|
    t.string "email", null: false
    t.string "password_digest", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["email"], name: "index_admin_users_on_email", unique: true
  end

  create_table "cities", force: :cascade do |t|
    t.string "name", null: false
    t.string "slug", null: false
    t.jsonb "theme", default: {}, null: false
    t.boolean "active", default: true, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["slug"], name: "index_cities_on_slug", unique: true
  end

  create_table "game_players", force: :cascade do |t|
    t.bigint "game_session_id", null: false
    t.string "player_id", null: false
    t.string "name", null: false
    t.boolean "host", default: false, null: false
    t.boolean "bot", default: false, null: false
    t.integer "score", default: 0, null: false
    t.integer "rank"
    t.integer "correct_count", default: 0, null: false
    t.integer "answered_count", default: 0, null: false
    t.bigint "total_ms", default: 0, null: false
    t.boolean "winner", default: false, null: false
    t.string "geo_country"
    t.string "geo_region"
    t.string "geo_city"
    t.string "timezone"
    t.boolean "from_buffalo", default: false, null: false
    t.string "source"
    t.string "referrer_host"
    t.string "device"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["created_at"], name: "index_game_players_on_created_at"
    t.index ["game_session_id", "player_id"], name: "index_game_players_on_game_session_id_and_player_id", unique: true
    t.index ["game_session_id"], name: "index_game_players_on_game_session_id"
  end

  create_table "game_sessions", force: :cascade do |t|
    t.bigint "city_id", null: false
    t.string "code", null: false
    t.string "mode", default: "classic", null: false
    t.string "status", default: "lobby", null: false
    t.jsonb "settings", default: {}, null: false
    t.datetime "started_at"
    t.datetime "finished_at"
    t.integer "question_count", default: 0, null: false
    t.integer "human_count", default: 1, null: false
    t.integer "bot_count", default: 0, null: false
    t.integer "top_score"
    t.float "avg_score"
    t.float "accuracy"
    t.string "winner_name"
    t.integer "winner_score"
    t.boolean "tied", default: false, null: false
    t.string "geo_country"
    t.string "geo_region"
    t.string "geo_city"
    t.string "timezone"
    t.boolean "from_buffalo", default: false, null: false
    t.string "source"
    t.string "referrer_host"
    t.string "device"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["city_id", "created_at"], name: "index_game_sessions_on_city_id_and_created_at"
    t.index ["city_id"], name: "index_game_sessions_on_city_id"
    t.index ["created_at"], name: "index_game_sessions_on_created_at"
    t.index ["status"], name: "index_game_sessions_on_status"
  end

  create_table "generation_batches", force: :cascade do |t|
    t.bigint "city_id", null: false
    t.jsonb "topic_slugs", default: [], null: false
    t.integer "requested_count", default: 20, null: false
    t.string "difficulty"
    t.string "model"
    t.string "status", default: "running", null: false
    t.text "error"
    t.integer "created_count", default: 0, null: false
    t.integer "skipped_count", default: 0, null: false
    t.text "notes"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["city_id"], name: "index_generation_batches_on_city_id"
  end

  create_table "question_topics", force: :cascade do |t|
    t.bigint "question_id", null: false
    t.bigint "topic_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["question_id", "topic_id"], name: "index_question_topics_on_question_id_and_topic_id", unique: true
    t.index ["question_id"], name: "index_question_topics_on_question_id"
    t.index ["topic_id"], name: "index_question_topics_on_topic_id"
  end

  create_table "questions", force: :cascade do |t|
    t.bigint "city_id", null: false
    t.text "prompt", null: false
    t.string "correct_answer", null: false
    t.jsonb "wrong_answers", default: [], null: false
    t.text "explanation"
    t.string "source_url"
    t.string "status", default: "draft", null: false
    t.integer "difficulty", default: 2, null: false
    t.string "generated_by", default: "manual", null: false
    t.bigint "batch_id"
    t.integer "times_served", default: 0, null: false
    t.integer "times_correct", default: 0, null: false
    t.bigint "total_answer_ms", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.boolean "source_verified", default: false, null: false
    t.datetime "reviewed_at"
    t.index ["batch_id"], name: "index_questions_on_batch_id"
    t.index ["city_id", "status"], name: "index_questions_on_city_id_and_status"
    t.index ["city_id"], name: "index_questions_on_city_id"
  end

  create_table "topics", force: :cascade do |t|
    t.string "slug", null: false
    t.string "name", null: false
    t.string "icon"
    t.string "category_group", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["slug"], name: "index_topics_on_slug", unique: true
  end

  add_foreign_key "game_players", "game_sessions", on_delete: :cascade
  add_foreign_key "game_sessions", "cities"
  add_foreign_key "generation_batches", "cities"
  add_foreign_key "question_topics", "questions"
  add_foreign_key "question_topics", "topics"
  add_foreign_key "questions", "cities"
  add_foreign_key "questions", "generation_batches", column: "batch_id"
end

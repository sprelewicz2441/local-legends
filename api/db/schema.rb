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

ActiveRecord::Schema[8.1].define(version: 2026_12_16_000000) do
  # These are extensions that must be enabled in order to support this database
  enable_extension "pg_catalog.plpgsql"

  create_table "admin_users", force: :cascade do |t|
    t.string "email", null: false
    t.string "password_digest", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["email"], name: "index_admin_users_on_email", unique: true
  end

  create_table "challenge_rounds", force: :cascade do |t|
    t.bigint "challenge_id", null: false
    t.integer "number", null: false
    t.jsonb "question_ids", default: [], null: false
    t.string "status", default: "open", null: false
    t.datetime "deadline_at"
    t.bigint "winner_id"
    t.datetime "resolved_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["challenge_id", "number"], name: "index_challenge_rounds_on_challenge_id_and_number", unique: true
    t.index ["challenge_id"], name: "index_challenge_rounds_on_challenge_id"
    t.index ["winner_id"], name: "index_challenge_rounds_on_winner_id"
  end

  create_table "challenges", force: :cascade do |t|
    t.string "token", null: false
    t.bigint "city_id", null: false
    t.bigint "creator_id", null: false
    t.bigint "opponent_id"
    t.string "invited_email"
    t.string "status", default: "open", null: false
    t.string "format", default: "rounds", null: false
    t.integer "rounds_total", default: 3, null: false
    t.integer "questions_per_round", default: 5, null: false
    t.string "difficulty", default: "mixed", null: false
    t.jsonb "topic_slugs", default: [], null: false
    t.integer "turn_hours", default: 24, null: false
    t.integer "creator_wins", default: 0, null: false
    t.integer "opponent_wins", default: 0, null: false
    t.bigint "winner_id"
    t.datetime "accepted_at"
    t.datetime "finished_at"
    t.datetime "last_nudged_at"
    t.jsonb "creator_visitor", default: {}, null: false
    t.jsonb "opponent_visitor", default: {}, null: false
    t.bigint "game_session_id"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.integer "time_limit_seconds"
    t.bigint "invited_user_id"
    t.index ["city_id"], name: "index_challenges_on_city_id"
    t.index ["creator_id"], name: "index_challenges_on_creator_id"
    t.index ["invited_user_id"], name: "index_challenges_on_invited_user_id"
    t.index ["opponent_id"], name: "index_challenges_on_opponent_id"
    t.index ["status"], name: "index_challenges_on_status"
    t.index ["token"], name: "index_challenges_on_token", unique: true
    t.index ["winner_id"], name: "index_challenges_on_winner_id"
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

  create_table "friendships", force: :cascade do |t|
    t.bigint "user_id", null: false
    t.bigint "friend_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["friend_id"], name: "index_friendships_on_friend_id"
    t.index ["user_id", "friend_id"], name: "index_friendships_on_user_id_and_friend_id", unique: true
    t.index ["user_id"], name: "index_friendships_on_user_id"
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

  create_table "login_codes", force: :cascade do |t|
    t.string "email", null: false
    t.string "code_digest", null: false
    t.datetime "expires_at", null: false
    t.integer "attempts", default: 0, null: false
    t.datetime "used_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["email"], name: "index_login_codes_on_email"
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

  create_table "runs", force: :cascade do |t|
    t.string "token", null: false
    t.string "kind", null: false
    t.bigint "user_id"
    t.bigint "city_id", null: false
    t.bigint "challenge_round_id"
    t.jsonb "question_ids", default: [], null: false
    t.jsonb "answers", default: [], null: false
    t.string "phase", default: "question", null: false
    t.integer "position", default: 0, null: false
    t.datetime "question_started_at"
    t.jsonb "settings", default: {}, null: false
    t.jsonb "visitor", default: {}, null: false
    t.integer "score", default: 0, null: false
    t.integer "correct_count", default: 0, null: false
    t.bigint "total_ms", default: 0, null: false
    t.datetime "finished_at"
    t.bigint "game_session_id"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.datetime "ends_at"
    t.date "daily_on"
    t.index ["challenge_round_id", "user_id"], name: "index_runs_on_challenge_round_id_and_user_id", unique: true, where: "(challenge_round_id IS NOT NULL)"
    t.index ["challenge_round_id"], name: "index_runs_on_challenge_round_id"
    t.index ["city_id", "daily_on"], name: "index_runs_on_city_and_daily_on", where: "(daily_on IS NOT NULL)"
    t.index ["city_id"], name: "index_runs_on_city_id"
    t.index ["token"], name: "index_runs_on_token", unique: true
    t.index ["user_id", "city_id", "daily_on"], name: "index_runs_one_daily_per_user", unique: true, where: "((daily_on IS NOT NULL) AND (user_id IS NOT NULL))"
    t.index ["user_id", "kind", "finished_at"], name: "index_runs_on_user_id_and_kind_and_finished_at"
    t.index ["user_id"], name: "index_runs_on_user_id"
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

  create_table "users", force: :cascade do |t|
    t.string "email", null: false
    t.string "display_name", null: false
    t.datetime "last_seen_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["email"], name: "index_users_on_email", unique: true
  end

  add_foreign_key "challenge_rounds", "challenges", on_delete: :cascade
  add_foreign_key "challenge_rounds", "users", column: "winner_id"
  add_foreign_key "challenges", "cities"
  add_foreign_key "challenges", "users", column: "creator_id"
  add_foreign_key "challenges", "users", column: "invited_user_id"
  add_foreign_key "challenges", "users", column: "opponent_id"
  add_foreign_key "challenges", "users", column: "winner_id"
  add_foreign_key "friendships", "users"
  add_foreign_key "friendships", "users", column: "friend_id"
  add_foreign_key "game_players", "game_sessions", on_delete: :cascade
  add_foreign_key "game_sessions", "cities"
  add_foreign_key "generation_batches", "cities"
  add_foreign_key "question_topics", "questions"
  add_foreign_key "question_topics", "topics"
  add_foreign_key "questions", "cities"
  add_foreign_key "questions", "generation_batches", column: "batch_id"
  add_foreign_key "runs", "challenge_rounds", on_delete: :cascade
  add_foreign_key "runs", "cities"
  add_foreign_key "runs", "users"
end

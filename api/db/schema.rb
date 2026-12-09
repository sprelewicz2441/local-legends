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

ActiveRecord::Schema[8.1].define(version: 2026_12_09_040655) do
  # These are extensions that must be enabled in order to support this database
  enable_extension "pg_catalog.plpgsql"

  create_table "cities", force: :cascade do |t|
    t.string "name", null: false
    t.string "slug", null: false
    t.jsonb "theme", default: {}, null: false
    t.boolean "active", default: true, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["slug"], name: "index_cities_on_slug", unique: true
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

  add_foreign_key "question_topics", "questions"
  add_foreign_key "question_topics", "topics"
  add_foreign_key "questions", "cities"
end

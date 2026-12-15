class CreateChallenges < ActiveRecord::Migration[8.1]
  def change
    # Asynchronous head-to-head match (Words-with-Friends style). Lives in Postgres, not Redis.
    create_table :challenges do |t|
      t.string :token, null: false
      t.references :city, null: false, foreign_key: true
      t.references :creator, null: false, foreign_key: { to_table: :users }
      t.references :opponent, foreign_key: { to_table: :users }
      t.string :invited_email
      t.string :status, null: false, default: "open" # open (waiting for opponent) | active | finished | cancelled | expired
      t.string :format, null: false, default: "rounds" # "timed" (answer as many as you can) is planned
      t.integer :rounds_total, null: false, default: 3
      t.integer :questions_per_round, null: false, default: 5
      t.string :difficulty, null: false, default: "mixed"
      t.jsonb :topic_slugs, null: false, default: []
      t.integer :turn_hours, null: false, default: 24
      t.integer :creator_wins, null: false, default: 0
      t.integer :opponent_wins, null: false, default: 0
      t.references :winner, foreign_key: { to_table: :users }
      t.datetime :accepted_at
      t.datetime :finished_at
      t.datetime :last_nudged_at
      t.jsonb :creator_visitor, null: false, default: {}
      t.jsonb :opponent_visitor, null: false, default: {}
      t.bigint :game_session_id
      t.timestamps
    end
    add_index :challenges, :token, unique: true
    add_index :challenges, :status

    create_table :challenge_rounds do |t|
      t.references :challenge, null: false, foreign_key: { on_delete: :cascade }
      t.integer :number, null: false
      t.jsonb :question_ids, null: false, default: []
      t.string :status, null: false, default: "open" # open | done
      t.datetime :deadline_at
      t.references :winner, foreign_key: { to_table: :users }
      t.datetime :resolved_at
      t.timestamps
    end
    add_index :challenge_rounds, %i[challenge_id number], unique: true
  end
end

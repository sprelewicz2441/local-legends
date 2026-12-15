class CreateRuns < ActiveRecord::Migration[8.1]
  def change
    # One person answering a fixed list of questions: a Solo game, or one player's turn in a Challenge round.
    create_table :runs do |t|
      t.string :token, null: false # secret held by the player; also seeds their answer order
      t.string :kind, null: false # "solo" | "challenge"
      t.references :user, foreign_key: true # nil for anonymous solo
      t.references :city, null: false, foreign_key: true
      t.references :challenge_round, foreign_key: { on_delete: :cascade }
      t.jsonb :question_ids, null: false, default: []
      t.jsonb :answers, null: false, default: []
      t.string :phase, null: false, default: "question" # question | reveal | finished
      t.integer :position, null: false, default: 0
      t.datetime :question_started_at
      t.jsonb :settings, null: false, default: {}
      t.jsonb :visitor, null: false, default: {}
      t.integer :score, null: false, default: 0
      t.integer :correct_count, null: false, default: 0
      t.bigint :total_ms, null: false, default: 0
      t.datetime :finished_at
      t.bigint :game_session_id
      t.timestamps
    end
    add_index :runs, :token, unique: true
    add_index :runs, %i[user_id kind finished_at]
    add_index :runs, %i[challenge_round_id user_id], unique: true, where: "challenge_round_id IS NOT NULL"
  end
end

class CreateGameSessions < ActiveRecord::Migration[8.1]
  def change
    # One row per game ever created. Live state stays in Redis; this is the permanent record.
    create_table :game_sessions do |t|
      t.references :city, null: false, foreign_key: true
      t.string :code, null: false
      t.string :mode, null: false, default: "classic"
      t.string :status, null: false, default: "lobby" # lobby -> in_progress -> finished
      t.jsonb :settings, null: false, default: {}
      t.datetime :started_at
      t.datetime :finished_at
      t.integer :question_count, null: false, default: 0
      t.integer :human_count, null: false, default: 1
      t.integer :bot_count, null: false, default: 0
      t.integer :top_score
      t.float :avg_score
      t.float :accuracy # share of human answers that were right, 0..1
      t.string :winner_name
      t.integer :winner_score
      t.boolean :tied, null: false, default: false
      # Who made the room (the host's visitor info), copied here so games can be sliced without a join.
      t.string :geo_country
      t.string :geo_region
      t.string :geo_city
      t.string :timezone
      t.boolean :from_buffalo, null: false, default: false
      t.string :source
      t.string :referrer_host
      t.string :device
      t.timestamps
    end
    add_index :game_sessions, :created_at
    add_index :game_sessions, %i[city_id created_at]
    add_index :game_sessions, :status
  end
end

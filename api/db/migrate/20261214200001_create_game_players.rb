class CreateGamePlayers < ActiveRecord::Migration[8.1]
  def change
    # One row per person (or bot) in a game. No IP addresses are stored, only coarse location.
    create_table :game_players do |t|
      t.references :game_session, null: false, foreign_key: { on_delete: :cascade }
      t.string :player_id, null: false # the in-room id from Redis
      t.string :name, null: false
      t.boolean :host, null: false, default: false
      t.boolean :bot, null: false, default: false
      t.integer :score, null: false, default: 0
      t.integer :rank
      t.integer :correct_count, null: false, default: 0
      t.integer :answered_count, null: false, default: 0
      t.bigint :total_ms, null: false, default: 0
      t.boolean :winner, null: false, default: false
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
    add_index :game_players, %i[game_session_id player_id], unique: true
    add_index :game_players, :created_at
  end
end

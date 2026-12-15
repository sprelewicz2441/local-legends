class AddTimedModeAndFriends < ActiveRecord::Migration[8.1]
  def change
    # Timed play: one overall clock per run instead of 10 seconds per question.
    add_column :runs, :ends_at, :datetime
    add_column :challenges, :time_limit_seconds, :integer
    # A challenge sent straight to a friend: only that person can accept it.
    add_reference :challenges, :invited_user, foreign_key: { to_table: :users }, index: true

    # Friends are saved automatically when a challenge is accepted. Stored in both directions.
    create_table :friendships do |t|
      t.references :user, null: false, foreign_key: true
      t.references :friend, null: false, foreign_key: { to_table: :users }
      t.timestamps
    end
    add_index :friendships, %i[user_id friend_id], unique: true
  end
end

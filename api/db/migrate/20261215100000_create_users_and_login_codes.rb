class CreateUsersAndLoginCodes < ActiveRecord::Migration[8.1]
  def change
    create_table :users do |t|
      t.string :email, null: false
      t.string :display_name, null: false
      t.datetime :last_seen_at
      t.timestamps
    end
    add_index :users, :email, unique: true

    # One-time sign-in codes (also embedded in the emailed link). Only a keyed hash is stored.
    create_table :login_codes do |t|
      t.string :email, null: false
      t.string :code_digest, null: false
      t.datetime :expires_at, null: false
      t.integer :attempts, null: false, default: 0
      t.datetime :used_at
      t.timestamps
    end
    add_index :login_codes, :email
  end
end

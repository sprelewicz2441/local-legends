class CreateTopics < ActiveRecord::Migration[8.1]
  def change
    create_table :topics do |t|
      t.string :slug, null: false
      t.string :name, null: false
      t.string :icon
      t.string :category_group, null: false

      t.timestamps
    end
    add_index :topics, :slug, unique: true
  end
end

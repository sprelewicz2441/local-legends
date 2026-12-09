class CreateCities < ActiveRecord::Migration[8.1]
  def change
    create_table :cities do |t|
      t.string :name, null: false
      t.string :slug, null: false
      t.jsonb :theme, null: false, default: {}
      t.boolean :active, null: false, default: true

      t.timestamps
    end
    add_index :cities, :slug, unique: true
  end
end

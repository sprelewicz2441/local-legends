class CreateGenerationBatches < ActiveRecord::Migration[8.1]
  def change
    create_table :generation_batches do |t|
      t.references :city, null: false, foreign_key: true
      t.jsonb :topic_slugs, null: false, default: []
      t.integer :requested_count, null: false, default: 20
      t.string :difficulty
      t.string :model
      t.string :status, null: false, default: "running"
      t.text :error
      t.integer :created_count, null: false, default: 0
      t.integer :skipped_count, null: false, default: 0
      t.text :notes

      t.timestamps
    end
  end
end

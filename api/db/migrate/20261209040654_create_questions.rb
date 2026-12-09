class CreateQuestions < ActiveRecord::Migration[8.1]
  def change
    create_table :questions do |t|
      t.references :city, null: false, foreign_key: true
      t.text :prompt, null: false
      t.string :correct_answer, null: false
      t.jsonb :wrong_answers, null: false, default: []
      t.text :explanation
      t.string :source_url
      t.string :status, null: false, default: "draft"
      t.integer :difficulty, null: false, default: 2
      t.string :generated_by, null: false, default: "manual"
      t.bigint :batch_id
      t.integer :times_served, null: false, default: 0
      t.integer :times_correct, null: false, default: 0
      t.bigint :total_answer_ms, null: false, default: 0

      t.timestamps
    end
    add_index :questions, [:city_id, :status]
  end
end

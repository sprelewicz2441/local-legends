class AddReviewFieldsToQuestions < ActiveRecord::Migration[8.1]
  def change
    add_column :questions, :source_verified, :boolean, null: false, default: false
    add_column :questions, :reviewed_at, :datetime
    add_foreign_key :questions, :generation_batches, column: :batch_id
    add_index :questions, :batch_id
  end
end

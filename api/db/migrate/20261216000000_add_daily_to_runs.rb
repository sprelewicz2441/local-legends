class AddDailyToRuns < ActiveRecord::Migration[8.1]
  def change
    # The daily challenge: one shared set of questions per city per day. `daily_on` is the (Buffalo-time) date it belongs to.
    add_column :runs, :daily_on, :date
    add_index :runs, %i[city_id daily_on], where: "daily_on IS NOT NULL", name: "index_runs_on_city_and_daily_on"
    # A signed-in player gets one daily run per city per day.
    add_index :runs, %i[user_id city_id daily_on], unique: true, where: "daily_on IS NOT NULL AND user_id IS NOT NULL", name: "index_runs_one_daily_per_user"
  end
end

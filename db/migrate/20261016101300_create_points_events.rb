class CreatePointsEvents < ActiveRecord::Migration[8.1]
  def change
    create_table :points_events do |t|
      t.references :user, null: false, foreign_key: true, index: false
      t.references :attempt, null: false, foreign_key: true, index: { unique: true }
      t.integer :points, null: false
      t.integer :base_points, null: false
      t.integer :band, null: false
      t.string :week_key, limit: 8, null: false
      t.datetime :occurred_at, null: false
      t.timestamps

      t.index %i[week_key user_id]
      t.index %i[user_id occurred_at]

      t.check_constraint "points >= 0 AND base_points >= 0", name: "points_events_points_check"
      t.check_constraint "band BETWEEN 1 AND 3", name: "points_events_band_check"
    end

    create_table :points_event_topics do |t|
      t.references :points_event, null: false, foreign_key: true, index: false
      t.references :user, null: false, foreign_key: true, index: false
      t.string :grammar_topic, limit: 32, null: false
      t.string :week_key, limit: 8, null: false
      t.integer :points, null: false
      t.datetime :occurred_at, null: false
      t.timestamps

      t.index %i[points_event_id grammar_topic], unique: true, name: "index_points_event_topics_unique_pair"
      t.index %i[grammar_topic week_key user_id]
      t.index %i[grammar_topic user_id]
      t.index :user_id

      t.check_constraint "points >= 0", name: "points_event_topics_points_check"
    end
  end
end

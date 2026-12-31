# "entgleitet" had no translation, so it could not be clicked (owner, 2026-12-31: "can't click it, fix it and add it to my word list").
# Translated now (data/translations), and put on the learner's vocabulary list as if looked up.
class AddEntgleitenToWords < ActiveRecord::Migration[8.1]
  def up
    return unless table_exists?(:word_stats)

    user = User.order(:id).first or return
    return if WordStat.exists?(user_id: user.id, kind: "vocab", lemma: "entgleiten")

    Learning::WordTracker.record!(user, "entgleiten", false, kind: "vocab")
  end

  def down; end
end

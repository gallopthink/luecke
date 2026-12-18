# Sentences that generalise about a people, nation or religious group ("Wir hören oft, dass gesagt wird, die Japaner seien gute
# Arbeiter.") are retired (owner, 2026-12-18: "that's crap"); new ones are refused by Content::Validators::Profanity.
class RetireGroupStereotypeSentences < ActiveRecord::Migration[8.1]
  def up
    ids = []
    Exercise.where(status: %w[active candidate flagged]).where.not(source: "seed").find_each do |ex|
      answer = Array(ex.answers).first.to_s
      text = "#{ex.sentence_before} #{answer}#{ex.sentence_after}"
      ids << ex.id if Content::Stereotype.match?(text)
    end
    Exercise.where(id: ids).update_all(status: "retired", retired_at: Time.current)
    say "retired #{ids.size}"
  end

  def down; end
end

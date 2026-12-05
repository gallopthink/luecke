# Genitiv personal pronouns ("deiner", "meiner") are only natural German with a few verbs and prepositions that take a PERSON:
# gedenken, sich erinnern (gehoben), sich annehmen, statt. The other frames put a person where German has a thing
# ("Die Gruppe erfreut sich deiner", owner 2026-12-05: "makes absolutely no sense and is not current German"; sich bedienen, sich
# vergewissern, bedürfen, sicher sein, anstelle) or were ambiguous ("Jonas … Er schämt sich seiner nicht"). Their frames are gone from
# data/grammar/frames.yaml; this retires the rows already in the pool. The first person plural of "sich erinnern" gets its opening sentence.
class RetireUnnaturalGenitivePronounSentences < ActiveRecord::Migration[8.1]
  FRAMES = %w[pron.gen.erfreuen.beliebt.01 pron.gen.erfreuen.02 pron.gen.bedienen.planung.01 pron.gen.bedienen.02 pron.gen.vergewissern.chef.01
              pron.gen.sicher.sein.01 pron.gen.beduerfen.projekt.01 pron.gen.beduerfen.kind.01 pron.gen.beduerfen.02 pron.gen.schaemen.fehler.01
              pron.gen.anstelle.vertretung.01].freeze

  def up
    Exercise.where(frame_id: FRAMES).where.not(status: "retired").update_all(status: "retired", retired_at: Time.current)
    Exercise.where(frame_id: "pron.gen.erinnern.projekt.01", status: "active").where("sentence_before LIKE ' %'").find_each do |ex|
      lead = Array(ex.answers).first == "unser" ? "Wir haben zehn Jahre in dieser Abteilung gearbeitet." : "Ich habe zehn Jahre in dieser Abteilung gearbeitet."
      ex.update_columns(sentence_before: "#{lead} #{ex.sentence_before.strip}")
    end
  end

  def down; end
end

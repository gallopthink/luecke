# The Genitiv pronoun sentences in the first person ("Das Team erinnert sich ___ gern." → meiner) were the only Genitiv pronoun sentences
# without an opening sentence: nothing set the scene for an elevated verb that a learner meets rarely (owner, 2026-12-05: "this one was
# hard to get from the context"). Each gets a short first sentence in the first person; "Das Team ist sich meiner sicher" is not natural
# German and is retired.
class LeadForFirstPersonGenitivePronouns < ActiveRecord::Migration[8.1]
  LEADS = {
    "Das Team erinnert sich ___ gern." => "Ich habe zehn Jahre in dieser Abteilung gearbeitet.",
    "Das Team bedarf ___ in dieser Phase." => "Ich kenne das Projekt seit dem ersten Tag.",
    "Die Firma bedient sich ___ bei Bedarf." => "Ich kenne mich mit Statistik gut aus."
  }.freeze

  def up
    Exercise.where(status: "active").where("sentence_before LIKE ' %'").find_each do |ex|
      text = "#{ex.sentence_before.strip} ___ #{ex.sentence_after}".squish
      if text.start_with?("Das Team ist sich ___ sicher")
        ex.update_columns(status: "retired", retired_at: Time.current)
      elsif (lead = LEADS.find { |k, _| text.start_with?(k.delete_suffix(".")) }&.last)
        ex.update_columns(sentence_before: "#{lead} #{ex.sentence_before.strip}")
      end
    end
  end

  def down; end
end

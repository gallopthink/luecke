# The people in the sentences (owner, 2026-12-20: "still over-representation of certain words … Kollege, Chef, Team …; more Sohn,
# Schwester, Kandidat, Makler …"; data/grammar/noun_balance.yml):
# - generated sentences built on an office staple (Chef, Kollege, Kunde, Team, Büro, Mitglied …) are retired where their rule keeps
#   at least 20 other sentences; real (corpus) and hand-written sentences stay
# - word-order sentences from Tatoeba with the asked-for people (data/order_corpus_people.tsv) are imported in the background
class RebalancePeople < ActiveRecord::Migration[8.1]
  LESS = %w[Chef Chefin Kollege Kollegin Kunde Kundin Team Büro Mitglied Mitarbeiter Mitarbeiterin].freeze
  KEEP = 20

  def up
    totals = Exercise.where(status: "active").group(:primary_rule_context_id).count
    retired = 0
    Exercise.where(status: "active", source: "mock", head_lemma: LESS).order(:id).group_by(&:primary_rule_context_id).each do |rc, list|
      room = totals.fetch(rc, 0) - KEEP
      list.first([ room, 0 ].max.clamp(0, list.size)).each do |ex|
        ex.update_columns(status: "retired", retired_at: Time.current)
        retired += 1
      end
    end
    say "generated office sentences retired: #{retired}"
    Content::OrderCorpusImportJob.perform_later(nil, "data/order_corpus_people.tsv")
    say "people word-order import queued"
  end

  def down; end
end

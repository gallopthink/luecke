# Development data only: the nouns whose gender the owner got wrong in his correction chats (June to November 2026) are recorded as gender
# misses, so the gender drill brings them back first (owner request 2026-11-30). One miss each; nothing changes for a noun he already
# practises in the drill (an existing row only gets one more miss, which a right answer clears again).
class SeedOwnerGenderMisses < ActiveRecord::Migration[8.1]
  NOUNS = %w[E-Mail Mail Meldung Ticket Legende App Konto Thema Schicht Problem Training Limit Feature UI Screen Onboarding Soll Kunde Student
             Gehalt Roadmap Elternzeit Tag Video Einladung Auftrag].freeze

  def up
    return unless Rails.env.development?

    user = User.order(:id).first or return
    at = Time.current
    NOUNS.each { |lemma| Learning::WordTracker.record!(user, lemma, false, at: at, kind: "gender") }
  end

  def down; end
end

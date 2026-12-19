# POST /nachschlagen: a word whose translation the learner opened (gloss popover). A look-up means the word is not known yet: it becomes
# a vocabulary item in word memory (kind "vocab") and comes back in the quiz on the same spaced schedule as everything else (owner,
# 2026-12-13). Counted at most once per word every 30 minutes, so reading the same sentence twice is one look-up.
class LookupsController < ApplicationController
  REPEAT_AFTER = 30.minutes

  def create
    user = current_user or return head(:no_content)
    lang = user.translation_language
    lemma = params[:lemma].to_s.strip.first(80)
    return head(:no_content) if lemma.empty? || !Content::Glossary::LANGUAGES.key?(lang.to_s)
    # a noun with no translation yet: noted for Claude to translate, and already a word to learn (its card comes once it has one)
    unless Content::Glossary.entries(lang).key?(lemma)
      return head(:no_content) unless lemma.match?(/\A[[:upper:]]/) && !Content::Glossary.function_word?(lemma)

      Content::Glossary.record_pending!(lemma, params[:word])
    end
    # articles, pronouns, possessives: translated on click, but grammar, not vocabulary (the grammar drills cover them)
    return head(:no_content) if Content::Glossary.function_word?(lemma)

    stat = WordStat.find_by(user_id: user.id, kind: "vocab", lemma: lemma)
    Learning::WordTracker.record!(user, lemma, false, kind: "vocab") unless stat&.last_seen_at&.after?(REPEAT_AFTER.ago)
    head :no_content
  end
end

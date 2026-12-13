module Learning
  # Vocabulary cards: a word the learner looked up (LookupsController) comes back as "Was heißt …?" with four translations in their
  # language, on the same spaced schedule as everything else (memory kind "vocab"). Wrong translations are of the same kind of word
  # (verbs with verbs, nouns with nouns), so the answer is not guessed from its shape.
  module VocabCards
    module_function

    def card_for(lemma, lang, rng: Random.new)
      dict = Content::Glossary.entries(lang)
      gloss = dict[lemma] or return nil
      kind = word_kind(lemma, gloss, lang)
      # distractors: other content words of the same kind (never "the; who, which"), and no inflected forms like "meiner"
      pool = dict.reject { |k, g| k == lemma || g == gloss || Content::Glossary.function_word?(k) || word_kind(k, g, lang) != kind }.values.uniq
      return nil if pool.size < 3

      article = lemma.match?(/\A[[:upper:]]/) ? GenderWords.find(lemma)&.article : nil
      { "format" => "vocab", "drill_kind" => "vocab", "lemma" => lemma, "word" => [ article, lemma ].compact.join(" "), "lang" => lang,
        "form" => gloss, "options" => ([ gloss ] + pool.sample(3, random: rng)).shuffle(random: rng), "result" => nil, "answer" => nil, "new" => false }
    end

    def word_kind(key, gloss, lang)
      return :noun if key.match?(/\A[[:upper:]]/)
      return :verb if gloss.to_s.start_with?("to ") || Content::Glossary.verb_gloss_fr?(gloss, lang)

      :other
    end
  end
end

module Learning
  # Was a wrong answer a GENDER mistake? Pure: looks at the article the learner typed and the article forms of the exercise's case.
  #   :ok     the answer was right and its article belongs to this gender only (der Tisch, das Kind; not dem Kind, which is also masculine)
  #   :wrong  the typed article is right for another gender in this case ("den Auto" for "das Auto": den = Maskulin Akkusativ) and for no
  #           other reading of the expected one
  #   nil     no gender signal: a typo, a wrong case, a wrong ending, an article that fits the expected gender too (m / n share dem and des)
  module GenderCheck
    GENDERS = %w[m f n].freeze

    module_function

    # token_info: the exercise's token_info; paradigms: Grammar::Paradigms.
    def verdict(token_info:, raw_answer:, correct:, paradigms:)
      det = Array(token_info).find { |t| t["role"] == "det" } or return nil
      facet = Array(det["facets"]).first or return nil
      expected = facet["gn"]
      return nil unless GENDERS.include?(expected)
      typed = raw_answer.to_s.strip.split.first.to_s.downcase
      return nil if typed.empty?

      matching = GENDERS.select { |gn| forms(paradigms, facet, det["lemma"], gn).include?(typed) }
      # A right article proves the gender only when no other gender has the same form in this case: "dem Kind" is also right for a
      # masculine noun, so it says nothing about das/der (owner feedback 2026-11-30, same as "gegenüber der Kollegin").
      return(matching == [ expected ] ? :ok : nil) if correct
      return nil if matching.empty? || matching.include?(expected)

      :wrong
    end

    def forms(paradigms, facet, lemma, gn)
      kase = facet["case"]
      list = case facet["det_type"]
      when "def", "indef", "neg" then paradigms.article_forms(facet["det_type"], kase, gn)
      when "poss" then paradigms.possessive_forms(lemma.to_s, kase, gn)
      when "dem" then paradigms.demonstrative_forms(lemma.to_s, kase, gn)
      else []
      end
      list.map { |f| f.to_s.downcase }
    end
  end
end

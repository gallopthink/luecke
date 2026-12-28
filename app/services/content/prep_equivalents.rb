module Content
  # Prepositions that are equally right in the same place, with the same phrase after them (owner, 2026-12-19: "there are often several
  # possible, why can't we accept both?"). A corpus sentence knows only the preposition its author wrote; these pairs are accepted as
  # well, and the quiz never offers one as the wrong choice for the other. Only pairs that take the same case, so the phrase after the
  # preposition (its article) stays as it is.
  #
  # AMBIGUOUS: places where the sentence alone does not decide the preposition ("Das Buch liegt ___ dem Tisch": auf, unter, neben are
  # all right and mean different things); such corpus sentences are retired rather than graded one way.
  module PrepEquivalents
    # [kinds, heads (nil = any), prepositions that stand for each other]
    PAIRS = [
      [ %w[ort_wo], %w[Arbeit], %w[auf bei] ],
      [ %w[ort_wo], %w[Firma Bank Versicherung Polizei Stadtverwaltung], %w[bei in] ],
      [ %w[ort_wo], %w[Post], %w[auf bei] ],
      [ %w[ort_wo], %w[Schule Grundschule], %w[an in] ], # an der Universität studiert man, "in der Universität" is the building
      [ %w[zeit_punkt], %w[Weihnachten Ostern Pfingsten], %w[zu an über] ],
      [ %w[verb_akk], %w[Stelle Job Position Ausbildungsplatz Studienplatz], %w[um auf] ], # sich bewerben um / auf
      # the reason, the replacement: same meaning, same Genitiv (owner, 2026-12-28: "aufgrund des Regens should have been accepted")
      [ %w[fest_gen], nil, %w[wegen aufgrund] ],
      [ %w[fest_gen], nil, %w[statt anstatt] ]
    ].freeze
    AMBIGUOUS_HEADS = %w[Tisch Bett Sofa Stuhl Sessel Dach Ecke Wald Berg Berge Fluss See Straße Insel Wand Boden Teppich Schrank Regal].freeze

    module_function

    # Other right answers for preposition + rest ("bei der Arbeit" for "auf der Arbeit"), [] when none is known.
    def alternatives(kind, answer, sentence: "")
      prep, *rest = answer.to_s.split
      return [] if prep.nil?

      head = rest.last
      PAIRS.flat_map do |kinds, heads, preps|
        next [] unless kinds.include?(kind) && preps.include?(prep.downcase)
        next [] if heads && !heads.include?(head)

        (preps - [ prep.downcase ]).map { |p| ([ p ] + rest).join(" ") }
      end.uniq
    end

    # A place where the sentence does not decide among auf, unter, neben, in, an ... (retired from the corpus sentences).
    def ambiguous_place?(kind, answer)
      kind.to_s.start_with?("ort_") && AMBIGUOUS_HEADS.include?(answer.to_s.split.last)
    end
  end
end

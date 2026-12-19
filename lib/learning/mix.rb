module Learning
  # Variety inside a round (owner, 2026-12-19: "the app is really over-indexing on the declension … a drag to do one after another; we see
  # too many of them at once … move more slowly through each case so the learner has time to learn each before seeing the next; intersect
  # different types of exercises"): in the 150 answers before, 80 % were case and declension, with 31 different cells in 50 sentences.
  #
  #   share      at most DECL_MAX of a round's sentences are case/declension (articles, adjectives, pronouns, noun forms); the others are
  #              word order, prepositions and the rest, as far as they have something to practise
  #   alternate  never the same kind twice in a row when another kind can serve the slot (interleaving: Rohrer & Taylor 2007)
  #   few cells  at most CELLS_MAX different case/declension cells a round: the next sentence of that kind stays with the cells already met
  #              this round (several sentences of one case before the next one, blocked while new, Brunmair & Richter 2019: blocking
  #              helps while a category is new, interleaving once its members are known)
  module Mix
    DECL_MAX = 5
    CELLS_MAX = 3
    DECL = %w[PRON ART ADJ NOUN DET POSS NEG QUANT].freeze

    module_function

    def family(code)
      head = code.to_s.split(".").first
      return "decl" if DECL.include?(head)
      return "order" if head == "WO"
      return "prep" if %w[PREP GOV].include?(head)

      "other"
    end

    # The targets reordered for this round so far; nothing is dropped, only moved back.
    def order(targets, session)
      items = Array(session.respond_to?(:items) ? session.items : []).to_a
      return targets if items.empty? || targets.size < 2

      fams = items.map { |s| family(s.rc_code) }
      decl_full = fams.count("decl") >= DECL_MAX
      cells = items.map(&:rc_code).select { |c| family(c) == "decl" }.uniq
      last = fams.last
      rank = lambda do |c|
        f = family(c)
        [ (f == "decl" && decl_full) ? 1 : 0,
          (f == "decl" && cells.size >= CELLS_MAX && !cells.include?(c)) ? 1 : 0,
          f == last ? 1 : 0 ]
      end
      targets.each_with_index.sort_by { |c, i| rank.call(c) + [ i ] }.map(&:first)
    end

    # True when the round wants another kind than case/declension now.
    def wants_other?(session)
      items = Array(session.respond_to?(:items) ? session.items : []).to_a
      fams = items.map { |s| family(s.rc_code) }
      fams.count("decl") >= DECL_MAX || fams.last == "decl"
    end
  end
end

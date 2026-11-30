module Grammar
  # Does a concrete item (seed or generated candidate) conform to a frames.yaml frame?
  # Same trigger kind + id, same case, shape inside the frame's gap, same kind of number cue (docs/data-formats.md 10.4).
  module FrameConformance
    module_function

    # item: { "gap" => Hash, "trigger" => {"kind","id"}, "cue_kind" => String }
    def conforms?(item, frame, lexicon)
      g = item["gap"]
      fg = frame.gap
      t = item["trigger"] || {}
      return false unless t["kind"] == frame.trigger["kind"] && t["id"] == frame.trigger["id"]
      return false unless g["case"] == fg["case"] && g["type"] == fg["type"]
      # a frame whose number is shown as a label under the gap admits an item with any textual number cue (the label is shown anyway)
      return false unless frame.number_cue["kind"] == "label" || item["cue_kind"] == frame.number_cue["kind"]

      if g["type"] == "np"
        np_conforms?(g, frame, lexicon)
      else
        return false unless g["pron_type"] == fg["pron_type"]
        return Array(fg["person"]).include?(g["person"]) if fg["person"]
        return false if fg["gn"] && !Array(fg["gn"]).include?(g["gn"]) # interrogative / man / jemand frames have no gender

        g["lemma"].nil? || Array(fg["lemma"]).empty? || Array(fg["lemma"]).include?(g["lemma"])
      end
    end

    def np_conforms?(g, frame, lexicon)
      fg = frame.gap
      det = g["det"].is_a?(Hash) ? g["det"]["type"] : g["det"]
      return false unless g["number"] == fg["number"] && Array(fg["det"]).include?(det) && Array(fg["adj_count"]).include?(Array(g["adj"]).size)

      return true if Array(fg["nouns"]).include?(g["noun"])

      noun = lexicon.noun(g["noun"]) or return false
      mass_frame = fg["det"] == [ "none" ] && g["number"] == "sg"
      return false if noun.singular_only != mass_frame

      if fg["nouns"]
        pool = fg["nouns"].filter_map { |id| lexicon.noun(id) }
        pool.any? { |n| n.sem.first == noun.sem.first }
      else
        (Array(fg["noun_sem"]) & noun.sem).any?
      end
    end

    # 15% rule: no frame may produce more than this many of an RC's n seeds.
    def share_limit(n) = [ 1, (0.15 * n).floor ].max
  end
end

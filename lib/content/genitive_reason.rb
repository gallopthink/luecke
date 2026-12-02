module Content
  # "Warum dieser Kasus?" for a genitive attribute (die Hälfte des Kuchens, der Name meines Freundes). Names the noun it belongs to;
  # never "die Lücke", never "wessen" (most heads own nothing: das Ende, die Nähe, die Hälfte).
  module GenitiveReason
    # Measure words: after them everyday German uses the same case ("eine Tasse starker Kaffee"), the genitive is old-fashioned, so such
    # a sentence cannot be a fair genitive exercise.
    MEASURES = %w[Tasse Glas Flasche Stück Teller Kilo Liter Kanne Becher Schluck Packung Dose Schüssel Löffel Scheibe Gramm Sack Kiste Eimer Portion].freeze

    module_function

    def text(head)
      return GENERIC if head.to_s.empty?

      "„#{head}“ – von wem oder wovon? Das Nomen, das „#{head}“ genauer bestimmt, steht im Genitiv."
    end

    GENERIC = "Das Nomen davor wird genauer bestimmt (von wem oder wovon?). Ein Nomen, das ein anderes so genauer bestimmt, steht im Genitiv.".freeze

    # The noun directly before the gap ("Die Aussage" -> "Aussage"), or nil.
    def head_before(before)
      word = before.to_s.split.last.to_s.delete(".,;:!?")
      word.match?(/\A\p{Lu}/) ? word : nil
    end

    def measure?(head) = MEASURES.include?(head.to_s)
  end
end

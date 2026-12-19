module Content
  # Sentences that say what a whole people, nation or religious group is like ("die Japaner seien gute Arbeiter", "Deutsche sind
  # pünktlich", "Alle Franzosen essen Schnecken"): the Tatoeba corpus has many, and they have no place in a learning app (owner,
  # 2026-12-18: "that's crap"). A sentence about one person ("Mein Nachbar ist Italiener") is fine; a group in the plural is not.
  module Stereotype
    # -er nouns look the same in singular and plural: plural only when an article, quantifier or plural verb shows it.
    # City people (Kölner, Berliner) are not on the list: the hand-written Köln sentences use them for local colour.
    ER = %w[Japaner Amerikaner Italiener Spanier Engländer Holländer Niederländer Belgier Schweizer Österreicher Norweger Isländer Iren Schotten
            Kanadier Mexikaner Brasilianer Argentinier Australier Afrikaner Europäer Asiaten Araber Iraner Iraker Syrer Ägypter Marokkaner
            Algerier Tunesier Libanesen Inder Pakistaner Indonesier Koreaner Vietnamesen Thailänder
            Ukrainer Ungarn Rumänen Bulgaren Kroaten Serben Albaner Tschechen Slowaken Litauer Letten Esten Ausländer Einwanderer Migranten
            Afroamerikaner Lateinamerikaner Südländer Nordländer Ostdeutschen Westdeutschen].freeze
    # nouns whose plural has its own form; their singular cases look the same ("einen Franzosen"), so the same cues decide
    PLURAL = %w[Deutschen Franzosen Chinesen Russen Polen Türken Briten Schweden Dänen Finnen Griechen Portugiesen Juden Muslime Moslems
                Christen Katholiken Protestanten Buddhisten Hindus Atheisten Zigeuner Roma Schwarzen Weißen Eskimos Indianer Mongolen
                Japanerinnen Deutsche Franzosen Engländerinnen Chinesinnen Russinnen Amerikanerinnen Afrikanerinnen].freeze
    # "den"/"der" are left out: "einen Franzosen", "der Deutschen Demokratischen Republik" are one person or a name
    PLURAL_CUE = /\b(die|alle|allen|viele|vielen|manche|einige|meisten|diese|solche)\s+\z/i
    PLURAL_VERB = /\A\s+(sind|waren|haben|hatten|seien|wären|essen|trinken|lieben|mögen|können|arbeiten|sprechen|gelten|sollen|wollen|
                      leben|machen|glauben|denken|halten|feiern|gehen|fahren|trinken|kochen|tragen|nehmen|hassen|verstehen|zählen)\b/xi

    module_function

    # The group noun that makes the sentence a generalisation, or nil.
    def match(text)
      text = text.to_s
      (ER + PLURAL).uniq.each do |w|
        text.to_enum(:scan, /\b#{w}\b/).each do
          m = Regexp.last_match
          return w if text[0, m.begin(0)].match?(PLURAL_CUE) || text[m.end(0)..].match?(PLURAL_VERB)
        end
      end
      nil
    end

    def match?(text) = !match(text).nil?
  end
end

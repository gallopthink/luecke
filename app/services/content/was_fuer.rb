module Content
  # "Was für ein/einen/einem …": "was für" asks what kind (or exclaims "what a …"); "für" is no preposition here and decides nothing.
  # The phrase takes the case of its role, as if the sentence were a statement (owner, 2026-12-20).
  module WasFuer
    ROLE = {
      "nom" => "„%{phrase}“ ist hier das Subjekt oder der Ausruf selbst (Das ist %{phrase}.): darum Nominativ.",
      "akk" => "Ohne „was für“ wäre „%{phrase}“ das Objekt des Verbs: darum Akkusativ.",
      "dat" => "Der Dativ kommt hier vom Verb oder von der Präposition im Satz, nicht von „für“.",
      "gen" => "Der Genitiv kommt hier vom Wort davor, nicht von „für“."
    }.freeze

    module_function

    def why(kase, phrase, _after = nil)
      role = ROLE[kase.to_s] or return nil
      "„Was für …“ fragt nach der Art (Was für ein Tag! Was für einen Garten hast du?). „für“ ist hier keine Präposition und bestimmt den Fall nicht. " +
        format(role, phrase: phrase)
    end
  end
end

module Grammar
  # The forms of "werden" (the verb drill): present, Präteritum, Konjunktiv II and the two participles.
  # Pure data; the Inflector builds verb gaps from it and KnownForms indexes every form (so a real werden form is never forgiven as a typo).
  module VerbForms
    LEMMA = "werden".freeze
    PERSONS = %w[1sg 2sg 3sg 1pl 2pl 3pl].freeze
    FINITE = %w[praes praet konj2].freeze
    PARTICIPLES = %w[part_voll part_passiv].freeze
    FORM_KEYS = (FINITE + PARTICIPLES).freeze

    TABLE = {
      "praes" => { "1sg" => "werde", "2sg" => "wirst", "3sg" => "wird", "1pl" => "werden", "2pl" => "werdet", "3pl" => "werden" },
      "praet" => { "1sg" => "wurde", "2sg" => "wurdest", "3sg" => "wurde", "1pl" => "wurden", "2pl" => "wurdet", "3pl" => "wurden" },
      "konj2" => { "1sg" => "würde", "2sg" => "würdest", "3sg" => "würde", "1pl" => "würden", "2pl" => "würdet", "3pl" => "würden" },
      "part_voll" => "geworden",
      "part_passiv" => "worden"
    }.freeze

    module_function

    def finite?(form) = FINITE.include?(form)

    # -> the surface form, or nil when the combination does not exist.
    def form(verb_form, person = nil)
      entry = TABLE[verb_form.to_s]
      return entry if entry.is_a?(String)

      entry && entry[person.to_s]
    end

    # [[surface, verb_form, person-or-nil], ...] for the reverse index
    def all
      FINITE.flat_map { |f| PERSONS.map { |p| [ TABLE[f][p], f, p ] } } + PARTICIPLES.map { |f| [ TABLE[f], f, nil ] }
    end
  end
end

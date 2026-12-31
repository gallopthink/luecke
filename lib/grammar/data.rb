require "yaml"

module Grammar
  # Locate and read the YAML/text files of data/grammar (docs/data-formats.md section 0).
  # Pure Ruby: no Rails constants. GRAMMAR_DATA_DIR overrides the folder.
  module Data
    SUPPORTED_VERSION = 1
    CEFR = %w[A1 A2 B1 B2 C1 C2].freeze
    CASES = %w[nom akk dat gen].freeze
    GNS = %w[m f n pl].freeze
    DET_TYPES = %w[def indef neg poss dem none].freeze
    DECLS = %w[weak strong mixed].freeze
    # Word order (Satzbau): verb last after a conjunction / a question word / in a verb group, verb second after a fronted element, verb bracket.
    ORDER_KINDS = %w[ns_konj ns_w ns_gruppe v2 klammer frage nicht mittelfeld relativ zu_inf ersatzinf ns_ersatz ns_vorfeld verschachtelt tekamolo je_desto konditional partizip].freeze
    # Choosing the preposition (Präpositionen): place (wo / wohin / woher), time (point / span), verb + fixed preposition, da-/wo-words.
    PREP_KINDS = %w[ort_wo ort_wohin ort_woher zeit_punkt zeit_dauer verb_akk verb_dat da fest_akk fest_dat fest_gen].freeze
    # preposition + definite article in one word: the article's case is fixed by the contraction
    CONTRACTIONS = { "am" => %w[an dat], "im" => %w[in dat], "zum" => %w[zu dat], "zur" => %w[zu dat], "beim" => %w[bei dat], "vom" => %w[von dat],
                     "ins" => %w[in akk], "ans" => %w[an akk], "aufs" => %w[auf akk] }.freeze
    PRON_TYPES = %w[personal reflexive relative possessive demonstrative interrogative indefinite].freeze
    # indefinite pronouns and the rule-context group (taxonomy attr "phenomenon") each belongs to
    INDEF_GROUPS = { "man" => "indef_man", "jemand" => "indef_jemand", "niemand" => "indef_jemand", "einer" => "indef_einer", "keiner" => "indef_einer" }.freeze
    PERSONS = %w[1sg 2sg 3sg_m 3sg_f 3sg_n 1pl 2pl 3pl formal].freeze
    PHENOMENA = %w[plural_formation dat_pl_n gen_sg_s n_declension].freeze
    PLURAL_CLASSES = %w[e umlaut_e er umlaut_er n en nen s zero umlaut irregular].freeze
    REGISTERS = %w[informal neutral formal].freeze
    WORD_CLASSES = %w[art adj noun pron].freeze

    class << self
      def dir
        ENV["GRAMMAR_DATA_DIR"].to_s.empty? ? File.expand_path("../../data/grammar", __dir__) : File.expand_path(ENV["GRAMMAR_DATA_DIR"])
      end

      def path(name, dir: nil)
        File.join(dir || self.dir, name)
      end

      # name: "lexicon" or "lexicon.yaml" or "rulecards/ART.DAT.yml". Returns a Hash with string keys.
      def load(name, dir: nil)
        file = path(name.to_s.match?(/\.ya?ml\z/) ? name.to_s : "#{name}.yaml", dir: dir)
        raise DataError, [ "#{file}: file not found" ] unless File.file?(file)

        data = begin
          YAML.safe_load_file(file, aliases: true)
        rescue Psych::Exception => e
          raise DataError, [ "#{File.basename(file)}: YAML error: #{e.message}" ]
        end
        raise DataError, [ "#{File.basename(file)}: top level must be a mapping" ] unless data.is_a?(Hash)
        unless data["version"] == SUPPORTED_VERSION
          raise DataError, [ "#{File.basename(file)}: unsupported version #{data['version'].inspect} (expected #{SUPPORTED_VERSION})" ]
        end

        data
      end

      # Plain text list: one entry per line, # comments, blank lines skipped.
      def lines(name, dir: nil)
        file = path(name, dir: dir)
        raise DataError, [ "#{file}: file not found" ] unless File.file?(file)

        File.readlines(file, chomp: true, encoding: "UTF-8").map(&:strip).reject { |l| l.empty? || l.start_with?("#") }
      end

      # Unknown keys and missing required keys are errors (docs/data-formats.md section 0.4).
      def check_keys(hash, where:, required: [], optional: [], errors:)
        unless hash.is_a?(Hash)
          errors << "#{where}: expected a mapping, got #{hash.class}"
          return false
        end
        (required - hash.keys).each { |k| errors << "#{where}: missing key `#{k}`" }
        (hash.keys - required - optional).each { |k| errors << "#{where}: unknown key `#{k}`" }
        true
      end

      def check_in(value, allowed, where:, key:, errors:)
        errors << "#{where}: #{key} #{value.inspect} not in #{allowed.join('/')}" unless allowed.include?(value)
      end

      def as_list(value)
        value.is_a?(Array) ? value : [ value ]
      end

      def deep_freeze(obj)
        case obj
        when Hash then obj.each { |k, v| deep_freeze(k); deep_freeze(v) }
        when Array then obj.each { |v| deep_freeze(v) }
        end
        obj.freeze
      end
    end
  end
end

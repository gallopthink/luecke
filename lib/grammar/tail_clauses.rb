module Grammar
  # Tail clauses of the number-forced frames (data/grammar/tail_clauses.yaml, generated from the linguist's bank): the clause that refers back to
  # the gap noun (", denn er ist sehr nett" / ", der sehr nett ist"), with the semantic classes of nouns it suits.
  class TailClauses
    Clause = Struct.new(:cefr, :pre, :verb_sg, :verb_pl, :sems, :generic, :life_sems, keyword_init: true) do
      def suits?(noun) = sems.nil? || sems.include?(noun.sem.first)
      def generic? = generic == true
      # true when the real-life frame bank uses this clause for the noun's class (tone is already chosen by the frame's slot options)
      def life_for?(noun) = !life_sems.nil? && (life_sems & noun.sem).any?

      # The word sequences that make the clause recognisable in a sentence: ", denn er ist sehr nett" (A1/A2) or ", der sehr nett ist" (B1+).
      def phrases = [ "#{verb_sg} #{pre}", "#{verb_pl} #{pre}", "#{pre} #{verb_sg}", "#{pre} #{verb_pl}" ]
    end

    attr_reader :clauses

    def self.load(dir: nil) = new(Data.load("tail_clauses", dir: dir))

    def initialize(raw)
      errors = []
      Data.check_keys(raw, where: "tail_clauses.yaml", required: %w[version tails], errors: errors)
      @clauses = Array(raw["tails"]).map do |h|
        Data.check_keys(h, where: "tail_clauses.yaml", required: %w[cefr pre verb_sg verb_pl sems generic], optional: %w[life_sems], errors: errors)
        Clause.new(cefr: h["cefr"], pre: h["pre"], verb_sg: h["verb_sg"], verb_pl: h["verb_pl"], sems: h["sems"]&.freeze, generic: h["generic"], life_sems: h["life_sems"]&.freeze)
      end.freeze
      raise DataError, errors unless errors.empty?
    end

    # The clause a finished sentence uses, if any (longest "<verb> <pre>" match wins).
    def find_in(text)
      t = text.to_s
      clauses.select { |c| c.phrases.any? { |ph| t.include?(ph) } }.max_by { |c| c.pre.size }
    end
  end
end

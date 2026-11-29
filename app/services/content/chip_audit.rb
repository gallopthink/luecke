module Content
  # Owner rule (A-37/A-38): the determiner chip is always the plain nominative singular of the noun's own gender (der Sofa is wrong, das Sofa is
  # right), and every stored chip list equals what the engine derives. Returns the offending rows; empty means clean.
  class ChipAudit
    NOM = { "m" => { "def" => "der", "indef" => "ein" }, "f" => { "def" => "die", "indef" => "eine" }, "n" => { "def" => "das", "indef" => "ein" } }.freeze

    def self.call(scope = Exercise.all, registry: Grammar::Registry.current) = new(scope, registry).call

    def initialize(scope, registry)
      @scope = scope
      @registry = registry
    end

    def call
      bad = []
      @scope.find_each do |ex|
        derived = begin; @registry.inflector.inflect(ex.gap).chips; rescue Grammar::InflectionError => e; bad << [ ex.id, ex.source_ref, "#{e.message}: #{ex.gap.inspect}" ]; next; end
        bad << [ ex.id, ex.source_ref, "stored #{ex.chips.inspect} != engine #{derived.inspect}" ] if ex.chips.sort != derived.sort
        gender_problem(ex)&.then { |msg| bad << [ ex.id, ex.source_ref, msg ] }
      end
      bad
    end

    private

    def gender_problem(ex)
      gap = ex.gap
      return unless gap.is_a?(Hash) && gap["noun"] && gap.dig("det", "type").to_s.in?(%w[def indef])

      noun = @registry.lexicon.noun(gap["noun"]) or return
      gender = noun.respond_to?(:gender) ? noun.gender : noun["gender"]
      want = NOM.dig(gender, gap.dig("det", "type"))
      "chip #{ex.chips.first.inspect} but #{gap["noun"]} (#{gender}) needs #{want.inspect}" if want && ex.chips.first != want
    end
  end
end

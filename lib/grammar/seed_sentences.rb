module Grammar
  # The verified starter pool and golden test set (data/grammar/seed_sentences.yaml).
  class SeedSentences
    Seed = Struct.new(:id, :sentence, :gap, :answers, :chips, :rc, :primary, :trigger, :cefr, :domain, :register,
                      :number_forced_by, :frame, :lemmas, :notes, keyword_init: true) do
      def sentence_before = sentence.split("___", 2).first.to_s.rstrip
      def sentence_after = sentence.split("___", 2).last.to_s.lstrip
    end
    KEYS = %w[id sentence gap answers chips rc primary trigger cefr domain register number_forced_by frame lemmas notes].freeze
    REQ = %w[id sentence gap answers rc primary trigger cefr domain register number_forced_by frame].freeze

    attr_reader :seeds

    # The main bank plus the verb drill's seeds (data/grammar/verb_seeds.yaml, written by script/grammar/verb_seeds.py) and the word-order seeds.
    def self.load(dir: nil)
      raw = Data.load("seed_sentences", dir: dir)
      verbs = Data.load("verb_seeds", dir: dir)
      order = (Data.load("order_seeds", dir: dir) rescue { "sentences" => [] }) # word order (Satzbau), script/grammar/order_seeds.py
      prep = (Data.load("prep_seeds", dir: dir) rescue { "sentences" => [] }) # choosing the preposition, script/grammar/prep_seeds.rb
      new(raw.merge("sentences" => Array(raw["sentences"]) + Array(verbs["sentences"]) + Array(order["sentences"]) + Array(prep["sentences"])))
    end

    def initialize(raw)
      errors = []
      Data.check_keys(raw, where: "seed_sentences.yaml", required: %w[version sentences], errors: errors)
      @seeds = Array(raw["sentences"]).map { |h| build(h, errors) }.compact
      @by_id = {}
      @seeds.each do |s|
        errors << "seed_sentences.yaml: duplicate id #{s.id}" if @by_id.key?(s.id)
        @by_id[s.id] = s
      end
      raise DataError, errors unless errors.empty?

      @seeds.freeze
    end

    def find(id) = @by_id[id]

    def all = @seeds

    def for_rc(code) = @seeds.select { |s| s.rc.include?(code) }

    private

    def build(h, errors)
      where = "seed_sentences.yaml #{h.is_a?(Hash) ? h['id'] : '?'}"
      return nil unless Data.check_keys(h, where: where, required: REQ, optional: KEYS - REQ, errors: errors)

      errors << "#{where}: sentence needs exactly one ___" unless h["sentence"].to_s.scan("___").size == 1
      errors << "#{where}: space before punctuation" if h["sentence"].to_s.match?(/\s[.,!?;:]/)
      errors << "#{where}: primary #{h['primary']} not in rc" unless Array(h["rc"]).include?(h["primary"])
      Data.check_in(h["cefr"], Data::CEFR, where: where, key: "cefr", errors: errors)
      Seed.new(id: h["id"], sentence: h["sentence"], gap: h["gap"], answers: h["answers"], chips: h["chips"], rc: h["rc"], primary: h["primary"],
               trigger: h["trigger"], cefr: h["cefr"], domain: h["domain"], register: h["register"], number_forced_by: h["number_forced_by"],
               frame: h["frame"], lemmas: h["lemmas"] || [], notes: h["notes"])
    end
  end
end

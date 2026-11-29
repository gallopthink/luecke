module Grammar
  # Content domains, registers, vocabulary ceiling, cliche and sensitive-content policy (topics.yaml).
  class Topics
    Domain = Struct.new(:id, :title_de, :group, :work_related, :cefr_min, :weight, :prompt_hint, keyword_init: true)

    attr_reader :domains, :registers, :work_share_target, :cliche_lemmas, :cliche_max_share, :banned_topics,
                :blocked_terms, :gap_extra_levels

    def self.load(dir: nil) = new(Data.load("topics", dir: dir))

    def initialize(raw)
      errors = []
      Data.check_keys(raw, where: "topics.yaml", required: %w[version work_share_target registers domains vocab_ceiling cliche_policy blocked_terms], errors: errors)
      @work_share_target = raw["work_share_target"].to_f
      @registers = raw["registers"]
      @domains = Array(raw["domains"]).map do |h|
        Data.check_keys(h, where: "topics domain #{h.is_a?(Hash) ? h['id'] : '?'}", required: %w[id title_de group work_related cefr_min weight prompt_hint], errors: errors)
        Data.check_in(h["cefr_min"], Data::CEFR, where: "topics domain #{h['id']}", key: "cefr_min", errors: errors)
        Domain.new(id: h["id"], title_de: h["title_de"], group: h["group"], work_related: h["work_related"] ? true : false,
                   cefr_min: h["cefr_min"], weight: h["weight"].to_f, prompt_hint: h["prompt_hint"])
      end
      @domain_by_id = @domains.to_h { |d| [ d.id, d ] }
      ceiling = raw["vocab_ceiling"] || {}
      @gap_extra_levels = ceiling["gap_extra_levels"].to_i
      @ceiling = Data::CEFR.to_h { |c| [ c, ceiling[c] ] }
      @ceiling.each { |c, v| errors << "topics.yaml: vocab_ceiling.#{c} missing" if v.nil? }
      cp = raw["cliche_policy"] || {}
      @cliche_max_share = cp["max_share"].to_f
      @cliche_lemmas = Array(cp["lemmas"])
      @banned_frames = Array(cp["banned_frames"]).map do |re|
        Regexp.new(re.to_s, Regexp::IGNORECASE)
      rescue RegexpError => e
        errors << "topics.yaml: bad banned_frames regex #{re.inspect}: #{e.message}"
        nil
      end.compact
      @banned_topics = Array(cp["banned_topics"])
      @blocked_terms = Array(raw["blocked_terms"]).map { |t| t.to_s.downcase }
      raise DataError, errors unless errors.empty?
    end

    def domain(id) = @domain_by_id[id]

    def domain!(id) = @domain_by_id.fetch(id) { raise KeyError, "unknown domain #{id.inspect}" }

    def cliche?(lemma) = @cliche_lemmas.include?(lemma)

    # sentence: the full sentence (any case); matched case-insensitively against the banned patterns.
    def banned_frame?(sentence)
      s = sentence.to_s.downcase
      @banned_frames.any? { |re| re.match?(s) }
    end

    def blocked_term?(sentence)
      s = sentence.to_s.downcase
      @blocked_terms.find { |t| s.include?(t) }
    end

    # Highest CEFR level allowed for lexicon words outside the gap for an exercise of this level.
    def vocab_ceiling(cefr) = @ceiling.fetch(cefr)

    def work_domains = @domains.select(&:work_related)
  end
end

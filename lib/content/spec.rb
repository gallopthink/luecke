require "digest"
require "json"

module Content
  # Generation spec (docs/02-architecture.md 4.1): what a batch of candidates must satisfy. Immutable value object.
  class Spec
    LEXICAL_DEFAULTS = { "noun_ids" => nil, "adjectives" => nil, "max_cefr" => nil, "gap_extra_levels" => 1, "banned_lemmas" => [], "banned_frame_ids" => [] }.freeze
    ATTRS = %i[rc_codes primary_rc cefr domain register frame_id gap_shape lexical count seed].freeze

    attr_reader(*ATTRS)

    def self.from_h(h)
      h = h.to_h.transform_keys(&:to_s)
      new(rc_codes: h["rc_codes"], primary_rc: h["primary_rc"], cefr: h["cefr"], domain: h["domain"], register: h["register"],
          frame_id: h["frame_id"], gap_shape: h["gap_shape"], lexical: h["lexical"] || {}, count: h["count"] || 1, seed: h["seed"] || 0)
    end

    def initialize(rc_codes:, cefr:, primary_rc: nil, domain: nil, register: nil, frame_id: nil, gap_shape: nil, lexical: {}, count: 1, seed: 0)
      @rc_codes = Array(rc_codes).map(&:to_s).freeze
      raise ArgumentError, "spec needs at least one rule-context" if @rc_codes.empty?

      @primary_rc = (primary_rc || @rc_codes.first).to_s
      raise ArgumentError, "primary_rc must be in rc_codes" unless @rc_codes.include?(@primary_rc)

      @cefr = cefr.to_s
      raise ArgumentError, "unknown cefr #{cefr.inspect}" unless Grammar::Data::CEFR.include?(@cefr)

      @domain = domain
      @register = register
      @frame_id = frame_id
      @gap_shape = gap_shape
      lex = LEXICAL_DEFAULTS.merge(lexical.to_h.transform_keys(&:to_s))
      lex["max_cefr"] ||= @cefr
      lex["banned_lemmas"] = Array(lex["banned_lemmas"]).map(&:to_s).sort.freeze
      lex["banned_frame_ids"] = Array(lex["banned_frame_ids"]).map(&:to_s).sort.freeze
      @lexical = lex.freeze
      @count = Integer(count)
      raise ArgumentError, "count must be positive" unless @count.positive?

      @seed = Integer(seed)
      freeze
    end

    def to_h
      { "rc_codes" => rc_codes, "primary_rc" => primary_rc, "cefr" => cefr, "domain" => domain, "register" => register, "frame_id" => frame_id,
        "gap_shape" => gap_shape, "lexical" => lexical, "count" => count, "seed" => seed }
    end

    def digest = Digest::SHA256.hexdigest(JSON.generate(to_h))

    def with(**changes) = self.class.from_h(to_h.merge(changes.transform_keys(&:to_s)))

    def ==(other) = other.is_a?(Spec) && to_h == other.to_h

    alias_method :eql?, :==

    def hash = to_h.hash
  end
end

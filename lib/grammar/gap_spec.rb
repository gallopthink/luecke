module Grammar
  # Value object for a gap (docs/data-formats.md section 9, `gap:`). Immutable; `parse` accepts string or symbol keys.
  class GapSpec
    class Invalid < StandardError; end

    attr_reader :type, :verb_form, :kase, :number, :det_type, :det_lemma, :adj, :noun, :pron_type, :person, :gn, :lemma, :order_kind, :words, :alts

    def self.parse(input)
      return input if input.is_a?(GapSpec)

      h = (input || {}).to_h.transform_keys(&:to_s)
      new(h)
    end

    def initialize(h)
      @type = h["type"].to_s
      @kase = h["case"].to_s
      raise Invalid, "gap.type must be np, pron, verb or order (got #{h['type'].inspect})" unless %w[np pron verb order].include?(@type)

      if verb?
        parse_verb(h)
      elsif order?
        parse_order(h)
      else
        raise Invalid, "gap.case must be one of #{Data::CASES.join('/')} (got #{h['case'].inspect})" unless Data::CASES.include?(@kase)

        np? ? parse_np(h) : parse_pron(h)
      end
      freeze
    end

    def np? = type == "np"

    def pron? = type == "pron"

    def verb? = type == "verb"

    # Word order (Satzbau): the gap is a whole clause, its words are the chips, the learner puts them in order.
    def order? = type == "order"

    def plural? = np? && number == "pl"

    def with(**changes)
      self.class.new(to_h.merge(changes.transform_keys(&:to_s)))
    end

    def to_h
      if verb?
        h = { "type" => "verb", "lemma" => lemma, "verb_form" => verb_form }
        h["person"] = person if person
        h
      elsif order?
        h = { "type" => "order", "kind" => order_kind, "words" => words }
        h["alts"] = alts unless alts.empty?
        h
      elsif np?
        det = { "type" => det_type }
        det["lemma"] = det_lemma if det_lemma
        { "type" => "np", "case" => kase, "number" => number, "det" => det, "adj" => adj, "noun" => noun }
      else
        h = { "type" => "pron", "pron_type" => pron_type, "case" => kase }
        h["person"] = person if person
        h["gn"] = gn if gn
        h["lemma"] = lemma if lemma
        h
      end
    end

    def ==(other) = other.is_a?(GapSpec) && to_h == other.to_h

    alias_method :eql?, :==

    def hash = to_h.hash

    private

    def parse_np(h)
      @number = h["number"].to_s
      raise Invalid, "np gap.number must be sg or pl" unless %w[sg pl].include?(@number)

      det = h["det"] || { "type" => "none" }
      det = det.transform_keys(&:to_s) if det.is_a?(Hash)
      det = { "type" => det.to_s } unless det.is_a?(Hash)
      @det_type = det["type"].to_s
      @det_lemma = det["lemma"]&.to_s
      raise Invalid, "gap.det.type #{@det_type.inspect} invalid" unless Data::DET_TYPES.include?(@det_type)
      raise Invalid, "det type #{@det_type} needs a lemma" if %w[poss dem].include?(@det_type) && @det_lemma.nil?

      @adj = Array(h["adj"]).map(&:to_s).freeze
      raise Invalid, "at most 2 adjectives" if @adj.size > 2

      @noun = h["noun"]&.to_s
      raise Invalid, "np gap needs a noun" if @noun.nil? || @noun.empty?
    end

    def parse_order(h)
      @order_kind = h["kind"].to_s
      raise Invalid, "order gap.kind must be one of #{Data::ORDER_KINDS.join('/')}" unless Data::ORDER_KINDS.include?(@order_kind)

      @words = Array(h["words"]).map(&:to_s).freeze
      raise Invalid, "order gap needs 2 to 8 words" unless (2..8).cover?(@words.size) && @words.none?(&:empty?)

      @alts = Array(h["alts"]).map { |a| Array(a).map(&:to_s).freeze }.freeze
      @alts.each { |a| raise Invalid, "order gap alternative must use the same words" unless a.sort == @words.sort }
      @kase = ""
    end

    def parse_verb(h)
      @lemma = h["lemma"].to_s
      raise Invalid, "verb gap.lemma must be #{VerbForms::LEMMA}" unless @lemma == VerbForms::LEMMA

      @verb_form = h["verb_form"].to_s
      raise Invalid, "gap.verb_form must be one of #{VerbForms::FORM_KEYS.join('/')}" unless VerbForms::FORM_KEYS.include?(@verb_form)

      @kase = ""
      if VerbForms.finite?(@verb_form)
        @person = h["person"]&.to_s
        raise Invalid, "finite verb gap needs a person (#{VerbForms::PERSONS.join('/')})" unless VerbForms::PERSONS.include?(@person)
      end
    end

    def parse_pron(h)
      @pron_type = h["pron_type"].to_s
      raise Invalid, "gap.pron_type invalid (#{h['pron_type'].inspect})" unless Data::PRON_TYPES.include?(@pron_type)

      @person = h["person"]&.to_s
      @gn = h["gn"]&.to_s
      @lemma = h["lemma"]&.to_s
      case @pron_type
      when "personal", "reflexive"
        raise Invalid, "#{@pron_type} pronoun needs a person" unless Data::PERSONS.include?(@person)
      when "relative", "demonstrative"
        raise Invalid, "#{@pron_type} pronoun needs gn" unless Data::GNS.include?(@gn)
      when "possessive"
        raise Invalid, "possessive pronoun needs lemma and gn" unless @lemma && Data::GNS.include?(@gn)
      when "indefinite"
        raise Invalid, "indefinite pronoun needs a lemma (#{Data::INDEF_GROUPS.keys.join('/')})" unless Data::INDEF_GROUPS.key?(@lemma)
        raise Invalid, "#{@lemma} needs gn" if %w[einer keiner].include?(@lemma) && !Data::GNS.include?(@gn)
        # nominative man / jemand / niemand is the word itself: nothing to decide, so no rule-context and no gap
        raise Invalid, "#{@lemma} has no gap in the nominative" if @kase == "nom" && %w[man jemand niemand].include?(@lemma)
      end
    end
  end
end

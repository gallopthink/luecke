module Grammar
  # Closed cue vocabulary for the number-reading check (data/grammar/number_cues.yaml, docs/data-formats.md section 10.2).
  class NumberCues
    attr_reader :verbs_sg, :verbs_pl, :ambiguous_verbs, :numerals, :quantifiers, :coordination_pl, :relative, :personal, :conjunctions,
                :warnings

    def self.load(dir: nil) = new(Data.load("number_cues", dir: dir))

    def initialize(raw)
      errors = []
      @warnings = []
      Data.check_keys(raw, where: "number_cues.yaml", required: %w[version verb_agreement numerals quantifiers coordination antecedent_markers], errors: errors)
      va = raw["verb_agreement"] || {}
      @ambiguous_verbs = Array(va["ambiguous_forms"]).to_set
      @verbs_sg = (Array(va["sg"]).to_set - @ambiguous_verbs).freeze
      @verbs_pl = (Array(va["pl"]).to_set - @ambiguous_verbs).freeze
      both = @verbs_sg & @verbs_pl
      errors << "number_cues.yaml: verb forms in both sg and pl: #{both.to_a.first(5).join(', ')}" if both.any?
      @numerals = { "sg" => Array(raw.dig("numerals", "sg")).to_set, "pl" => Array(raw.dig("numerals", "pl")).to_set }.freeze
      sg_q = Array(raw.dig("quantifiers", "sg")).to_set
      ambiguous_q = sg_q & %w[kein keine keinen keinem keiner keines].to_set
      @warnings << "number_cues.yaml: kein/keine must not be a cue (ignored): #{ambiguous_q.to_a.join(', ')}" if ambiguous_q.any?
      @quantifiers = { "sg" => (sg_q - ambiguous_q), "pl" => Array(raw.dig("quantifiers", "pl")).to_set }.freeze
      @coordination_pl = Array(raw.dig("coordination", "pl")).to_set
      am = raw["antecedent_markers"] || {}
      @relative = am["relative"] || {}
      @personal = am["personal"] || {}
      @conjunctions = Array(am["conjunctions"]).to_set
      %w[m f n pl].each do |gn|
        errors << "number_cues.yaml: antecedent_markers.relative.#{gn} missing" unless @relative[gn]
        errors << "number_cues.yaml: antecedent_markers.personal.#{gn} missing" unless @personal[gn]
      end
      raise DataError, errors unless errors.empty?
    end

    def verb_number(form)
      f = form.to_s.downcase
      return "sg" if @verbs_sg.include?(f)
      return "pl" if @verbs_pl.include?(f)

      nil
    end
  end
end

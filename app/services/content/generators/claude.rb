module Content
  module Generators
    # Claude as sentence generator (ADR-7): Net::HTTP, forced tool call for structured output, frame as prompt skeleton,
    # reservation before every call. Output is only ever a CANDIDATE: the Inflector derives answers and tags.
    class Claude < Base
      class Error < StandardError; end

      def initialize(client: nil, budget: Budget.new, registry: Grammar::Registry.current, view: PoolView.new, settings: Settings.current)
        @settings = settings
        @client = client || Client.new(settings: settings)
        @budget = budget
        @registry = registry
        @view = view
      end

      def provider = :claude

      def model = @settings.dig(:claude, :model)

      def generate(spec)
        frame = @registry.frames.find(spec.frame_id.to_s) or raise ArgumentError, "the Claude generator is frame-driven: spec.frame_id is required"
        prompt = Prompt.build(spec, frame, registry: @registry, recent: recent_sentences(spec))
        max = @settings.dig(:claude, :max_tokens)
        estimate = @budget.estimate_micros(model, prompt_chars: prompt[:system].size + prompt[:user].size + Schema.tool.to_json.size, max_output_tokens: max)
        # No key, no reservation: nothing can be billed, so nothing is reserved (and nothing is kept).
        raise Client::Unauthorized, "ANTHROPIC_API_KEY is not set" unless @client.available?

        runs = []
        reserve = lambda do |&attempt|
          response = nil
          runs << @budget.with_reservation(kind: "generate", model: model, estimate_micros: estimate, rule_context: ::RuleContext.find_by(code: spec.primary_rc),
                                           spec: spec, requested: spec.count, release_on: Client.unbilled) { response = attempt.call; response.usage }
          response
        end
        response = @client.call(model: model, system: prompt[:system], user: prompt[:user], tool: Schema.tool, max_tokens: max, reserve: reserve)
        GenerationResult.new(candidates: candidates_from(response.input, spec, frame), usage: response.usage, cost_micros: runs.sum(&:cost_micros), raw_ref: response.id,
                             provider: :claude, model: model)
      end

      private

      def recent_sentences(spec)
        @view.items_for_rc(spec.primary_rc).first(8).map { |i| i[:text] }
      end

      def candidates_from(input, spec, frame)
        Array(input.is_a?(Hash) ? input["sentences"] : nil).filter_map do |h|
          next unless h.is_a?(Hash)

          h = h.transform_keys(&:to_s)
          answer = h["answer"].to_s.strip
          Candidate.new(
            sentence_before: h["sentence_before"], sentence_after: h["sentence_after"].to_s, gap: normalize_gap(h["gap"]),
            claimed_answers: answer.empty? ? [] : [ answer ], trigger: h["trigger"], lemmas: Array(h["lemmas"]).map(&:to_s), frame_id: h["frame_id"] || frame.id,
            number_cue: h["number_cue"], cefr: h["cefr"] || spec.cefr, domain: h["domain"] || spec.domain, register: h["register"] || spec.register,
            claimed_primary: spec.primary_rc, source_meta: { "provider" => "claude", "spec" => spec.digest }
          )
        end
      end

      def normalize_gap(gap)
        return gap unless gap.is_a?(Hash)

        gap = gap.transform_keys(&:to_s)
        gap["adj"] = Array(gap["adj"]) if gap.key?("adj")
        gap.compact
      end
    end
  end
end

module Content
  module Generators
    class Claude
      # Independent second pass (validator 10): a separate prompt that sees the finished sentence and the computed answer.
      # Costs money, so it reserves budget like every other call and is skipped when the budget or the key is missing.
      class Verifier
        SYSTEM = <<~TXT.freeze
          You are a strict native-speaker reviewer of German exercises. You judge ONE gap-fill sentence. Judge only the facts, do not be polite.
          Answer by calling submit_verdict. other_valid_answers lists every different gap filling (other case, other number, other determiner) that would also be
          grammatical and natural in the sentence; the intended answer must not be listed there.
        TXT

        attr_reader :cost_micros, :calls

        def initialize(client: nil, budget: Budget.new, settings: Settings.current)
          @cost_micros = 0
          @calls = 0
          @settings = settings
          @client = client || Client.new(settings: settings)
          @budget = budget
        end

        def model = @settings.dig(:claude, :verifier_model)

        def call(candidate, derived)
          user = <<~TXT
            Sentence with gap: #{candidate.sentence_with_gap}
            Intended answer: #{derived[:answers].first}
            Target level: #{candidate.cefr}
            Judge: grammatical (with the intended answer, the sentence is correct German), natural (a native speaker could say it),
            unambiguous (no other case, number or determiner choice would also be correct), level_ok (vocabulary suits #{candidate.cefr}).
          TXT
          max = @settings.dig(:claude, :verify_max_tokens)
          estimate = @budget.estimate_micros(model, prompt_chars: SYSTEM.size + user.size, max_output_tokens: max)
          raise Client::Unauthorized, "ANTHROPIC_API_KEY is not set" unless @client.available?

          reserve = lambda do |&attempt|
            response = nil
            run = @budget.with_reservation(kind: "verify", model: model, estimate_micros: estimate, requested: 1, release_on: Client.unbilled) do
              response = attempt.call
              response.usage
            end
            @cost_micros += run.cost_micros
            response
          end
          response = @client.call(model: model, system: SYSTEM, user: user, tool: Schema.verifier_tool, max_tokens: max, reserve: reserve)
          @calls += 1
          response.input
        end
      end
    end
  end
end

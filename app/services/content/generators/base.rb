module Content
  module Generators
    GenerationResult = Struct.new(:candidates, :usage, :cost_micros, :raw_ref, :provider, :model, :notes, keyword_init: true) do
      def initialize(**kw)
        super
        self.candidates ||= []
        self.usage ||= { input_tokens: 0, output_tokens: 0 }
        self.cost_micros ||= 0
        self.notes ||= []
      end
    end

    # Interface: generate(spec) -> GenerationResult. Generators never validate; the Pipeline does.
    class Base
      def generate(_spec) = raise(NotImplementedError)

      def provider = raise(NotImplementedError)

      def model = nil
    end
  end
end

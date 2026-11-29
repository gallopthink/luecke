module Content
  # One check per validator, in the order of docs/02-architecture.md 6.7. Each returns a Result; the Pipeline stops at the first failure.
  module Validators
    Result = Struct.new(:name, :ok, :reason, :details, keyword_init: true) do
      def ok? = ok

      def to_h = { "name" => name, "ok" => ok, "reason" => reason, "details" => details }.compact
    end

    # What a validator may look at. `view` answers pool questions (duplicates, quota); `verifier` is the second pass.
    Context = Struct.new(:registry, :spec, :source, :view, :verifier, :settings, :derived, keyword_init: true) do
      def initialize(**kw)
        super
        self.registry ||= Grammar::Registry.current
        self.view ||= EmptyView.new
        self.settings ||= Content::Settings.current
        self.derived ||= {}
        self.source = source&.to_sym || :claude
      end

      def inflector = registry.inflector
      def lexicon = registry.lexicon
      def lvl(cefr) = Grammar::Data::CEFR.index(cefr)
    end

    # A pool with nothing in it (unit tests, first batch).
    class EmptyView
      def digest?(_digest) = false
      def text_digest?(_digest, _rc_code = nil) = false
      def items_for_rc(_code) = []
      def frame_counts(_code) = {}
    end

    module_function

    def pass(name, **details) = Result.new(name: name, ok: true, details: details.presence)

    def fail!(name, reason, **details) = Result.new(name: name, ok: false, reason: reason.to_s, details: details.presence)
  end
end

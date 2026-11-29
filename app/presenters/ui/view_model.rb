module Ui
  # Base class of the screen view models the Hotwire views render (see app/presenters/README.md).
  #
  # A view model is a keyword-initialised, read-only bag of the attributes a screen needs. Attributes that carry API
  # payloads (Item, Feedback, Recap, MasteryMap, Leaderboard, Group, RuleCard, ...) keep exactly the JSON shape of
  # docs/openapi.yaml, as nested hashes with indifferent access, so controllers can pass the API presenters' output
  # straight through and the web UI and the JSON API can never drift apart.
  #
  #   class Ui::ExampleScreen < Ui::ViewModel
  #     attribute :title, default: ""        # String
  #     attribute :entries, default: -> { [] }
  #   end
  class ViewModel
    class << self
      def attribute(name, default: nil)
        own_attributes[name.to_sym] = default
        define_method(name) { @values.fetch(name.to_sym) }
      end

      def attributes
        parent = superclass.respond_to?(:attributes) ? superclass.attributes : {}
        parent.merge(own_attributes)
      end

      private

      def own_attributes = (@own_attributes ||= {})
    end

    def initialize(**given)
      unknown = given.keys.map(&:to_sym) - self.class.attributes.keys
      raise ArgumentError, "unknown attribute(s) for #{self.class.name}: #{unknown.join(', ')}" if unknown.any?

      @values = self.class.attributes.to_h do |name, default|
        value = given.key?(name) ? given[name] : (default.respond_to?(:call) ? default.call : default)
        [ name, Ui.indifferent(value) ]
      end.freeze
    end

    def to_h = @values.dup

    def ==(other) = other.class == self.class && other.to_h == to_h
  end

  # Recursively wraps hashes (also inside arrays) so views can read `payload[:key]` and `payload["key"]` alike.
  def self.indifferent(value)
    case value
    when Hash then value.with_indifferent_access
    when Array then value.map { |item| indifferent(item) }
    else value
    end
  end
end

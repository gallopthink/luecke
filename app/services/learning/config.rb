module Learning
  # The shipped parameters (config/learning.yml for the current Rails environment) as Learning::Params.
  module Config
    module_function

    def params
      @params ||= Params.from_hash(JSON.parse(Rails.configuration.x.learning.to_h.to_json, symbolize_names: true))
    end

    # Tests that tune a parameter call this to drop the memoised value.
    def reset! = @params = nil
  end
end

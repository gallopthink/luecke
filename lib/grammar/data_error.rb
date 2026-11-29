module Grammar
  # Raised by every loader. Carries ALL problems found, not only the first one.
  class DataError < StandardError
    attr_reader :errors

    def initialize(errors)
      @errors = Array(errors).map(&:to_s)
      super("#{@errors.size} grammar data error(s):\n  " + @errors.first(30).join("\n  ") + (@errors.size > 30 ? "\n  ..." : ""))
    end
  end
end

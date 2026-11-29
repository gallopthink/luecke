module Grammar
  # Raised by the Inflector for combinations that do not exist in German (indefinite plural, ...).
  class InflectionError < StandardError; end
end

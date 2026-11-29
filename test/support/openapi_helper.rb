require "json_schemer"
require "yaml"

# Validates real responses against docs/openapi.yaml (the contract's source of truth), architecture ADR-12.
module OpenapiHelper
  DOC_PATH = Rails.root.join("docs/openapi.yaml")
  PREFIX = "/api/v1".freeze

  # Cross-cutting statuses are documented once in docs/api-contract.md 0.2 instead of on every operation.
  # They must still use the Error schema.
  GLOBAL_ERROR_STATUSES = %w[400 413 415 500].freeze

  class << self
    def document
      @document ||= YAML.safe_load_file(DOC_PATH, aliases: true)
    end

    def schemer
      @schemer ||= JSONSchemer.openapi(document)
    end

    # "/api/v1/sessions/ses_X/recap" => "/sessions/{session_id}/recap". Literal templates win over parameterised ones.
    def path_template(request_path)
      relative = request_path.delete_prefix(PREFIX)
      candidates = document["paths"].keys.select { |t| relative.match?(%r{\A#{t.gsub(/\{[^}]+\}/, '[^/]+')}\z}) }
      candidates.min_by { |t| t.count("{") }
    end

    def operations
      document["paths"].flat_map do |path, item|
        item.slice("get", "post", "put", "patch", "delete").map { |verb, op| [ verb, path, op ] }
      end
    end

    def operation_ids = operations.map { |(_v, _p, op)| op["operationId"] }

    def pointer(*segments)
      "#" + segments.map { |s| "/" + s.to_s.gsub("~", "~0").gsub("/", "~1").gsub("{", "%7B").gsub("}", "%7D") }.join
    end
  end
end

module OpenapiAssertions
  # Asserts that the last response is a documented status of the matching operation and that its JSON body
  # (or emptiness) conforms to the declared schema. Returns the parsed body.
  def assert_conforms_to_openapi(request: self.request, response: self.response)
    template = OpenapiHelper.path_template(request.path)
    assert template, "#{request.path} matches no path in docs/openapi.yaml"

    verb = request.request_method.downcase
    operation = OpenapiHelper.document.dig("paths", template, verb)
    assert operation, "docs/openapi.yaml has no #{verb.upcase} #{template}"

    status = response.status.to_s
    declared = operation.dig("responses", status)
    return validate_global_error(response) if declared.nil? && OpenapiHelper::GLOBAL_ERROR_STATUSES.include?(status)

    assert declared, "#{verb.upcase} #{template} answered #{status}, which docs/openapi.yaml does not document (#{operation['responses'].keys.join(', ')})"

    base = [ "paths", template, verb, "responses", status ]
    if declared.key?("$ref")
      base = declared["$ref"].delete_prefix("#/").split("/")
      declared = OpenapiHelper.document.dig(*base)
    end
    validate_body(declared, base, response)
  end

  private

  def validate_global_error(response)
    assert_equal "application/json", response.media_type
    body = JSON.parse(response.body)
    errors = OpenapiHelper.schemer.ref("#/components/schemas/Error").validate(body).map { |e| "#{e['data_pointer']}: #{e['error']}" }
    assert_empty errors, "global error response violates the Error schema:\n#{errors.join("\n")}"
    body
  end

  def validate_body(declared, base, response)
    content = declared["content"]
    return assert_empty(response.body, "documented without a body, but got one") unless content

    media = content.keys.find { |m| response.media_type == m } || content.keys.first
    assert_equal media, response.media_type, "unexpected content type"
    return response.body unless media == "application/json"

    body = JSON.parse(response.body)
    schema = OpenapiHelper.schemer.ref(OpenapiHelper.pointer(*base, "content", media, "schema"))
    errors = schema.validate(body).map { |e| "#{e['data_pointer']}: #{e['error']}" }
    assert_empty errors, "response violates docs/openapi.yaml:\n#{errors.first(8).join("\n")}\n#{response.body}"
    body
  end
end

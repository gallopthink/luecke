require "test_helper"

# ADR-2 / AC-45 parity: routes <-> docs/openapi.yaml <-> test/support/api_parity.yml, plus the JavaScript guard.
class ApiParityTest < ActiveSupport::TestCase
  PARITY = YAML.safe_load_file(Rails.root.join("test/support/api_parity.yml"), aliases: true)
  VERBS = %w[get post put patch delete].freeze

  def routes
    Rails.application.routes.routes.reject { |r| r.internal || r.path.spec.to_s.include?("*unmatched") }
  end

  def api_route_keys
    routes.select { |r| r.path.spec.to_s.start_with?("/api/v1") }.map do |route|
      path = route.path.spec.to_s.delete_suffix("(.:format)").delete_prefix("/api/v1").gsub(/:(\w+)/, '{\1}')
      "#{route.verb.downcase} #{path}"
    end
  end

  def html_route_keys
    # turbo/native/* are Turbo's own framework routes (Hotwire Native), not app capabilities; redirects (old /woerter links) have no
    # controller and no capability either.
    routes.reject { |r| r.path.spec.to_s.start_with?("/api") || r.defaults[:controller].to_s.start_with?("turbo/") || r.defaults[:controller].blank? }.map { |r| "#{r.defaults[:controller]}##{r.defaults[:action]}" }.uniq
  end

  test "docs/openapi.yaml is a valid OpenAPI 3.1 document" do
    schemer = JSONSchemer.openapi(OpenapiHelper.document)
    errors = schemer.validate.first(5).map { |e| "#{e['data_pointer']}: #{e['error']}" }
    assert_empty errors, errors.join("\n")
  end

  test "every operation has a unique operationId" do
    ids = OpenapiHelper.operation_ids
    assert_equal ids.uniq, ids
    assert ids.all?(&:present?)
  end

  test "/api/v1 routes and openapi operations are exactly the same set" do
    documented = OpenapiHelper.operations.map { |verb, path, _| "#{verb} #{path}" }
    assert_empty documented - api_route_keys, "documented in openapi.yaml but not routed"
    assert_empty api_route_keys - documented, "routed but missing from openapi.yaml"
    assert_equal api_route_keys.uniq.size, api_route_keys.size, "no duplicate API routes"
  end

  test "every HTML route is mapped in api_parity.yml and every mapping names a real route" do
    mapped = PARITY["html_routes"].keys
    assert_empty html_route_keys - mapped, "HTML routes without an api_parity.yml entry (add the operationId or an exemption)"
    assert_empty mapped - html_route_keys, "api_parity.yml entries without a route"
  end

  test "mapped operationIds exist, exemptions carry a reason" do
    ids = OpenapiHelper.operation_ids
    PARITY["html_routes"].each do |route, target|
      if target.is_a?(Hash)
        assert target["exempt"].to_s.strip.present?, "#{route}: exemption needs a reason"
      else
        Array(target).each { |id| assert_includes ids, id, "#{route} maps to unknown operationId #{id}" }
      end
    end
  end

  test "every operation has an HTML twin or is listed as api_only with a reason" do
    twinned = PARITY["html_routes"].values.reject { |t| t.is_a?(Hash) }.flat_map { |t| Array(t) }
    api_only = PARITY["api_only"].keys
    missing = OpenapiHelper.operation_ids - twinned - api_only
    assert_empty missing, "operations with neither HTML twin nor api_only entry: #{missing.join(', ')}"
    PARITY["api_only"].each { |id, reason| assert reason.to_s.present?, "#{id} needs a reason" }
    assert_empty api_only - OpenapiHelper.operation_ids, "api_only names unknown operationIds"
  end

  test "JavaScript only fetches documented /api/v1 paths" do
    templates = OpenapiHelper.document["paths"].keys.map { |t| %r{\A/api/v1#{t.gsub(/\{[^}]+\}/, '[^/]+')}\z} }
    offences = []
    Dir[Rails.root.join("app/javascript/**/*.js")].each do |file|
      Pathname(file).each_line.with_index(1) do |line, number|
        next unless line.include?("fetch(")
        next if line.include?("api-parity: reviewed")

        literal = line[/fetch\(\s*["'`]([^"'`]*)/, 1]
        url = literal&.gsub(/\$\{[^}]*\}/, "x")
        ok = url&.start_with?("/api/v1") && templates.any? { |t| t.match?(url.split("?").first) }
        offences << "#{file}:#{number}: #{line.strip}" unless ok
      end
    end
    assert_empty offences, "fetch() must target documented /api/v1 paths (or carry `// api-parity: reviewed`)"
  end

  test "all verbs in routes are plain HTTP verbs" do
    assert (routes.map { |r| r.verb.downcase }.uniq - VERBS).empty?
  end
end

# One exception for every API/service failure that maps to the error envelope of docs/api-contract.md 0.1/0.2.
# Services raise `AppError.new("invalid_credentials")`; controllers render it (JSON envelope for /api/v1, flash/redirect for HTML).
class AppError < StandardError
  # code => HTTP status (docs/api-contract.md 0.2) plus 501 for routes whose logic lands in a later build step.
  CATALOG = {
    "bad_request" => 400,
    "unauthenticated" => 401,
    "invalid_token" => 401,
    "invalid_credentials" => 401,
    "forbidden" => 403,
    "csrf_failed" => 403,
    "name_locked" => 403,
    "display_name_required" => 403,
    "not_found" => 404,
    "invalid_invite_code" => 404,
    "session_in_progress" => 409,
    "session_completed" => 409,
    "session_not_completed" => 409,
    "already_answered" => 409,
    "already_registered" => 409,
    "already_member" => 409,
    "not_flagged" => 409,
    "payload_too_large" => 413,
    "unsupported_media_type" => 415,
    "validation_failed" => 422,
    "empty_answer" => 422,
    "rate_limited" => 429,
    "internal_error" => 500,
    "pool_empty" => 503,
    "service_unavailable" => 503
  }.freeze

  attr_reader :code, :details

  def initialize(code, message: nil, details: nil)
    raise ArgumentError, "unknown error code #{code.inspect}" unless CATALOG.key?(code.to_s)

    @code = code.to_s
    @details = details.presence
    super(message || I18n.t("errors.api.#{@code}"))
  end

  def status = CATALOG.fetch(code)

  # `fields` is {field => [German messages]}; `codes` is an additive machine-readable twin {field => [codes]}.
  def self.validation(fields, codes: nil)
    details = { fields: fields.transform_keys(&:to_s) }
    details[:codes] = codes.transform_keys(&:to_s) if codes.present?
    new("validation_failed", details: details)
  end

  def self.from_record(record)
    validation(record.errors.to_hash)
  end

  def to_envelope(request_id: nil)
    body = { code: code, message: message }
    body[:details] = details if details
    body[:request_id] = request_id if request_id
    { error: body }
  end
end

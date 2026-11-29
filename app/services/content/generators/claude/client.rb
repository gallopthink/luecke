require "net/http"
require "json"
require "uri"

module Content
  module Generators
    class Claude
      # Plain Net::HTTP client for the Messages API with a forced tool call. Retries 429/5xx/overloaded and network timeouts with
      # backoff; never retries other 4xx. Every HTTP attempt goes through `reserve:` (a callable taking the attempt as a block), so the budget
      # is reserved per attempt, never once for several.
      class Client
        class ApiError < Claude::Error
          attr_reader :status

          def initialize(message, status: nil)
            super(message)
            @status = status
          end
        end
        class Unauthorized < ApiError; end
        class BadRequest < ApiError; end
        class RateLimited < ApiError
          def retry_after = nil
        end
        # Rejected before anything was generated: not billed, so the budget reservation is released (timeouts, 5xx and 529 keep it).
        UNBILLED = [ :Unauthorized, :BadRequest, :RateLimited ].freeze
        class ServerError < ApiError; end
        class Timeout < ApiError; end
        class BadResponse < ApiError; end

        Response = Struct.new(:id, :input, :usage, :stop_reason, keyword_init: true)

        RETRYABLE = [ RateLimited, ServerError, Timeout ].freeze
        NETWORK_ERRORS = [ Net::OpenTimeout, Net::ReadTimeout, Errno::ECONNRESET, Errno::ECONNREFUSED, SocketError, EOFError, OpenSSL::SSL::SSLError ].freeze

        def initialize(settings: Settings.current, api_key: Settings.api_key, sleeper: ->(s) { sleep(s) })
          @cfg = settings[:claude]
          @api_key = api_key
          @sleeper = sleeper
        end

        def available? = !@api_key.nil?

        def self.unbilled = UNBILLED.map { |n| const_get(n) }

        def call(model:, system:, user:, tool:, max_tokens: @cfg[:max_tokens], reserve: nil)
          raise Unauthorized, "ANTHROPIC_API_KEY is not set" unless available?

          body = {
            model: model, max_tokens: max_tokens, system: system, messages: [ { role: "user", content: user } ],
            tools: [ tool ], tool_choice: { type: "tool", name: tool[:name] }
          }
          attempts = 0
          begin
            attempts += 1
            attempt = -> { parse(post(body), tool[:name]) }
            reserve ? reserve.call(&attempt) : attempt.call
          rescue *RETRYABLE => e
            raise if attempts > @cfg[:retries].to_i

            @sleeper.call([ e.is_a?(RateLimited) && e.retry_after ? e.retry_after : 2**(attempts - 1), 30 ].min)
            retry
          end
        end

        private

        def post(body)
          uri = URI(@cfg[:api_url])
          http = Net::HTTP.new(uri.host, uri.port)
          http.use_ssl = uri.scheme == "https"
          http.open_timeout = @cfg[:open_timeout]
          http.read_timeout = @cfg[:read_timeout]
          req = Net::HTTP::Post.new(uri.request_uri, "content-type" => "application/json", "x-api-key" => @api_key, "anthropic-version" => @cfg[:anthropic_version])
          req.body = JSON.generate(body)
          http.request(req)
        rescue *NETWORK_ERRORS => e
          raise Timeout.new("#{e.class}: #{e.message}")
        end

        def parse(res, tool_name)
          status = res.code.to_i
          case status
          when 200..299 then nil
          when 401, 403 then raise Unauthorized.new("HTTP #{status}", status: status)
          when 429 then raise rate_limited(res, status)
          when 500..599 then raise ServerError.new("HTTP #{status}", status: status)
          else raise BadRequest.new("HTTP #{status}: #{error_message(res)}", status: status)
          end
          json = JSON.parse(res.body.to_s)
          block = Array(json["content"]).find { |b| b["type"] == "tool_use" && b["name"] == tool_name }
          raise BadResponse.new("no #{tool_name} tool call in the response (stop_reason #{json['stop_reason'].inspect})", status: status) unless block
          raise BadResponse.new("response truncated (max_tokens)", status: status) if json["stop_reason"] == "max_tokens"

          usage = json["usage"] || {}
          Response.new(id: json["id"], input: block["input"], usage: { input_tokens: usage["input_tokens"].to_i, output_tokens: usage["output_tokens"].to_i },
                       stop_reason: json["stop_reason"])
        rescue JSON::ParserError => e
          raise BadResponse.new("unparseable response: #{e.message}", status: status)
        end

        def rate_limited(res, status)
          err = RateLimited.new("HTTP #{status}", status: status)
          after = res["retry-after"].to_f
          err.define_singleton_method(:retry_after) { after.positive? ? after : nil }
          err
        end

        def error_message(res)
          JSON.parse(res.body.to_s).dig("error", "message").to_s[0, 200]
        rescue JSON::ParserError
          res.body.to_s[0, 200]
        end
      end
    end
  end
end

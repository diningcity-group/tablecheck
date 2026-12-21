# frozen_string_literal: true

require "faraday"

module Tablecheck
  # Faraday middleware that logs every request and response made by the client.
  # Sensitive values (API key, webhook callback password) are redacted before logging.
  class LogMiddleware < Faraday::Middleware
    SENSITIVE_HEADERS = ["Authorization"].freeze
    SENSITIVE_BODY_KEYS = %w[callback_password password].freeze
    REDACTED = "[REDACTED]".freeze
    MAX_BODY_LENGTH = 2_000

    def initialize(app, logger, prefix = "Tablecheck")
      super(app)
      @logger = logger
      @prefix = prefix
    end

    def call(env)
      started_at = Process.clock_gettime(Process::CLOCK_MONOTONIC)
      log_request(env)
      @app.call(env).on_complete do |response_env|
        elapsed = Process.clock_gettime(Process::CLOCK_MONOTONIC) - started_at
        log_response(response_env, elapsed)
      end
    end

    private

    def log_request(env)
      return unless @logger

      log :info, "[Tablecheck] --> #{env.method.to_s.upcase} #{request_url(env)}"
      log :info, "[Tablecheck] Headers: #{redact_headers(env.request_headers).inspect}"
      log :info, "[Tablecheck] Body: #{redact_body(env.body)}" if env.body
    end

    def log_response(env, elapsed)
      return unless @logger

      status = env.status
      level = status.between?(200, 299) ? :info : :error
      log level, "[Tablecheck] <-- #{status} #{env.method.to_s.upcase} #{request_url(env)} (#{format('%.0fms', elapsed * 1_000)})"
      log :info, "[Tablecheck] Headers: #{env.response_headers.inspect}"
      log :info, "[Tablecheck] Body: #{truncate(env.body)}"
    end

    def request_url(env)
      env.url.to_s
    end

    def redact_headers(headers)
      headers.each_with_object({}) do |(key, value), result|
        result[key.to_s] = SENSITIVE_HEADERS.any? { |h| h.casecmp?(key) } ? REDACTED : value
      end
    end

    def redact_body(body)
      return truncate(body) unless body.is_a?(String) && body.strip.start_with?("{", "[")

      payload = JSON.parse(body)
      JSON.generate(redact_payload(payload))
    rescue JSON::ParserError
      truncate(body)
    end

    def redact_payload(payload)
      case payload
      when Hash
        payload.each_with_object({}) do |(key, value), result|
          result[key] = SENSITIVE_BODY_KEYS.include?(key.to_s) ? REDACTED : redact_payload(value)
        end
      when Array
        payload.map { |item| redact_payload(item) }
      else
        payload
      end
    end

    def truncate(body)
      text = body.is_a?(String) ? body : body.inspect
      return text if text.nil? || text.length <= MAX_BODY_LENGTH

      "#{text[0, MAX_BODY_LENGTH]}... (truncated, #{text.length} bytes total)"
    end

    def log(level, message)
      @logger&.public_send(level, "#{@prefix} #{message}")
    end
  end
end

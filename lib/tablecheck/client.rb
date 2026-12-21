# frozen_string_literal: true

require "faraday"
require "faraday/retry"
require_relative "log_middleware"
require_relative "api/booking"
require_relative "api/sync"
require_relative "api/webhook"

module Tablecheck
  class Client
    include Tablecheck::API::Booking
    include Tablecheck::API::Sync
    include Tablecheck::API::Webhook

    attr_reader :api_key, :adapter, :booking_endpoint, :sync_endpoint, :locale, :logger

    def initialize(
      api_key: Tablecheck.configuration.api_key,
      booking_endpoint: Tablecheck.configuration.booking_endpoint,
      sync_endpoint: Tablecheck.configuration.sync_endpoint,
      locale: Tablecheck.configuration.locale,
      adapter: Faraday.default_adapter,
      logger: Tablecheck.configuration.logger
    )
      @api_key = api_key
      @booking_endpoint = booking_endpoint
      @sync_endpoint = sync_endpoint
      @locale = locale
      @adapter = adapter
      @logger = logger
    end

    def booking_connection
      @booking_connection ||= Faraday.new(url: booking_endpoint) do |conn|
        conn.headers["Content-Type"] = "application/json"
        conn.headers["Accept"] = "application/json"
        conn.headers["Accept-Language"] = locale
        conn.headers["Authorization"] = api_key
        conn.request :retry
        conn.use Tablecheck::LogMiddleware, logger
        conn.adapter adapter
      end
    end

    def sync_connection
      @sync_connection ||= Faraday.new(url: sync_endpoint) do |conn|
        conn.headers["Content-Type"] = "application/json"
        conn.headers["Accept"] = "application/json"
        conn.headers["Accept-Language"] = locale
        conn.headers["Authorization"] = api_key
        conn.request :retry
        conn.use Tablecheck::LogMiddleware, logger
        conn.adapter adapter
      end
    end

    private

    def log_action(action, **context)
      return unless logger

      details = context.map { |key, value| "#{key}: #{value}" }.join(" ")
      logger.info("Tablecheck #{action}#{details.empty? ? '' : " (#{details})"}")
    end

    def handle_response(response)
      case response.status
      when 200..299
        parse_json(response.body)
      else
        code, message = extract_error_data(response)
        logger&.error("Tablecheck API error [#{code}] #{message} (HTTP #{response.status})")
        raise APIError.new(code, message)
      end
    end

    def parse_json(body)
      return {} if body.nil? || body.empty?

      JSON.parse(body)
    rescue JSON::ParserError
      {}
    end

    def extract_error_data(response)
      payload = parse_json(response.body)
      error = payload["error"]
      error = payload["errors"].first if error.nil? && payload["errors"].is_a?(Array) && !payload["errors"].empty?

      if error.is_a?(Hash)
        return [error["code"] || "api_error", error["message"] || "Unknown API error"]
      end

      raw_body = response.body.to_s.strip
      message = raw_body.empty? ? "HTTP #{response.status}" : "HTTP #{response.status}: #{raw_body}"
      ["http_#{response.status}", message]
    end
  end
end

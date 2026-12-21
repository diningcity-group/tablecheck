# frozen_string_literal: true

require "spec_helper"
require "logger"
require "stringio"

RSpec.describe Tablecheck::LogMiddleware do
  let(:logger) { Logger.new($stdout) }
  let(:client) { Tablecheck::Client.new(api_key: "secret_api_key", logger: logger) }
  let(:base_url) { Tablecheck.configuration.booking_endpoint }

  def logged_lines
    @logged_lines ||= []
  end

  def capture_logs
    @logged_lines = []
    allow(logger).to receive(:info) { |msg| logged_lines << msg }
    allow(logger).to receive(:debug) { |msg| logged_lines << msg }
    allow(logger).to receive(:error) { |msg| logged_lines << msg }
  end

  describe "request logging" do
    it "logs the request method and url" do
      capture_logs
      stub_request(:get, "#{base_url}/reservations").to_return(body: "{}")

      client.list_reservations

      expect(logged_lines).to include(a_string_matching(%r{--> GET .*/reservations}))
    end

    it "redacts the Authorization header" do
      capture_logs
      stub_request(:get, "#{base_url}/reservations").to_return(body: "{}")

      client.list_reservations

      expect(logged_lines.join("\n")).to include("Authorization")
      expect(logged_lines.join("\n")).not_to include("secret_api_key")
      expect(logged_lines.join("\n")).to include("[REDACTED]")
    end

    it "redacts callback_password in the request body" do
      capture_logs
      stub_request(:put, "#{Tablecheck.configuration.sync_endpoint}/webhooks").to_return(body: "{}")

      client.set_webhook(
        callback_url: "https://example.com/hooks",
        callback_password: "super-secret-token"
      )

      expect(logged_lines.join("\n")).not_to include("super-secret-token")
      expect(logged_lines.join("\n")).to include("[REDACTED]")
    end
  end

  describe "response logging" do
    it "logs successful responses at info level" do
      info_lines = []
      allow(logger).to receive(:info) { |msg| info_lines << msg }
      allow(logger).to receive(:debug)
      allow(logger).to receive(:error)
      stub_request(:get, "#{base_url}/reservations")
        .to_return(status: 200, body: '{"reservations": []}', headers: { "Content-Type" => "application/json" })

      client.list_reservations

      expect(info_lines.join("\n")).to match(%r{<-- 200 GET .*/reservations \(\d+ms\)})
    end

    it "logs error responses at error level" do
      error_lines = []
      allow(logger).to receive(:info)
      allow(logger).to receive(:debug)
      allow(logger).to receive(:error) { |msg| error_lines << msg }
      stub_request(:get, "#{base_url}/reservations")
        .to_return(status: 500, body: "Internal Server Error")

      expect { client.list_reservations }.to raise_error(Tablecheck::APIError)

      expect(error_lines.join("\n")).to include("<-- 500 GET")
      expect(error_lines.join("\n")).to include("Tablecheck API error [http_500]")
    end

    it "truncates very long response bodies" do
      lines = []
      allow(logger).to receive(:info)
      allow(logger).to receive(:debug) { |msg| lines << msg }
      allow(logger).to receive(:error)
      huge_body = { data: "x" * 5_000 }.to_json
      stub_request(:get, "#{base_url}/reservations")
        .to_return(status: 200, body: huge_body, headers: { "Content-Type" => "application/json" })

      client.list_reservations

      expect(lines.join("\n")).to include("(truncated,")
    end

    it "logs response bodies at debug level only" do
      info_lines = []
      debug_lines = []
      allow(logger).to receive(:info) { |msg| info_lines << msg }
      allow(logger).to receive(:debug) { |msg| debug_lines << msg }
      allow(logger).to receive(:error)
      stub_request(:get, "#{base_url}/reservations")
        .to_return(status: 200, body: '{"reservations": [{"last_name": "Doe"}]}', headers: { "Content-Type" => "application/json" })

      client.list_reservations

      expect(info_lines.join("\n")).not_to include("Doe")
      expect(debug_lines.join("\n")).to include("Doe")
    end
  end

  describe "operation logging" do
    it "logs the high-level operation before making the request" do
      capture_logs
      stub_request(:post, "#{base_url}/blockages").to_return(body: '{"blockage": {"id": "b1"}}')

      client.create_blockage(shop_id: "shop01", pax: 2, start_at: "2026-01-01T19:00:00Z")

      expect(logged_lines).to include(a_string_including("Tablecheck Creating blockage"))
      expect(logged_lines).to include(a_string_including("shop_id: shop01"))
    end

    it "does not log operation details containing sensitive values" do
      capture_logs
      stub_request(:put, "#{Tablecheck.configuration.sync_endpoint}/webhooks").to_return(body: "{}")

      client.set_webhook(callback_url: "https://example.com/hooks", callback_password: "secret")

      expect(logged_lines.grep(/Setting webhook/).join).to include("callback_url: https://example.com/hooks")
      expect(logged_lines.grep(/Setting webhook/).join).not_to include("secret")
    end
  end

  describe "with logger disabled" do
    let(:client) { Tablecheck::Client.new(api_key: "secret_api_key", logger: nil) }

    it "does not raise when making requests" do
      stub_request(:get, "#{base_url}/reservations").to_return(body: "{}")

      expect { client.list_reservations }.not_to raise_error
    end

    it "still raises APIError for error responses" do
      stub_request(:get, "#{base_url}/reservations").to_return(status: 500, body: "boom")

      expect { client.list_reservations }.to raise_error(Tablecheck::APIError)
    end

    it "skips body parsing and redaction work entirely" do
      middleware = described_class.new(nil, nil)
      env = Faraday::Env.new
      env.method = :post
      env.url = URI("https://api.tablecheck.com/webhooks")
      env.status = 200
      env.request_headers = Faraday::Utils::Headers.new("Authorization" => "secret")
      env.body = { callback_password: "secret" }.to_json
      env.response_headers = {}

      expect(JSON).not_to receive(:parse)

      middleware.send(:log_request, env)
      middleware.send(:log_response, env, 0.1)
    end
  end

  describe "with a custom logger" do
    it "uses the logger passed to the client" do
      custom_logger = instance_double(Logger)
      allow(custom_logger).to receive(:info)
      allow(custom_logger).to receive(:debug)
      allow(custom_logger).to receive(:error)
      client = Tablecheck::Client.new(api_key: "k", logger: custom_logger)
      stub_request(:get, "#{base_url}/reservations").to_return(body: "{}")

      client.list_reservations

      expect(custom_logger).to have_received(:info).with(a_string_matching(/Listing reservations/))
      expect(custom_logger).to have_received(:info).with(a_string_matching(%r{--> GET}))
    end
  end
end

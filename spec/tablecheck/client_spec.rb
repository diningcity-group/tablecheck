# frozen_string_literal: true

require "spec_helper"

RSpec.describe Tablecheck::Client do
  let(:api_key) { "test_api_key" }

  before do
    Tablecheck.configure do |config|
      config.api_key = api_key
      config.booking_endpoint = "https://api.tablecheck.com/api/distribution/v1"
      config.sync_endpoint = "https://api.tablecheck.com/api/sync/v1"
      config.locale = "ja"
    end
  end

  describe "#initialize" do
    it "uses the global api_key by default" do
      client = described_class.new
      expect(client.api_key).to eq(api_key)
    end

    it "allows overriding the api_key" do
      client = described_class.new(api_key: "override_key")
      expect(client.api_key).to eq("override_key")
    end

    it "uses the global logger by default" do
      global_logger = Logger.new(IO::NULL)
      Tablecheck.configuration.logger = global_logger
      client = described_class.new
      expect(client.logger).to equal(global_logger)
    end

    it "allows overriding the logger" do
      custom_logger = Logger.new(IO::NULL)
      client = described_class.new(logger: custom_logger)
      expect(client.logger).to equal(custom_logger)
    end
  end

  describe "#booking_connection" do
    it "creates a Faraday connection for booking" do
      client = described_class.new
      connection = client.booking_connection
      expect(connection).to be_a(Faraday::Connection)
      expect(connection.url_prefix.to_s).to eq(Tablecheck.configuration.booking_endpoint)
      expect(connection.headers["Authorization"]).to eq(api_key)
      expect(connection.headers["Accept-Language"]).to eq("ja")
    end

    it "installs the logging middleware" do
      client = described_class.new
      expect(client.booking_connection.builder.handlers).to include(Tablecheck::LogMiddleware)
    end
  end

  describe "#sync_connection" do
    it "creates a Faraday connection for sync" do
      client = described_class.new
      connection = client.sync_connection
      expect(connection).to be_a(Faraday::Connection)
      expect(connection.url_prefix.to_s).to eq(Tablecheck.configuration.sync_endpoint)
      expect(connection.headers["Authorization"]).to eq(api_key)
      expect(connection.headers["Accept-Language"]).to eq("ja")
    end
  end
end

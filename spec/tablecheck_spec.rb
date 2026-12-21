# frozen_string_literal: true

require "spec_helper"

RSpec.describe Tablecheck do
  it "has a version number" do
    expect(Tablecheck::VERSION).not_to be nil
  end

  describe "defaults" do
    it "uses distribution v1 as booking endpoint by default" do
      config = Tablecheck::Configuration.new
      expect(config.booking_endpoint).to eq("https://api.tablecheck.com/api/distribution/v1")
    end

    it "uses a stdout Logger by default" do
      config = Tablecheck::Configuration.new
      expect(config.logger).to be_a(Logger)
    end
  end

  describe ".configure" do
    let(:api_key) { "test_api_key" }
    let(:booking_endpoint) { "https://custom-booking-url.com" }

    before do
      Tablecheck.configure do |config|
        config.api_key = api_key
        config.booking_endpoint = booking_endpoint
      end
    end

    it "returns the configured api key" do
      expect(Tablecheck.configuration.api_key).to eq(api_key)
    end

    it "returns the configured booking endpoint" do
      expect(Tablecheck.configuration.booking_endpoint).to eq(booking_endpoint)
    end

    it "returns the default sync endpoint" do
      expect(Tablecheck.configuration.sync_endpoint).to eq("https://api.tablecheck.com/api/sync/v1")
    end
  end

  describe ".client" do
    it "builds a client from the current global configuration" do
      Tablecheck.configure do |config|
        config.api_key = "configured_key"
        config.locale = "zh-CN"
      end

      client = Tablecheck.client
      expect(client).to be_a(Tablecheck::Client)
      expect(client.api_key).to eq("configured_key")
      expect(client.booking_connection.headers["Accept-Language"]).to eq("zh-CN")
    end

    it "resets the memoized client after reconfiguration" do
      Tablecheck.configure do |config|
        config.api_key = "first_key"
        config.locale = "en"
      end
      first_client = Tablecheck.client

      Tablecheck.configure do |config|
        config.api_key = "second_key"
        config.locale = "zh-CN"
      end
      second_client = Tablecheck.client

      expect(second_client).not_to equal(first_client)
      expect(second_client.api_key).to eq("second_key")
      expect(second_client.booking_connection.headers["Accept-Language"]).to eq("zh-CN")
    end
  end
end

# frozen_string_literal: true

require "spec_helper"

RSpec.describe Tablecheck::API::Webhook do
  let(:client) { Tablecheck::Client.new(api_key: "test_key") }
  let(:base_url) { "https://api.tablecheck.com/api/sync/v1" }

  before do
    Tablecheck.configure do |config|
      config.api_key = "test_key"
      config.sync_endpoint = base_url
    end
  end

  describe "#set_webhook" do
    let(:webhook_params) do
      {
        callback_url: "https://example.com/webhook",
        shop_ids: ["shop123"]
      }
    end

    it "sends a put request to the webhooks endpoint with default method" do
      expected_body = webhook_params.merge(callback_method: "post").to_json
      stub_request(:put, "#{base_url}/webhooks")
        .with(body: expected_body)
        .to_return(status: 200, body: '{"status": "ok"}', headers: {"Content-Type": "application/json"})

      response = client.set_webhook(**webhook_params)
      expect(response).to eq({"status" => "ok"})
    end

    it "sends a put request with a specified callback_method" do
      expected_body = webhook_params.merge(callback_method: "put").to_json
      stub_request(:put, "#{base_url}/webhooks")
        .with(body: expected_body)
        .to_return(status: 200, body: '{"status": "ok"}', headers: {"Content-Type": "application/json"})

      response = client.set_webhook(callback_method: "put", **webhook_params)
      expect(response).to eq({"status" => "ok"})
    end
  end

  describe "aliases" do
    let(:webhook_params) do
      {
        callback_url: "https://example.com/webhook",
        shop_ids: ["shop123"]
      }
    end

    it "create_webhook delegates to set_webhook" do
      expected_body = webhook_params.merge(callback_method: "post").to_json
      stub_request(:put, "#{base_url}/webhooks")
        .with(body: expected_body)
        .to_return(status: 200, body: '{"status": "ok"}', headers: {"Content-Type": "application/json"})

      response = client.create_webhook(**webhook_params)
      expect(response).to eq({"status" => "ok"})
    end

    it "update_webhook delegates to set_webhook" do
      expected_body = webhook_params.merge(callback_method: "post").to_json
      stub_request(:put, "#{base_url}/webhooks")
        .with(body: expected_body)
        .to_return(status: 200, body: '{"status": "ok"}', headers: {"Content-Type": "application/json"})

      response = client.update_webhook(**webhook_params)
      expect(response).to eq({"status" => "ok"})
    end
  end
end

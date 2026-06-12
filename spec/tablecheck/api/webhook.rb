# frozen_string_literal: true

require "spec_helper"

RSpec.describe Tablecheck::API::Webhook do
  let(:client) { Tablecheck::Client.new(api_key: "test_key") }
  let(:base_url) { Tablecheck.configuration.sync_endpoint }

  describe "#update_webhook" do
    let(:webhook_params) do
      {
        url: "https://example.com/webhook",
        event_type: "created"
      }
    end
    let(:stub_url) { "#{base_url}/webhooks" }
    let!(:stub) { stub_request(:put, stub_url).to_return(body: '{"id": "webhook_setting_123"}', headers: { "Content-Type" => "application/json" }) }

    it "sends a put request to update a webhook" do
      response = client.update_webhook(**webhook_params)
      expect(stub.with(body: webhook_params.to_json)).to have_been_requested
      expect(response["id"]).to eq("webhook_setting_123")
    end
  end
end
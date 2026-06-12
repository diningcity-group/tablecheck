# frozen_string_literal: true

require "spec_helper"

RSpec.describe Tablecheck::API::Sync do
  let(:client) { Tablecheck::Client.new(api_key: "test_key") }
  let(:base_url) { "https://api.tablecheck.com/api/sync/v1" }

  before do
    Tablecheck.configure do |config|
      config.api_key = "test_key"
      config.sync_endpoint = base_url
    end
  end

  describe "#list_sync_events" do
    let(:sync_params) { { deliver: true } }

    it "sends a get request to list sync events" do
      stub = stub_request(:get, "#{base_url}/sync_events")
        .with(query: { deliver: "true" })
        .to_return(body: '{"sync_events":[{"id":"evt_123"}]}', headers: { "Content-Type" => "application/json" })

      response = client.list_sync_events(**sync_params)
      expect(stub).to have_been_requested
      expect(response["sync_events"].first["id"]).to eq("evt_123")
    end
  end
end

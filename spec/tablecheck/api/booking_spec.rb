# frozen_string_literal: true

require "spec_helper"

RSpec.describe Tablecheck::API::Booking do
  let(:client) { Tablecheck::Client.new(api_key: "test_key") }
  let(:shop_id) { "shop_id_123" }
  let(:reservation_id) { "reservation_id_456" }
  let(:blockage_id) { "blockage_id_789" }
  let(:base_url) { Tablecheck.configuration.booking_endpoint }

  describe "#create_blockage" do
    let(:blockage_params) { { shop_id: shop_id, pax: 2, start_at: "2025-01-01T19:00:00" } }
    let(:stub_url) { "#{base_url}/blockages" }
    let!(:stub) { stub_request(:post, stub_url).to_return(body: '{"blockage": {"id": "new_blockage_id"}}', headers: { "Content-Type" => "application/json" }) }

    it "sends a post request to create a blockage" do
      response = client.create_blockage(**blockage_params)
      expect(stub.with(body: blockage_params.to_json)).to have_been_requested
      expect(response.dig("blockage", "id")).to eq("new_blockage_id")
    end
  end

  describe "#update_blockage" do
    let(:blockage_params) { { pax: 3 } }
    let(:stub_url) { "#{base_url}/blockages/#{blockage_id}" }
    let!(:stub) { stub_request(:put, stub_url).to_return(body: '{"blockage": {"id": "updated_blockage_id"}}', headers: { "Content-Type" => "application/json" }) }

    it "sends a put request to update a blockage" do
      response = client.update_blockage(blockage_id: blockage_id, **blockage_params)
      expect(stub.with(body: blockage_params.to_json)).to have_been_requested
      expect(response.dig("blockage", "id")).to eq("updated_blockage_id")
    end
  end

  describe "#list_reservations" do
    let(:filter_params) { { page: 2, start_at_min: "2025-01-01T00:00:00Z" } }
    let(:stub_url) { "#{base_url}/reservations" }
    let!(:stub) { stub_request(:get, stub_url).with(query: filter_params).to_return(body: '{"reservations": [{"id": "booking1"}]}', headers: { "Content-Type" => "application/json" }) }

    it "sends a get request to list reservations" do
      response = client.list_reservations(**filter_params)
      expect(stub).to have_been_requested
      expect(response.dig("reservations", 0, "id")).to eq("booking1")
    end
  end

  describe "#list_calendar" do
    let(:calendar_params) { { date_min: "2025-01-01", date_max: "2025-01-03", time: "19:00", pax: 2 } }
    let(:stub_url) { "#{base_url}/calendar/#{shop_id}" }
    let!(:stub) do
      stub_request(:get, stub_url)
        .with(query: calendar_params)
        .to_return(body: '{"calendar": {"availability": ["2025-01-01"]}}', headers: { "Content-Type" => "application/json" })
    end

    it "sends a get request to list calendar availability for a shop" do
      response = client.list_calendar(shop_id: shop_id, **calendar_params)
      expect(stub).to have_been_requested
      expect(response.dig("calendar", "availability")).to include("2025-01-01")
    end
  end

  describe "#list_timetable" do
    let(:timetable_params) { { date_min: "2025-01-01", date_max: "2025-01-01", time: "19:00", pax: 2 } }
    let(:stub_url) { "#{base_url}/timetable/#{shop_id}" }
    let!(:stub) do
      stub_request(:get, stub_url)
        .with(query: timetable_params)
        .to_return(body: '{"timetable": {"availability": ["2025-01-01T19:00:00Z"]}}', headers: { "Content-Type" => "application/json" })
    end

    it "sends a get request to list timetable availability for a shop" do
      response = client.list_timetable(shop_id: shop_id, **timetable_params)
      expect(stub).to have_been_requested
      expect(response.dig("timetable", "availability")).to include("2025-01-01T19:00:00Z")
    end
  end

  describe "#create_reservation" do
    it "creates a reservation" do
      reservation_time = Time.new(2025, 1, 1, 19, 0, 0, "+09:00")
      reservation_params = {
        shop_id: "chez-vesper",
        blockage_id: "5e4014ae801a0a5efc000137",
        start_at: reservation_time,
        pax: 2,
        last_name: "Yamada"
      }
      expected_body = {
        shop_id: "chez-vesper",
        blockage_id: "5e4014ae801a0a5efc000137",
        start_at: "2025-01-01T10:00:00Z",
        pax: 2,
        last_name: "Yamada"
      }.to_json

      stub_request(:post, "#{base_url}/reservations")
        .with(body: expected_body)
        .to_return(status: 200, body: '{"reservation": {"id": "reservation123"}}', headers: {"Content-Type": "application/json"})

      response = client.create_reservation(**reservation_params)
      expect(response.dig("reservation", "id")).to eq("reservation123")
    end
  end

  describe "#update_reservation" do
    let(:reservation_params) { { pax: 3 } }
    let(:stub_url) { "#{base_url}/reservations/#{reservation_id}" }
    let!(:stub) { stub_request(:put, stub_url).to_return(body: '{"reservation": {"id": "updated_reservation_id"}}', headers: { "Content-Type" => "application/json" }) }

    it "sends a put request to update a reservation" do
      response = client.update_reservation(reservation_id: reservation_id, **reservation_params)
      expect(stub.with(body: reservation_params.to_json)).to have_been_requested
      expect(response.dig("reservation", "id")).to eq("updated_reservation_id")
    end
  end

  describe "#cancel_reservation" do
    let(:cancel_params) { { cancel_reason_type: "mistake" } }
    let(:stub_url) { "#{base_url}/reservations/#{reservation_id}/cancel" }
    let!(:stub) { stub_request(:put, stub_url).to_return(body: '{"reservation": {"status": "cancelled"}}', headers: { "Content-Type" => "application/json" }) }

    it "sends a put request to cancel a reservation" do
      response = client.cancel_reservation(reservation_id: reservation_id, **cancel_params)
      expect(stub.with(body: cancel_params.to_json)).to have_been_requested
      expect(response.dig("reservation", "status")).to eq("cancelled")
    end
  end

  describe "error handling" do
    it "raises APIError for non-2xx responses" do
      error_response = {
        errors: [
          {code: "api_key_invalid", message: "Your API key is invalid."}
        ]
      }.to_json

      stub_request(:get, "#{base_url}/reservations")
        .to_return(status: 401, body: error_response, headers: {"Content-Type": "application/json"})

      expect { client.list_reservations }.to raise_error(Tablecheck::APIError) do |error|
        expect(error.code).to eq("api_key_invalid")
        expect(error.message).to eq("Your API key is invalid.")
      end
    end

    it "raises APIError for single error object responses" do
      error_response = {
        error: {
          code: "reservation_cannot_be_cancelled_by_user",
          message: "Reservation cancellation failed: reservation is in the past"
        }
      }.to_json

      stub_request(:put, "#{base_url}/reservations/#{reservation_id}/cancel")
        .to_return(status: 422, body: error_response, headers: {"Content-Type": "application/json"})

      expect { client.cancel_reservation(reservation_id: reservation_id) }.to raise_error(Tablecheck::APIError) do |error|
        expect(error.code).to eq("reservation_cannot_be_cancelled_by_user")
        expect(error.message).to eq("Reservation cancellation failed: reservation is in the past")
      end
    end

    it "raises APIError with fallback message for non-JSON errors" do
      stub_request(:get, "#{base_url}/reservations")
        .to_return(status: 500, body: "Internal Server Error")

      expect { client.list_reservations }.to raise_error(Tablecheck::APIError) do |error|
        expect(error.code).to eq("http_500")
        expect(error.message).to eq("HTTP 500: Internal Server Error")
      end
    end
  end
end

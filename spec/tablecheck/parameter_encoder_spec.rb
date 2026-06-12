# frozen_string_literal: true

require "tablecheck/parameter_encoder"
require "time"
require "date"

RSpec.describe Tablecheck::ParameterEncoder do
  describe ".encode" do
    it "converts Time objects to UTC ISO 8601 string" do
      time = Time.new(2024, 1, 1, 12, 0, 0, "+09:00")
      encoded = described_class.encode({start_time: time})
      expect(encoded[:start_time]).to eq("2024-01-01T03:00:00Z")
    end

    it "converts Date objects to ISO 8601 string" do
      date = Date.new(2024, 1, 1)
      encoded = described_class.encode({booking_date: date})
      expect(encoded[:booking_date]).to eq("2024-01-01")
    end

    it "handles nested hashes" do
      time = Time.new(2024, 1, 1, 12, 0, 0, "+09:00")
      params = {
        booking: {
          time: time,
          details: {
            is_flexible: true
          }
        }
      }
      encoded = described_class.encode(params)
      expect(encoded[:booking][:time]).to eq("2024-01-01T03:00:00Z")
      expect(encoded[:booking][:details][:is_flexible]).to be true
    end

    it "handles arrays" do
      time1 = Time.new(2024, 1, 1, 12, 0, 0, "Z")
      time2 = Time.new(2024, 1, 2, 12, 0, 0, "Z")
      params = {timestamps: [time1, time2]}
      encoded = described_class.encode(params)
      expect(encoded[:timestamps]).to eq(["2024-01-01T12:00:00Z", "2024-01-02T12:00:00Z"])
    end

    it "leaves other values unchanged" do
      params = {
        name: "test",
        count: 123,
        is_active: true,
        amount: "100.50"
      }
      encoded = described_class.encode(params)
      expect(encoded).to eq(params)
    end
  end
end
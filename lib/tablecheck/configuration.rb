# frozen_string_literal: true

require "logger"

module Tablecheck
  class Configuration
    attr_accessor :api_key, :booking_endpoint, :sync_endpoint, :adapter, :locale, :logger

    def initialize
      @booking_endpoint = "https://api.tablecheck.com/api/distribution/v1"
      @sync_endpoint = "https://api.tablecheck.com/api/sync/v1"
      @adapter = Faraday.default_adapter
      @locale = "en"
      @logger = Logger.new($stdout)
    end
  end
end

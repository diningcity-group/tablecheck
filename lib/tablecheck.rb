# frozen_string_literal: true

require_relative "tablecheck/version"
require_relative "tablecheck/error"
require_relative "tablecheck/parameter_encoder"
require_relative "tablecheck/configuration"
require_relative "tablecheck/log_middleware"
require_relative "tablecheck/client"

module Tablecheck
  class << self
    attr_writer :configuration

    def configuration
      @configuration ||= Configuration.new
    end

    def client
      @client ||= Client.new
    end

    def configure
      yield(configuration)
      @client = nil
    end
  end
end

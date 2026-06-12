# frozen_string_literal: true

module Tablecheck
  class Error < StandardError; end

  class APIError < Error
    attr_reader :code, :message

    def initialize(code, message)
      @code = code
      @message = message
      super("[#{code}] #{message}")
    end
  end
end
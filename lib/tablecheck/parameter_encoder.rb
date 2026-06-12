# frozen_string_literal: true

require "time"
require "date"

module Tablecheck
  module ParameterEncoder
    def self.encode(params)
      case params
      when Hash
        params.transform_values { |value| encode(value) }
      when Array
        params.map { |value| encode(value) }
      when Time, DateTime
        params.utc.iso8601
      when Date
        params.iso8601
      else
        params
      end
    end
  end
end
# frozen_string_literal: true

require "json"

module Tablecheck
  module API
    module Booking
      def create_blockage(**params)
        encoded_params = ParameterEncoder.encode(params)
        response = booking_connection.post("blockages", JSON.generate(encoded_params))
        handle_response(response)
      end

      def update_blockage(blockage_id:, **params)
        encoded_params = ParameterEncoder.encode(params)
        response = booking_connection.put("blockages/#{blockage_id}", JSON.generate(encoded_params))
        handle_response(response)
      end

      def list_reservations(**params)
        encoded_params = ParameterEncoder.encode(params)
        response = booking_connection.get("reservations", encoded_params)
        handle_response(response)
      end

      def list_shops(**params)
        encoded_params = ParameterEncoder.encode(params)
        response = booking_connection.get("shops", encoded_params)
        handle_response(response)
      end

      def list_calendar(shop_id:, **params)
        encoded_params = ParameterEncoder.encode(params)
        response = booking_connection.get("calendar/#{shop_id}", encoded_params)
        handle_response(response)
      end

      def list_timetable(shop_id:, **params)
        encoded_params = ParameterEncoder.encode(params)
        response = booking_connection.get("timetable/#{shop_id}", encoded_params)
        handle_response(response)
      end

      def create_reservation(**params)
        encoded_params = ParameterEncoder.encode(params)
        response = booking_connection.post("reservations", JSON.generate(encoded_params))
        handle_response(response)
      end

      def update_reservation(reservation_id:, **params)
        encoded_params = ParameterEncoder.encode(params)
        response = booking_connection.put("reservations/#{reservation_id}", JSON.generate(encoded_params))
        handle_response(response)
      end

      def cancel_reservation(reservation_id:, **params)
        encoded_params = ParameterEncoder.encode(params)
        response = booking_connection.put("reservations/#{reservation_id}/cancel", JSON.generate(encoded_params))
        handle_response(response)
      end
    end
  end
end

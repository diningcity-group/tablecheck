# frozen_string_literal: true

require "json"

module Tablecheck
  module API
    module Booking
      def create_blockage(**params)
        log_action("Creating blockage", shop_id: params[:shop_id], pax: params[:pax], start_at: params[:start_at])
        encoded_params = ParameterEncoder.encode(params)
        response = booking_connection.post("blockages", JSON.generate(encoded_params))
        handle_response(response)
      end

      def update_blockage(blockage_id:, **params)
        log_action("Updating blockage", blockage_id: blockage_id)
        encoded_params = ParameterEncoder.encode(params)
        response = booking_connection.put("blockages/#{blockage_id}", JSON.generate(encoded_params))
        handle_response(response)
      end

      def list_reservations(**params)
        log_action("Listing reservations")
        encoded_params = ParameterEncoder.encode(params)
        response = booking_connection.get("reservations", encoded_params)
        handle_response(response)
      end

      def list_shops(**params)
        log_action("Listing shops")
        encoded_params = ParameterEncoder.encode(params)
        response = booking_connection.get("shops", encoded_params)
        handle_response(response)
      end

      def list_calendar(shop_id:, **params)
        log_action("Listing calendar", shop_id: shop_id)
        encoded_params = ParameterEncoder.encode(params)
        response = booking_connection.get("calendar/#{shop_id}", encoded_params)
        handle_response(response)
      end

      def list_timetable(shop_id:, **params)
        log_action("Listing timetable", shop_id: shop_id)
        encoded_params = ParameterEncoder.encode(params)
        response = booking_connection.get("timetable/#{shop_id}", encoded_params)
        handle_response(response)
      end

      def create_reservation(**params)
        log_action("Creating reservation", shop_id: params[:shop_id], pax: params[:pax], start_at: params[:start_at])
        encoded_params = ParameterEncoder.encode(params)
        response = booking_connection.post("reservations", JSON.generate(encoded_params))
        handle_response(response)
      end

      def update_reservation(reservation_id:, **params)
        log_action("Updating reservation", reservation_id: reservation_id)
        encoded_params = ParameterEncoder.encode(params)
        response = booking_connection.put("reservations/#{reservation_id}", JSON.generate(encoded_params))
        handle_response(response)
      end

      def cancel_reservation(reservation_id:, **params)
        log_action("Cancelling reservation", reservation_id: reservation_id, cancel_reason_type: params[:cancel_reason_type])
        encoded_params = ParameterEncoder.encode(params)
        response = booking_connection.put("reservations/#{reservation_id}/cancel", JSON.generate(encoded_params))
        handle_response(response)
      end
    end
  end
end

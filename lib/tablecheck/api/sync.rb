# frozen_string_literal: true

module Tablecheck
  module API
    module Sync
      def list_sync_events(**params)
        log_action("Listing sync events")
        encoded_params = ParameterEncoder.encode(params)
        response = sync_connection.get("sync_events", encoded_params)
        handle_response(response)
      end
    end
  end
end

# frozen_string_literal: true

require "json"

module Tablecheck
  module API
    module Webhook
      def set_webhook(callback_method: "post", **params)
        log_action("Setting webhook", callback_url: params[:callback_url], callback_method: callback_method)
        all_params = params.merge(callback_method: callback_method)
        encoded_params = ParameterEncoder.encode(all_params)
        response = sync_connection.put("webhooks", JSON.generate(encoded_params))
        handle_response(response)
      end

      def create_webhook(**params)
        set_webhook(**params)
      end

      def update_webhook(**params)
        set_webhook(**params)
      end
    end
  end
end

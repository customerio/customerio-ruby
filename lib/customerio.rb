# frozen_string_literal: true

require "customerio/version"

module Customerio
  require "customerio/regions"
  require "customerio/base_client"
  require "customerio/client"
  require "customerio/requests/send_email_request"
  require "customerio/requests/send_push_request"
  require "customerio/requests/send_sms_request"
  require "customerio/requests/send_whatsapp_request"
  require "customerio/requests/send_inbox_message_request"
  require "customerio/requests/send_in_app_request"
  require "customerio/requests/trigger_broadcast_request"
  require "customerio/requests/trigger_newsletter_request"
  require "customerio/requests/create_import_request"
  require "customerio/api"
  require "customerio/unified_client"
  require "customerio/pipelines"
end

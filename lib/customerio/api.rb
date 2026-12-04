# frozen_string_literal: true

require "addressable/uri"
require "json"
require "net/http"

module Customerio
  class APIClient
    def initialize(app_key, options = {})
      options = options.dup
      options[:region] = Regions::US if options[:region].nil?
      unless options[:region].is_a?(Regions::Region)
        raise ArgumentError, "region must be an instance of Customerio::Regions::Region"
      end

      options[:url] = options[:region].api_url if options[:url].nil? || options[:url].empty?
      @client = BaseClient.new({ app_key: app_key }, options)
    end

    def send_email(req)
      validate_request!(req, SendEmailRequest)

      deliver(send_email_path, req.message)
    end

    def send_push(req)
      validate_request!(req, SendPushRequest)

      deliver(send_push_path, req.message)
    end

    def send_sms(req)
      validate_request!(req, SendSMSRequest)

      deliver(send_sms_path, req.message)
    end

    def send_whatsapp(req)
      validate_request!(req, SendWhatsAppRequest)

      deliver(send_whatsapp_path, req.message)
    end

    def send_inbox_message(req)
      validate_request!(req, SendInboxMessageRequest)

      deliver(send_inbox_message_path, req.message)
    end

    def send_in_app(req)
      validate_request!(req, SendInAppRequest)

      deliver(send_in_app_path, req.message)
    end

    def trigger_broadcast(req)
      validate_request!(req, TriggerBroadcastRequest)

      deliver(trigger_broadcast_path(req.broadcast_id), req.message)
    end

    def create_import(req)
      validate_request!(req, CreateImportRequest)

      deliver(imports_path, { import: req.message })
    end

    def get_import(import_id)
      whole_number = (import_id.is_a?(Integer) || import_id.is_a?(String)) && import_id.to_s.match?(/\A\d+\z/)
      raise ArgumentError, "import_id must be a whole number" unless whole_number

      deliver(import_path(import_id), nil, :get)
    end

    # Lists the transactional messages in the workspace, without their
    # content. Returns the parsed response, `{ "messages" => [...] }`.
    def list_transactional_messages
      deliver(transactional_path, nil, :get)
    end

    # Gets a transactional message's settings by its numeric id. Returns the
    # parsed response, `{ "message" => {...} }`.
    def get_transactional_message(transactional_id)
      validate_whole_number!(transactional_id, "transactional_id")

      deliver(transactional_path(transactional_id), nil, :get)
    end

    # Lists the content variants of a transactional message, one per
    # language. Returns the parsed response, `{ "contents" => [...] }`.
    def get_transactional_message_contents(transactional_id)
      validate_whole_number!(transactional_id, "transactional_id")

      deliver(transactional_path(transactional_id, "contents"), nil, :get)
    end

    # Gets one content variant of a transactional message by the variant's
    # numeric id. Returns the parsed response, `{ "content" => {...} }`.
    def get_transactional_message_content(transactional_id, content_id)
      validate_whole_number!(transactional_id, "transactional_id")
      validate_whole_number!(content_id, "content_id")

      deliver(transactional_path(transactional_id, "contents", content_id), nil, :get)
    end

    # Gets the variant of a transactional message in one language, such as
    # "fr". An empty string gets the default language. Returns the parsed
    # response, `{ "content" => {...} }`.
    def get_transactional_message_language(transactional_id, language)
      validate_whole_number!(transactional_id, "transactional_id")
      validate_language!(language)

      deliver(transactional_path(transactional_id, "language", escape(language)), nil, :get)
    end

    # Lists the deliveries of a transactional message.
    #
    # options filters and pages the list; each key is optional:
    #   :start                 - the `next` cursor from the previous page
    #   :limit                 - the most deliveries to return
    #   :metric                - only deliveries with this metric, like "delivered"
    #   :start_ts, :end_ts     - only deliveries created in this window (Unix seconds)
    #   :get_tracked_responses - true to include in-app survey responses
    #
    # Other keys are not sent. Returns the parsed response,
    # `{ "messages" => [...], "next" => "..." }`.
    def get_transactional_message_deliveries(transactional_id, options = {})
      validate_whole_number!(transactional_id, "transactional_id")
      query = %i[start limit metric start_ts end_ts get_tracked_responses]

      deliver(with_query(transactional_path(transactional_id, "messages"), options, query), nil, :get)
    end

    # Gets the delivery metrics of a transactional message over time.
    #
    # options sets the window; each key is optional:
    #   :period - "hours", "days", "weeks" or "months"
    #   :steps  - how many periods to return
    #
    # Other keys are not sent. Returns the parsed response,
    # `{ "metric" => { "series" => {...} } }`.
    def get_transactional_message_metrics(transactional_id, options = {})
      validate_whole_number!(transactional_id, "transactional_id")

      deliver(with_query(transactional_path(transactional_id, "metrics"), options, %i[period steps]), nil, :get)
    end

    # Gets the link click metrics of a transactional message over time.
    #
    # options takes :period and :steps, like #get_transactional_message_metrics,
    # and :unique, true to count each person's clicks once. Other keys are not
    # sent. Returns the parsed response, `{ "links" => [...] }`.
    def get_transactional_message_link_metrics(transactional_id, options = {})
      validate_whole_number!(transactional_id, "transactional_id")
      path = transactional_path(transactional_id, "metrics", "links")

      deliver(with_query(path, options, %i[period steps unique]), nil, :get)
    end

    # Updates a transactional message's content variant, by the variant's
    # numeric id. data is a Hash of the fields to change, like
    # `{ body: "...", subject: "..." }`; only those fields change, and later
    # sends use the updated variant. Returns the parsed response.
    def update_transactional_message_content(transactional_id, content_id, data)
      validate_whole_number!(transactional_id, "transactional_id")
      validate_whole_number!(content_id, "content_id")
      validate_hash!(data, "data")

      deliver(transactional_path(transactional_id, "content", content_id), data, :put)
    end

    # Updates a transactional message's variant in one language, such as
    # "fr". An empty string updates the default language. data is a Hash of
    # the fields to change; only those fields change, and later sends use the
    # updated variant. Returns the parsed response.
    def update_transactional_message_language(transactional_id, language, data)
      validate_whole_number!(transactional_id, "transactional_id")
      validate_language!(language)
      validate_hash!(data, "data")

      deliver(transactional_path(transactional_id, "language", escape(language)), data, :put)
    end

    # Lists the API-triggered broadcasts in the workspace. Returns the parsed
    # response, `{ "broadcasts" => [...] }`.
    def list_broadcasts
      deliver(broadcast_path, nil, :get)
    end

    # Gets a broadcast by its numeric id. Returns the parsed response,
    # `{ "broadcast" => {...} }`.
    def get_broadcast(broadcast_id)
      validate_whole_number!(broadcast_id, "broadcast_id")

      deliver(broadcast_path(broadcast_id), nil, :get)
    end

    # Lists a broadcast's actions, one per language variant of each message.
    # The API returns 10 at a time unless you set :limit.
    #
    # options pages the list; each key is optional:
    #   :start - the `next` cursor from the previous page
    #   :limit - the most actions to return
    #   :sort  - "desc" for the newest first; the default is oldest first
    #
    # Other keys are not sent. Returns the parsed response,
    # `{ "actions" => [...], "next" => "..." }`.
    def get_broadcast_actions(broadcast_id, options = {})
      validate_whole_number!(broadcast_id, "broadcast_id")

      deliver(with_query(broadcast_path(broadcast_id, "actions"), options, %i[start limit sort]), nil, :get)
    end

    # Gets one action of a broadcast by the action's numeric id. Returns the
    # parsed response, `{ "action" => {...} }`.
    def get_broadcast_action(broadcast_id, action_id)
      validate_whole_number!(broadcast_id, "broadcast_id")
      validate_whole_number!(action_id, "action_id")

      deliver(broadcast_path(broadcast_id, "actions", action_id), nil, :get)
    end

    # Gets the translation of a broadcast action in one language, such as
    # "fr". An empty string gets the default language. Returns the parsed
    # response, `{ "action" => {...} }`.
    def get_broadcast_action_language(broadcast_id, action_id, language)
      validate_whole_number!(broadcast_id, "broadcast_id")
      validate_whole_number!(action_id, "action_id")
      validate_language!(language)

      deliver(broadcast_path(broadcast_id, "actions", action_id, "language", escape(language)), nil, :get)
    end

    # Gets the metrics of a broadcast action over time. For a message with
    # translations, pass its multi_language_branch_action_id to get the
    # total and a breakdown per language.
    #
    # options sets the window; each key is optional:
    #   :period - "hours", "days", "weeks" or "months"
    #   :steps  - how many periods to return
    #
    # The API takes the channel from the action itself. Other keys are not
    # sent. Returns the parsed response, `{ "metric" => { "series" => {...} } }`.
    def get_broadcast_action_metrics(broadcast_id, action_id, options = {})
      validate_whole_number!(broadcast_id, "broadcast_id")
      validate_whole_number!(action_id, "action_id")
      path = broadcast_path(broadcast_id, "actions", action_id, "metrics")

      deliver(with_query(path, options, %i[period steps]), nil, :get)
    end

    # Gets the link click metrics of a broadcast action over time. options
    # takes :period and :steps, like #get_broadcast_action_metrics, and
    # :unique, true to count each person's clicks once. Other keys are not
    # sent. Returns the parsed response, `{ "links" => [...] }`.
    def get_broadcast_action_metrics_links(broadcast_id, action_id, options = {})
      validate_whole_number!(broadcast_id, "broadcast_id")
      validate_whole_number!(action_id, "action_id")
      path = broadcast_path(broadcast_id, "actions", action_id, "metrics", "links")

      deliver(with_query(path, options, %i[period steps unique]), nil, :get)
    end

    # Lists the messages a broadcast sent.
    #
    # options filters and pages the list; each key is optional:
    #   :start                 - the `next` cursor from the previous page
    #   :limit                 - the most messages to return
    #   :metric                - only messages with this metric, like "delivered"
    #   :type                  - only this channel, like "email" or "push"
    #   :start_ts, :end_ts     - only messages created in this window (Unix seconds)
    #   :get_tracked_responses - true to include in-app survey responses
    #
    # Other keys are not sent. Returns the parsed response,
    # `{ "messages" => [...], "next" => "..." }`.
    def get_broadcast_messages(broadcast_id, options = {})
      validate_whole_number!(broadcast_id, "broadcast_id")
      query = %i[start limit metric type start_ts end_ts get_tracked_responses]

      deliver(with_query(broadcast_path(broadcast_id, "messages"), options, query), nil, :get)
    end

    # Gets the metrics of a broadcast over time. options takes :period and
    # :steps, like #get_broadcast_action_metrics, and :type, only this channel,
    # like "email" or "push". Other keys are not sent.
    # Returns the parsed response, `{ "metric" => { "series" => {...} } }`.
    def get_broadcast_metrics(broadcast_id, options = {})
      validate_whole_number!(broadcast_id, "broadcast_id")

      deliver(with_query(broadcast_path(broadcast_id, "metrics"), options, %i[period steps type]), nil, :get)
    end

    # Gets the link click metrics of a broadcast over time. options takes
    # :period and :steps, like #get_broadcast_action_metrics, and :unique,
    # true to count each person's clicks once. Other keys are not sent.
    # Returns the parsed response, `{ "links" => [...] }`.
    def get_broadcast_metrics_links(broadcast_id, options = {})
      validate_whole_number!(broadcast_id, "broadcast_id")
      path = broadcast_path(broadcast_id, "metrics", "links")

      deliver(with_query(path, options, %i[period steps unique]), nil, :get)
    end

    # Lists the times a broadcast was triggered, newest first. The API returns
    # 10 at a time unless you set :limit.
    #
    # options pages the list; each key is optional:
    #   :start - a trigger id; only triggers older than it are returned, so
    #            pass the last id of the previous page to get the next one
    #   :limit - the most triggers to return
    #
    # Stop paging when the last id on a page is 1: the API reads a :start of 1
    # as no :start and returns the newest page again, so following it loops.
    #
    # Other keys are not sent. Returns the parsed response,
    # `{ "triggers" => [...] }`.
    def get_broadcast_triggers(broadcast_id, options = {})
      validate_whole_number!(broadcast_id, "broadcast_id")

      deliver(with_query(broadcast_path(broadcast_id, "triggers"), options, %i[start limit]), nil, :get)
    end

    # Updates a broadcast action, by the action's numeric id. data is a Hash
    # of the fields to change, like `{ subject: "...", body: "..." }`, or
    # `{ sending_state: "draft" }` ("automatic", "draft" or "off"); only
    # those fields change, and later triggers use the updated action. For a
    # message with translations, :sending_state changes every language.
    # Returns the parsed response, `{ "action" => {...} }`.
    def update_broadcast_action(broadcast_id, action_id, data)
      validate_whole_number!(broadcast_id, "broadcast_id")
      validate_whole_number!(action_id, "action_id")
      validate_hash!(data, "data")

      deliver(broadcast_path(broadcast_id, "actions", action_id), data, :put)
    end

    # Updates the translation of a broadcast action in one language, such as
    # "fr". An empty string updates the default language. data is a Hash of
    # the fields to change, like #update_broadcast_action takes; only those
    # fields change. Returns the parsed response, `{ "action" => {...} }`.
    def update_broadcast_action_language(broadcast_id, action_id, language, data)
      validate_whole_number!(broadcast_id, "broadcast_id")
      validate_whole_number!(action_id, "action_id")
      validate_language!(language)
      validate_hash!(data, "data")

      deliver(broadcast_path(broadcast_id, "actions", action_id, "language", escape(language)), data, :put)
    end

    private

    def deliver(path, message, method = :post)
      response = @client.request(method, path, message)

      case response
      when Net::HTTPSuccess
        JSON.parse(response.body)
      when Net::HTTPBadRequest
        raise InvalidResponse.new(response.code, bad_request_reason(response.body), response)
      else
        raise InvalidResponse.new(response.code, response.body, response)
      end
    end

    # The send calls answer a 400 with `{"meta":{"error":…}}` and the imports
    # calls with `{"errors":[{"detail":…}]}`; anything else is shown as it came.
    def bad_request_reason(body)
      parsed = JSON.parse(body.to_s)
      return body unless parsed.is_a?(Hash)

      parsed.dig("meta", "error") || parsed.dig("errors", 0, "detail") || body
    rescue JSON::ParserError, TypeError
      body
    end

    def validate_request!(request, request_class)
      return if request.is_a?(request_class)

      raise ArgumentError, "request must be an instance of #{request_class}"
    end

    def validate_whole_number!(value, name)
      whole_number = (value.is_a?(Integer) || value.is_a?(String)) && value.to_s.match?(/\A\d+\z/)
      raise ArgumentError, "#{name} must be a whole number" unless whole_number
    end

    def validate_language!(language)
      raise ArgumentError, "language must be a string" unless language.is_a?(String)
    end

    def validate_hash!(value, name)
      raise ArgumentError, "#{name} must be a hash" unless value.is_a?(Hash)
    end

    def escape(value)
      Addressable::URI.encode_component(value.to_s, Addressable::URI::CharacterClasses::UNRESERVED)
    end

    # Appends the options named in `allowed` that have a value as a query string.
    def with_query(path, options, allowed)
      validate_hash!(options, "options")
      params = options.slice(*allowed).compact
      params.empty? ? path : "#{path}?#{URI.encode_www_form(params)}"
    end

    def send_email_path
      "/v1/send/email"
    end

    def send_push_path
      "/v1/send/push"
    end

    def send_sms_path
      "/v1/send/sms"
    end

    def send_whatsapp_path
      "/v1/send/whatsapp"
    end

    def send_inbox_message_path
      "/v1/send/inbox_message"
    end

    def send_in_app_path
      "/v1/send/in_app"
    end

    def trigger_broadcast_path(broadcast_id)
      "/v1/campaigns/#{broadcast_id}/triggers"
    end

    def imports_path
      "/v1/imports"
    end

    def import_path(import_id)
      "/v1/imports/#{import_id}"
    end

    def transactional_path(*segments)
      ["/v1/transactional", *segments].join("/")
    end

    def broadcast_path(*segments)
      ["/v1/broadcasts", *segments].join("/")
    end
  end
end

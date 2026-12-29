# frozen_string_literal: true

require "addressable/uri"
require "json"
require "net/http"

module Customerio
  class APIClient
    # The options #list_assets and #list_asset_folders send.
    ASSET_LIST_OPTIONS = %i[parent_folder_id direct_descendants_only page limit].freeze
    private_constant :ASSET_LIST_OPTIONS

    # The MIME type #create_asset sends for a file extension when it isn't
    # given one: the types the API accepts.
    ASSET_CONTENT_TYPES = {
      "bmp" => "image/bmp",
      "gif" => "image/gif",
      "jpeg" => "image/jpeg",
      "jpg" => "image/jpeg",
      "pdf" => "application/pdf",
      "png" => "image/png"
    }.freeze
    private_constant :ASSET_CONTENT_TYPES

    # How many bytes #create_asset reads from an IO at a time.
    ASSET_READ_CHUNK = 64 * 1024
    private_constant :ASSET_READ_CHUNK

    # The options #list_account_audit_logs sends.
    ACCOUNT_AUDIT_LOG_OPTIONS = %i[
      limit sort_order cursor user_id service_account_id ip_addr start_time
      end_time object_type object_id action attribute_name
    ].freeze
    private_constant :ACCOUNT_AUDIT_LOG_OPTIONS

    # The options #list_audit_logs sends: the account options and the two
    # campaign filters.
    AUDIT_LOG_OPTIONS = (ACCOUNT_AUDIT_LOG_OPTIONS + %i[campaign_id campaign_type]).freeze
    private_constant :AUDIT_LOG_OPTIONS

    # The API's own error for each required field of the push, SMS, WhatsApp,
    # inbox and in-app sends, raised by #send_push and the others when the
    # request leaves the field out.
    SEND_FIELD_ERRORS = {
      transactional_message_id: 'Missing required field: "transactional_message_id"',
      identifiers: 'Missing required field: "identifiers".'
    }.freeze
    private_constant :SEND_FIELD_ERRORS

    # The API's error for a collection source with no credentials, by
    # provider.
    COLLECTION_SOURCE_CREDENTIAL_ERRORS = {
      "s3" => "an s3 source needs access_key_id and secret_access_key",
      "gcs" => "a gcs source needs service_account_key",
      "azure" => "sas_url must be an https URL on blob.core.windows.net"
    }.freeze
    private_constant :COLLECTION_SOURCE_CREDENTIAL_ERRORS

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
      validate_send_fields!(req)

      deliver(send_push_path, req.message)
    end

    def send_sms(req)
      validate_request!(req, SendSMSRequest)
      validate_send_fields!(req)

      deliver(send_sms_path, req.message)
    end

    def send_whatsapp(req)
      validate_request!(req, SendWhatsAppRequest)
      validate_send_fields!(req)

      deliver(send_whatsapp_path, req.message)
    end

    def send_inbox_message(req)
      validate_request!(req, SendInboxMessageRequest)
      validate_send_fields!(req)

      deliver(send_inbox_message_path, req.message)
    end

    def send_in_app(req)
      validate_request!(req, SendInAppRequest)
      validate_send_fields!(req)

      deliver(send_in_app_path, req.message)
    end

    def trigger_broadcast(req)
      validate_request!(req, TriggerBroadcastRequest)

      deliver(trigger_broadcast_path(req.broadcast_id), req.message)
    end

    def create_import(req)
      validate_request!(req, CreateImportRequest)
      name = hash_value(req.message, :name)
      raise ArgumentError, "name must be a non-empty string" if name.nil? || (name.respond_to?(:empty?) && name.empty?)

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

    # Gets one trigger of a broadcast by the trigger's numeric id: when it
    # was created, scheduled, processed or canceled. Returns the parsed
    # response, `{ "trigger" => {...} }`.
    def get_broadcast_trigger_status(broadcast_id, trigger_id)
      validate_whole_number!(broadcast_id, "broadcast_id")
      validate_whole_number!(trigger_id, "trigger_id")

      deliver(campaigns_path(broadcast_id, "triggers", trigger_id), nil, :get)
    end

    # Lists the errors a broadcast trigger produced, such as problems in its
    # audience or data file, each a String like "line 2: ...".
    #
    # options pages the list; each key is optional:
    #   :start - the `next` value from the previous page
    #   :limit - the most errors to return
    #
    # Stop when `next` is 0 or `errors` is empty: a `:start` of 0 returns
    # the first page again, so following `next` blindly loops forever.
    #
    # Other keys are not sent. Returns the parsed response,
    # `{ "errors" => [...], "next" => ... }`.
    def get_broadcast_trigger_errors(broadcast_id, trigger_id, options = {})
      validate_whole_number!(broadcast_id, "broadcast_id")
      validate_whole_number!(trigger_id, "trigger_id")
      path = campaigns_path(broadcast_id, "triggers", trigger_id, "errors")

      deliver(with_query(path, options, %i[start limit]), nil, :get)
    end

    # Cancels a broadcast trigger you scheduled with :scheduled_at, before it
    # fires. The API answers 409 when the broadcast is resolving its audience,
    # already sending without a :rate_limit, or already sent; a rate-limited
    # send can be canceled while it sends, and people who already entered the
    # broadcast continue through it. The broadcast itself is not canceled, so
    # you can trigger it again. Returns the parsed response,
    # `{ "trigger" => {...} }`, with the trigger's cancelled_at set.
    def cancel_broadcast_trigger(broadcast_id, trigger_id)
      validate_whole_number!(broadcast_id, "broadcast_id")
      validate_whole_number!(trigger_id, "trigger_id")

      deliver(campaigns_path(broadcast_id, "triggers", trigger_id, "cancel"), nil, :post)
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

    # Finds the people with an email address. Returns the parsed response,
    # `{ "results" => [{ "id" => ..., "email" => ..., "cio_id" => ... }] }`,
    # with an empty list when nobody matches.
    def get_customers_by_email(email)
      raise ArgumentError, "email must be a non-empty string" unless email.is_a?(String) && !email.strip.empty?

      deliver(with_query(customers_path, { email: email }, %i[email]), nil, :get)
    end

    # Searches for people with a filter, like
    # `{ and: [{ segment: { id: 4 } }, { attribute: { field: "plan", operator: "eq", value: "pro" } }] }`.
    # The API returns 50 people at a time unless you set :limit.
    #
    # options pages the list; each key is optional:
    #   :start - the `next` cursor from the previous page
    #   :limit - the most people to return, up to 1000
    #
    # Other keys are not sent. Returns the parsed response,
    # `{ "identifiers" => [...], "ids" => [...], "next" => "..." }`.
    def search_customers(filter, options = {})
      validate_hash!(filter, "filter")

      deliver(with_query(customers_path, options, %i[start limit]), { filter: filter })
    end

    # Gets the attributes and devices of up to 100 people in one request;
    # the API looks up the first 100 ids and leaves out ids it can't find.
    # ids is an Array of identifiers, `id` values unless you set :id_type.
    #
    # options takes :id_type, the kind of identifier in ids: "id", "email",
    # "phone" or "cio_id". Without it, each value is read as an `id`, or as a
    # `cio_id` when it is one. Other keys are not sent. Returns the parsed
    # response, `{ "customers" => [...] }`.
    def get_customers_attributes(ids, options = {})
      valid = ids.is_a?(Array) && !ids.empty? && ids.all? { |id| id.is_a?(String) || id.is_a?(Integer) }
      raise ArgumentError, "ids must be a non-empty array of strings or integers" unless valid

      deliver(with_query(customers_path("attributes"), options, %i[id_type]), { ids: ids.map(&:to_s) })
    end

    # Gets a person's attributes, devices and identifiers.
    #
    # customer_id is the person's `id` unless you set :id_type in options:
    # "id", "email", "phone" or "cio_id". Without it, a `cio_id` value is
    # also found. The other #get_customer_* calls take :id_type the same way.
    # Other keys are not sent. Returns the parsed response,
    # `{ "customer" => {...} }`.
    def get_customer_attributes(customer_id, options = {})
      get_customer_resource(customer_id, "attributes", options, %i[id_type])
    end

    # Lists a person's activities, like attribute changes, events and
    # messages. The API returns 10 at a time unless you set :limit.
    #
    # options filters and pages the list; each key is optional:
    #   :id_type - the kind of identifier customer_id is, like #get_customer_attributes
    #   :start   - the `next` cursor from the previous page
    #   :limit   - the most activities to return, up to 100
    #   :type    - only this kind of activity, like "event" or "attribute_change"
    #   :name    - with :type, only the event or attribute with this name
    #
    # Other keys are not sent. Returns the parsed response,
    # `{ "activities" => [...], "next" => "..." }`.
    def get_customer_activities(customer_id, options = {})
      get_customer_resource(customer_id, "activities", options, %i[id_type start limit type name])
    end

    # Lists the messages sent to a person. Without :start_ts and :end_ts the
    # API returns the last 6 months, 50 at a time unless you set :limit.
    #
    # options filters and pages the list; each key is optional:
    #   :id_type           - the kind of identifier customer_id is, like #get_customer_attributes
    #   :start             - the `next` cursor from the previous page
    #   :limit             - the most messages to return, up to 1000
    #   :start_ts, :end_ts - only messages created in this window (Unix seconds)
    #
    # Other keys are not sent. Returns the parsed response,
    # `{ "messages" => [...], "next" => "..." }`.
    def get_customer_messages(customer_id, options = {})
      get_customer_resource(customer_id, "messages", options, %i[id_type start limit start_ts end_ts])
    end

    # Lists the objects a person is related to.
    #
    # options pages the list; each key is optional:
    #   :id_type - the kind of identifier customer_id is, like #get_customer_attributes
    #   :start   - the `next` cursor from the previous page
    #   :limit   - the most relationships to return
    #
    # Other keys are not sent. Returns the parsed response,
    # `{ "cio_relationships" => [...], "next" => "..." }`.
    def get_customer_relationships(customer_id, options = {})
      get_customer_resource(customer_id, "relationships", options, %i[id_type start limit])
    end

    # Lists the segments a person belongs to. options takes :id_type, like
    # #get_customer_attributes; other keys are not sent. Returns the parsed
    # response, `{ "segments" => [...] }`.
    def get_customer_segments(customer_id, options = {})
      get_customer_resource(customer_id, "segments", options, %i[id_type])
    end

    # Gets a person's subscription preferences: the topics they are
    # subscribed to, and the text of the subscription center.
    #
    # options takes :id_type, like #get_customer_attributes, and :language,
    # a language tag like "fr" to get the text in that language. Other keys
    # are not sent. Returns the parsed response, `{ "customer" => {...} }`.
    def get_customer_subscription_preferences(customer_id, options = {})
      get_customer_resource(customer_id, "subscription_preferences", options, %i[id_type language])
    end

    # Lists the senders a person has opted out of, on every channel.
    # customer_id is the person's `id` or `cio_id`. Returns the parsed
    # response, `{ "optouts" => [{ "from" => ..., "channel" => "sms" }] }`.
    def get_customer_optouts(customer_id)
      get_customer_resource(customer_id, "optouts", {}, [])
    end

    # Opts a person out of senders, or back in to them. customer_id is the
    # person's `id` or `cio_id`. optouts is a non-empty Array with one Hash
    # per sender and channel, like
    # `[{ from: "+15551234567", optout: true, channel: "sms" }]`:
    #   :from    - the sender, as #get_customer_optouts lists it
    #   :optout  - true opts the person out of the sender, false opts them back in
    #   :channel - "sms" or "whatsapp"; the API uses "sms" when it is left out
    #
    # The entries are sent as given and the API checks them: a blank :from or
    # an unknown :channel is a 400, and a person who doesn't exist a 404. The
    # API applies the change asynchronously, so a read right after may not
    # show it yet. Returns nil, because the API answers 204 No Content.
    def update_customer_optouts(customer_id, optouts)
      validate_customer_id!(customer_id)
      raise ArgumentError, "optouts must be a non-empty array" unless optouts.is_a?(Array) && !optouts.empty?

      deliver(customers_path(escape(customer_id), "optouts"), { optouts: optouts }, :put)
    end

    # Lists the people in the workspace who have opted out of a sender, on
    # every channel (SMS and WhatsApp), one page at a time.
    #
    # options filters and pages the list; each key is optional:
    #   :from  - only people opted out of this sender, on any channel: for
    #            SMS a sender phone number (E.164), an alphanumeric sender ID
    #            or a messaging-service SID, for WhatsApp the sender phone
    #            number
    #   :start - the `next` value of the previous page
    #   :limit - the most people to return on a page, up to 1000 (100 by
    #            default)
    #
    # Other keys are not sent, nor are nil values. Returns the parsed
    # response, `{ "optouts" => [...], "next" => "..." }`. Each item is one
    # person, with their `customer_id`, `cio_id` and `optouts`: the senders
    # they have opted out of, each `{ "channel" => "sms", "from" => ... }`
    # as #get_customer_optouts lists them. Pass `next` as :start to read the
    # next page; `next` is absent or empty on the last page.
    def list_optouts(options = {})
      deliver(with_query(optouts_path, options, %i[from start limit]), nil, :get)
    end

    # Lists the segments in the workspace, without their members. Returns the
    # parsed response, `{ "segments" => [...] }`.
    def list_segments
      deliver(segments_path, nil, :get)
    end

    # Gets a segment by its numeric id. Returns the parsed response,
    # `{ "segment" => {...} }`.
    def get_segment(segment_id)
      validate_whole_number!(segment_id, "segment_id")

      deliver(segments_path(segment_id), nil, :get)
    end

    # Counts the people in a segment. Returns the parsed response,
    # `{ "segment_id" => ..., "count" => ... }`.
    def get_segment_customer_count(segment_id)
      validate_whole_number!(segment_id, "segment_id")

      deliver(segments_path(segment_id, "customer_count"), nil, :get)
    end

    # Lists the people in a segment. The API returns 1000 at a time unless
    # you set :limit.
    #
    # options pages the list; each key is optional:
    #   :start - the `next` cursor from the previous page
    #   :limit - the most people to return, up to 30000
    #
    # An empty `next` means there are no more pages, and a page with nobody
    # on it has nil `ids` and `identifiers`. Other keys are not sent.
    # Returns the parsed response,
    # `{ "segment_id" => ..., "ids" => [...], "identifiers" => [...], "next" => "..." }`.
    def get_segment_membership(segment_id, options = {})
      validate_whole_number!(segment_id, "segment_id")

      deliver(with_query(segments_path(segment_id, "membership"), options, %i[start limit]), nil, :get)
    end

    # Lists what uses a segment: the ids of the automations (`campaigns`) and
    # of the sent and draft one-time sends (`sent_newsletters`,
    # `draft_newsletters`) that reference it. Returns the parsed response,
    # `{ "used_by" => { "segment_id" => ..., "campaigns" => [...], ... } }`.
    def get_segment_used_by(segment_id)
      validate_whole_number!(segment_id, "segment_id")

      deliver(segments_path(segment_id, "used_by"), nil, :get)
    end

    # Creates an empty manual segment. name is a non-empty String; description
    # is an optional String, left out when nil. Add people to the segment with
    # Client#add_customers_to_segment. Data-driven segments can't be created
    # this way. Returns the parsed response, `{ "segment" => {...} }`, with the
    # new segment's numeric `id`.
    def create_segment(name, description = nil)
      raise ArgumentError, "name must be a non-empty string" unless name.is_a?(String) && !name.empty?

      segment = { name: name }
      segment[:description] = description unless description.nil?

      deliver(segments_path, { segment: segment })
    end

    # Deletes a manual segment by its numeric id. The API refuses (422) to
    # delete a data-driven or snapshot segment, or a manual segment that
    # another segment, an automation, an unsent one-time send or a SQL import
    # uses; #get_segment_used_by lists the automations and one-time sends.
    # Returns nil, because the API answers 204 No Content.
    def delete_segment(segment_id)
      validate_whole_number!(segment_id, "segment_id")

      deliver(segments_path(segment_id), nil, :delete)
    end

    # Lists the recent exports in the workspace, newest first. Each export has
    # its `id`, `type` (like "customers" or "deliveries"), `status`
    # ("pending", "done" or "failed") and row `total`. Returns the parsed
    # response, `{ "exports" => [...] }`, where `exports` is nil when there
    # are none.
    def list_exports
      deliver(exports_path, nil, :get)
    end

    # Gets an export by its numeric id. Its `status` is "done" once the file
    # is ready for #download_export. Returns the parsed response,
    # `{ "export" => {...} }`.
    def get_export(export_id)
      validate_whole_number!(export_id, "export_id")

      deliver(exports_path(export_id), nil, :get)
    end

    # Gets a signed link to an export's file; it doesn't fetch the file. The
    # link expires after 15 minutes. The API answers 404 while the export
    # isn't ready and 410 once it has expired. Returns the parsed response,
    # `{ "url" => "..." }`.
    def download_export(export_id)
      validate_whole_number!(export_id, "export_id")

      deliver(exports_path(export_id, "download"), nil, :get)
    end

    # Starts an export of the people who match a filter, built like the filter
    # #search_customers takes, such as `{ and: [{ segment: { id: 4 } }] }`.
    # attributes is an optional Array of attribute names to add as columns,
    # left out when nil. The export runs in the background: poll #get_export
    # with the returned `id` until its `status` is "done". Returns the parsed
    # response, `{ "export" => {...} }`.
    def create_customers_export(filters, attributes = nil)
      raise ArgumentError, "filters must be a non-empty hash" unless filters.is_a?(Hash) && !filters.empty?

      body = { filters: filters }
      body[:attributes] = attributes unless attributes.nil?

      deliver(exports_path("customers"), body)
    end

    # Starts an export of deliveries (individual messages).
    #
    # options picks what to export; each key is optional:
    #   :newsletter_id            - a one-time send
    #   :campaign_id              - an automation
    #   :action_id                - one action
    #   :template_id              - one message template
    #   :transactional_message_id - a transactional message
    #   :start, :end              - only deliveries created in this window (Unix seconds)
    #   :attributes               - an Array of person attribute names to add as columns
    #   :metric                   - only deliveries with this metric, like "delivered"
    #   :drafts                   - true to export drafts (messages not sent yet)
    #                               instead of sent messages
    #
    # Send one id. With several, only the first of :action_id, :campaign_id,
    # :template_id, :newsletter_id and :transactional_message_id counts; with
    # none, the export holds every delivery in the window. Without :start it
    # covers the last 6 months, or every delivery of a one-time send, and the
    # API refuses a window over 1 year.
    #
    # Other keys are not sent, nor are nil values. The export runs in the
    # background: poll #get_export with the returned `id` until its `status`
    # is "done". Returns the parsed response, `{ "export" => {...} }`.
    def create_deliveries_export(options = {})
      validate_hash!(options, "options")
      fields = %i[
        newsletter_id campaign_id action_id template_id transactional_message_id
        start end attributes metric drafts
      ]

      deliver(exports_path("deliveries"), options.slice(*fields).compact)
    end

    # Lists the object types in the workspace, like "Companies" or "Accounts".
    # Each type's `id` is the object_type_id the other object calls take.
    # Deleted types are left out. Returns the parsed response,
    # `{ "types" => [...] }`.
    def list_object_types
      deliver(object_types_path, nil, :get)
    end

    # Finds the objects of one type that match a filter, like
    # `{ and: [{ object_attribute: { field: "plan", operator: "eq", value: "pro", type_id: "1" } }] }`.
    # object_type_id is the type's numeric id, as an Integer or a String of
    # digits, and is sent as a String, which is what the API reads. Each
    # `object_attribute` condition needs a `type_id` that matches it. This only
    # reads: nothing is created or changed. A type that doesn't exist returns
    # empty lists. The API returns 50 objects at a time unless you set :limit.
    #
    # options pages the list; each key is optional:
    #   :start - the `next` cursor from the previous page
    #   :limit - the most objects to return, up to 1000
    #
    # An object can appear on more than one page. Other keys are not sent.
    # Returns the parsed response,
    # `{ "identifiers" => [...], "ids" => [...], "next" => "..." }`.
    def find_objects(object_type_id, filter, options = {})
      validate_whole_number!(object_type_id, "object_type_id")
      raise ArgumentError, "filter must be a non-empty hash" unless filter.is_a?(Hash) && !filter.empty?

      body = { object_type_id: object_type_id.to_s, filter: filter }

      deliver(with_query(objects_path, options, %i[start limit]), body)
    end

    # Gets an object's attributes, with when each was set, and its
    # identifiers. object_type_id is the type's numeric id, as an Integer or
    # a String of digits.
    #
    # object_id is the object's `object_id` unless you set :id_type in
    # options: "object_id" or "cio_object_id". Other keys are not sent.
    # Returns the parsed response, `{ "object" => {...} }`.
    def get_object_attributes(object_type_id, object_id, options = {})
      get_object_resource(object_type_id, object_id, "attributes", options, %i[id_type])
    end

    # Lists the people related to an object. The API returns 50 at a time
    # unless you set :limit.
    #
    # options pages the list; each key is optional:
    #   :id_type - the kind of identifier object_id is, like #get_object_attributes
    #   :start   - the `next` cursor from the previous page
    #   :limit   - the most relationships to return, up to 1000
    #
    # An empty `next` means there are no more pages. Other keys are not sent.
    # Returns the parsed response,
    # `{ "cio_relationships" => [...], "next" => "..." }`.
    def get_object_relationships(object_type_id, object_id, options = {})
      get_object_resource(object_type_id, object_id, "relationships", options, %i[id_type start limit])
    end

    # Lists the activities across the workspace, newest first, like its
    # activity log: attribute changes, events, messages and more. Activity
    # from the past 30 days is always listed; older activity may not be. The
    # API returns 10 at a time unless you set :limit.
    #
    # options filters and pages the list; each key is optional:
    #   :start       - the `next` cursor from the previous page
    #   :limit       - the most activities to return, up to 100
    #   :type        - only this kind of activity, like "event" or "attribute_change"
    #   :name        - with :type, only the event or attribute with this name
    #   :deleted     - true to also list the activities of people who were deleted
    #   :customer_id - only this person's activities
    #   :id_type     - the kind of identifier :customer_id is, like #get_customer_attributes
    #
    # Other keys are not sent, nor are nil values. Returns the parsed
    # response, `{ "activities" => [...], "next" => "..." }`.
    def list_activities(options = {})
      allowed = %i[start limit type name deleted customer_id id_type]

      deliver(with_query(activities_path, options, allowed), nil, :get)
    end

    # Lists the deliveries (individual messages) across the workspace, newest
    # first, with each one's metrics. Without :start_ts and :end_ts the API
    # returns the last 6 months, and it searches 6 months at most; it returns
    # 50 at a time unless you set :limit.
    #
    # options filters and pages the list; each key is optional:
    #   :start                 - the `next` cursor from the previous page
    #   :limit                 - the most messages to return, up to 1000
    #   :type                  - only this channel, like "email" or "push"
    #   :metric                - only messages with this metric, like "delivered"
    #   :drafts                - true to list drafts (messages not sent yet)
    #                            instead of sent messages
    #   :campaign_id           - only the messages of this automation
    #   :newsletter_id         - only the messages of this one-time send
    #   :action_id             - only the messages of this action
    #   :start_ts, :end_ts     - only messages created in this window (Unix seconds)
    #   :get_tracked_responses - true to include in-app survey responses
    #
    # Send at most one of :campaign_id, :newsletter_id and :action_id; the API
    # answers 400 for more. Other keys are not sent, nor are nil values.
    # Returns the parsed response, `{ "messages" => [...], "next" => "..." }`.
    def list_messages(options = {})
      allowed = %i[
        start limit type metric drafts campaign_id newsletter_id action_id
        start_ts end_ts get_tracked_responses
      ]

      deliver(with_query(messages_path, options, allowed), nil, :get)
    end

    # Gets one delivery (an individual message) and its metrics. message_id
    # is the delivery's `id`, like the `id` of an item from #list_messages.
    # options takes :get_tracked_responses, true to include the delivery's
    # in-app survey responses. Other keys are not sent.
    # Returns the parsed response, `{ "message" => {...} }`.
    def get_message(message_id, options = {})
      validate_message_id!(message_id)

      deliver(with_query(messages_path(escape(message_id)), options, %i[get_tracked_responses]), nil, :get)
    end

    # Gets the archived copy of a delivery: what was sent, like its recipient,
    # subject and body. The API allows 100 of these calls a day and answers
    # 429 past that. Returns the parsed response,
    # `{ "archived_message" => {...} }`.
    def get_archived_message(message_id)
      validate_message_id!(message_id)

      deliver(messages_path(escape(message_id), "archived_message"), nil, :get)
    end

    # Lists the snippets in the workspace: pieces of reusable content, like a
    # common footer for your emails. Each snippet has its `name`, `value` and
    # `updated_at` (Unix seconds). Returns the parsed response,
    # `{ "snippets" => [...] }`.
    def list_snippets
      deliver(snippets_path, nil, :get)
    end

    # Creates a snippet. name is the snippet's unique name and value its
    # content, in plain text or Liquid; both are non-empty Strings, and the
    # API trims leading and trailing whitespace from them. The API answers
    # 422 when a snippet with that name already exists, or when the Liquid in
    # value doesn't validate. Returns the parsed response,
    # `{ "snippet" => {...} }`.
    def create_snippet(name, value)
      validate_non_empty_string!(name, "name")
      validate_non_empty_string!(value, "value")

      deliver(snippets_path, { name: name, value: value })
    end

    # Creates or updates the snippet with that name: a new snippet when no
    # snippet has the name, otherwise the existing snippet gets the new value.
    # Takes name and value like #create_snippet. Returns the parsed response,
    # `{ "snippet" => {...} }`.
    def update_snippet(name, value)
      validate_non_empty_string!(name, "name")
      validate_non_empty_string!(value, "value")

      deliver(snippets_path, { name: name, value: value }, :put)
    end

    # Deletes a snippet by its name. Only a snippet that is not in use can be
    # deleted: the API answers 400 for a snippet that is in use, and 404 for
    # one that doesn't exist. Returns nil, because the API answers 204 No
    # Content.
    def delete_snippet(name)
      validate_non_empty_string!(name, "name")

      deliver(snippets_path(escape(name)), nil, :delete)
    end

    # Lists the reporting webhooks in the workspace: the URLs that Customer.io
    # posts message and subscription events to as they happen. Each webhook
    # has its numeric `id`, `name`, `endpoint`, `events` and settings.
    # Returns the parsed response, `{ "reporting_webhooks" => [...] }`, where
    # `reporting_webhooks` is nil when there are none.
    def list_reporting_webhooks
      deliver(reporting_webhooks_path, nil, :get)
    end

    # Creates a reporting webhook. webhook is a Hash, sent as given, like
    # `{ name: "Deliveries", endpoint: "https://example.com/hook", events: ["email_delivered"] }`:
    #   :endpoint        - the URL to post events to; a non-empty String, required
    #   :events          - the event types to post, like "email_sent" or
    #                      "customer_unsubscribed"; an enabled webhook needs at least one
    #   :name            - the webhook's name
    #   :disabled        - true to create the webhook without posting events
    #   :full_resolution - true to post every open and click, false (the
    #                      default) to post only unique ones
    #   :with_content    - true to add the message content to `sent` events,
    #                      and more detail to some subscription and consent events
    #
    # Unless :disabled is true, the webhook starts posting events to the
    # endpoint as soon as it is created. Returns the parsed response: the new
    # webhook, `{ "id" => ..., "name" => ..., "endpoint" => ..., ... }`.
    def create_reporting_webhook(webhook)
      validate_hash!(webhook, "webhook")
      validate_non_empty_string!(webhook.fetch(:endpoint) { webhook["endpoint"] }, "endpoint")

      deliver(reporting_webhooks_path, webhook)
    end

    # Gets a reporting webhook by its numeric id. Returns the parsed response:
    # the webhook, `{ "id" => ..., "name" => ..., "endpoint" => ..., ... }`.
    def get_reporting_webhook(webhook_id)
      validate_whole_number!(webhook_id, "webhook_id")

      deliver(reporting_webhooks_path(webhook_id), nil, :get)
    end

    # Updates a reporting webhook, by its numeric id. updates is a Hash of the
    # fields to change, sent as given, like `{ disabled: true }` or
    # `{ events: ["email_sent", "email_bounced"] }`; it takes the fields
    # #create_reporting_webhook takes. Only those fields change, and :events
    # replaces the whole list. Returns the parsed response: the updated
    # webhook, `{ "id" => ..., "name" => ..., "endpoint" => ..., ... }`.
    def update_reporting_webhook(webhook_id, updates)
      validate_whole_number!(webhook_id, "webhook_id")
      validate_hash!(updates, "updates")

      deliver(reporting_webhooks_path(webhook_id), updates, :put)
    end

    # Deletes a reporting webhook by its numeric id, which stops its events.
    # Returns nil, because the API answers 204 No Content.
    def delete_reporting_webhook(webhook_id)
      validate_whole_number!(webhook_id, "webhook_id")

      deliver(reporting_webhooks_path(webhook_id), nil, :delete)
    end

    # Lists the campaigns (automations) in the workspace. Returns the parsed
    # response, `{ "campaigns" => [...] }`.
    def list_campaigns
      deliver(campaigns_path, nil, :get)
    end

    # Gets a campaign by its numeric id. Returns the parsed response,
    # `{ "campaign" => {...} }`.
    def get_campaign(campaign_id)
      validate_whole_number!(campaign_id, "campaign_id")

      deliver(campaigns_path(campaign_id), nil, :get)
    end

    # Lists a campaign's actions, the tiles of its workflow. The API returns
    # 10 at a time unless you set :limit.
    #
    # options pages the list; each key is optional:
    #   :start - the `next` cursor from the previous page
    #   :limit - the most actions to return
    #   :sort  - "desc" for the newest first; the default is oldest first
    #
    # Other keys are not sent. Returns the parsed response,
    # `{ "actions" => [...], "next" => "..." }`.
    def get_campaign_actions(campaign_id, options = {})
      validate_whole_number!(campaign_id, "campaign_id")

      deliver(with_query(campaigns_path(campaign_id, "actions"), options, %i[start limit sort]), nil, :get)
    end

    # Gets one action of a campaign by the action's numeric id. Returns the
    # parsed response, `{ "action" => {...} }`.
    def get_campaign_action(campaign_id, action_id)
      validate_whole_number!(campaign_id, "campaign_id")
      validate_whole_number!(action_id, "action_id")

      deliver(campaigns_path(campaign_id, "actions", action_id), nil, :get)
    end

    # Gets the translation of a campaign action in one language, such as
    # "fr". An empty string gets the default language. Returns the parsed
    # response, `{ "action" => {...} }`.
    def get_campaign_action_language(campaign_id, action_id, language)
      validate_whole_number!(campaign_id, "campaign_id")
      validate_whole_number!(action_id, "action_id")
      validate_language!(language)

      deliver(campaigns_path(campaign_id, "actions", action_id, "language", escape(language)), nil, :get)
    end

    # Gets the metrics of a campaign action over time. For a message with
    # translations, pass its multi_language_branch_action_id to get the
    # total and a breakdown per language.
    #
    # options sets the window; each key is optional:
    #   :version      - "2" to report on the window set by :start, :end and :res
    #   :start, :end  - with version "2", the window (Unix seconds); required then
    #   :res          - with version "2", the step: "hours", "days", "weeks" or
    #                   "months"; required then
    #   :tz           - with version "2", the time zone of the window, like
    #                   "America/New_York"; UTC when not set
    #
    # Without :version the API reports on its default window, in Eastern time.
    # The API takes the channel from the action itself. Other keys are not
    # sent. Returns the parsed response, `{ "metric" => { "series" => {...} } }`.
    def get_campaign_action_metrics(campaign_id, action_id, options = {})
      validate_whole_number!(campaign_id, "campaign_id")
      validate_whole_number!(action_id, "action_id")
      path = campaigns_path(campaign_id, "actions", action_id, "metrics")

      deliver(with_query(path, options, %i[version start end res tz]), nil, :get)
    end

    # Gets the link click metrics of a campaign action over time.
    #
    # options sets the window; each key is optional:
    #   :period - "hours", "days", "weeks" or "months"
    #   :steps  - how many periods to return
    #   :unique - true to count each person's clicks once
    #
    # Other keys are not sent. Returns the parsed response, `{ "links" => [...] }`.
    def get_campaign_action_metrics_links(campaign_id, action_id, options = {})
      validate_whole_number!(campaign_id, "campaign_id")
      validate_whole_number!(action_id, "action_id")
      path = campaigns_path(campaign_id, "actions", action_id, "metrics", "links")

      deliver(with_query(path, options, %i[period steps unique]), nil, :get)
    end

    # Gets the metrics of a campaign over time. options takes :version,
    # :start, :end, :res and :tz, like #get_campaign_action_metrics, and
    # :type, only this channel, like "email" or "push". Other keys are not
    # sent. Returns the parsed response, `{ "metric" => { "series" => {...} } }`.
    def get_campaign_metrics(campaign_id, options = {})
      validate_whole_number!(campaign_id, "campaign_id")
      query = %i[version start end res tz type]

      deliver(with_query(campaigns_path(campaign_id, "metrics"), options, query), nil, :get)
    end

    # Gets the link click metrics of a campaign over time. options takes
    # :period, :steps and :unique, like #get_campaign_action_metrics_links.
    # Other keys are not sent. Returns the parsed response, `{ "links" => [...] }`.
    def get_campaign_metrics_links(campaign_id, options = {})
      validate_whole_number!(campaign_id, "campaign_id")
      path = campaigns_path(campaign_id, "metrics", "links")

      deliver(with_query(path, options, %i[period steps unique]), nil, :get)
    end

    # Gets a campaign's journey metrics: for the journeys that started in each
    # step of the window, how many were messaged, converted, finished and so on.
    #
    # options sets the window; every key is required:
    #   :start, :end  - the window (Unix seconds)
    #   :resolution   - the step: "hours", "days", "weeks" or "months"
    #
    # Other keys are not sent. Returns the parsed response,
    # `{ "journey_metric" => { "started" => [...], ... } }`.
    def get_campaign_journey_metrics(campaign_id, options)
      validate_whole_number!(campaign_id, "campaign_id")
      validate_hash!(options, "options")
      validate_whole_number!(options[:start], "start")
      validate_whole_number!(options[:end], "end")
      validate_non_empty_string!(options[:resolution], "resolution")
      path = campaigns_path(campaign_id, "journey_metrics")

      deliver(with_query(path, options, %i[start end resolution]), nil, :get)
    end

    # Lists the messages a campaign sent, newest first. Without :start_ts and
    # :end_ts the API returns the last 6 months; it returns 50 at a time
    # unless you set :limit.
    #
    # options filters and pages the list; each key is optional:
    #   :start                 - the `next` cursor from the previous page
    #   :limit                 - the most messages to return, up to 1000
    #   :type                  - only this channel, like "email" or "push"
    #   :metric                - only messages with this metric, like "delivered"
    #   :drafts                - true to list drafts (messages not sent yet)
    #                            instead of sent messages
    #   :start_ts, :end_ts     - only messages created in this window (Unix seconds)
    #   :get_tracked_responses - true to include in-app survey responses
    #
    # Other keys are not sent, nor are nil values. Returns the parsed
    # response, `{ "messages" => [...], "next" => "..." }`.
    def get_campaign_messages(campaign_id, options = {})
      validate_whole_number!(campaign_id, "campaign_id")
      query = %i[start limit type metric drafts start_ts end_ts get_tracked_responses]

      deliver(with_query(campaigns_path(campaign_id, "messages"), options, query), nil, :get)
    end

    # Updates a campaign action, by the action's numeric id. data is a Hash of
    # the fields to change, like `{ subject: "...", body: "..." }`, or
    # `{ sending_state: "draft" }` ("automatic", "draft" or "off"); only
    # those fields change. Returns the parsed response, `{ "action" => {...} }`.
    def update_campaign_action(campaign_id, action_id, data)
      validate_whole_number!(campaign_id, "campaign_id")
      validate_whole_number!(action_id, "action_id")
      validate_hash!(data, "data")

      deliver(campaigns_path(campaign_id, "actions", action_id), data, :put)
    end

    # Updates the translation of a campaign action in one language, such as
    # "fr". An empty string updates the default language. data is a Hash of
    # the fields to change, like #update_campaign_action takes; only those
    # fields change. Returns the parsed response, `{ "action" => {...} }`.
    def update_campaign_action_language(campaign_id, action_id, language, data)
      validate_whole_number!(campaign_id, "campaign_id")
      validate_whole_number!(action_id, "action_id")
      validate_language!(language)
      validate_hash!(data, "data")

      deliver(campaigns_path(campaign_id, "actions", action_id, "language", escape(language)), data, :put)
    end

    # Lists the one-time sends (newsletters) in the workspace.
    #
    # options pages and sorts the list; each key is optional:
    #   :start - the `next` cursor from the previous page
    #   :limit - the most newsletters to return, up to 100
    #   :sort  - "asc" for chronological order, "desc" for the newest first
    #
    # Other keys are not sent, nor are nil values. Returns the parsed
    # response, `{ "newsletters" => [...], "next" => "..." }`. Stop when
    # `next` is empty or `newsletters` is empty: a `:start` of "" with a
    # `:limit` returns the first page again, so following `next` loops forever.
    def list_newsletters(options = {})
      deliver(with_query(newsletters_path, options, %i[start limit sort]), nil, :get)
    end

    # Gets a one-time send (newsletter) by its numeric id. Returns the parsed
    # response, `{ "newsletter" => {...} }`.
    def get_newsletter(newsletter_id)
      validate_whole_number!(newsletter_id, "newsletter_id")

      deliver(newsletters_path(newsletter_id), nil, :get)
    end

    # Lists the content variants of a newsletter: one per language, and one
    # per message of an A/B test. Returns the parsed response,
    # `{ "contents" => [...] }`.
    def get_newsletter_contents(newsletter_id)
      validate_whole_number!(newsletter_id, "newsletter_id")

      deliver(newsletters_path(newsletter_id, "contents"), nil, :get)
    end

    # Gets one content variant of a newsletter by the variant's numeric id.
    # Returns the parsed response, `{ "content" => {...} }`.
    def get_newsletter_content(newsletter_id, content_id)
      validate_whole_number!(newsletter_id, "newsletter_id")
      validate_whole_number!(content_id, "content_id")

      deliver(newsletters_path(newsletter_id, "contents", content_id), nil, :get)
    end

    # Gets the variant of a newsletter in one language, such as "fr". An
    # empty string gets the default language. Returns the parsed response,
    # `{ "content" => {...} }`; the API answers 400 when the newsletter has
    # no variant in that language.
    def get_newsletter_language(newsletter_id, language)
      validate_whole_number!(newsletter_id, "newsletter_id")
      validate_language!(language)

      deliver(newsletters_path(newsletter_id, "language", escape(language)), nil, :get)
    end

    # Gets the metrics of a newsletter over time, oldest first.
    #
    # options sets the window; each key is optional:
    #   :period - "hours", "days", "weeks" or "months"
    #   :steps  - how many periods to return
    #
    # Other keys are not sent. Returns the parsed response,
    # `{ "metric" => { "series" => {...} } }`.
    def get_newsletter_metrics(newsletter_id, options = {})
      validate_whole_number!(newsletter_id, "newsletter_id")

      deliver(with_query(newsletters_path(newsletter_id, "metrics"), options, %i[period steps]), nil, :get)
    end

    # Gets the link click metrics of a newsletter over time. options takes
    # :period and :steps, like #get_newsletter_metrics, and :unique, true to
    # count each person's clicks once. Other keys are not sent. Returns the
    # parsed response, `{ "links" => [...] }`.
    def get_newsletter_metrics_links(newsletter_id, options = {})
      validate_whole_number!(newsletter_id, "newsletter_id")
      path = newsletters_path(newsletter_id, "metrics", "links")

      deliver(with_query(path, options, %i[period steps unique]), nil, :get)
    end

    # Gets the metrics of one content variant of a newsletter over time.
    # options takes :period and :steps, like #get_newsletter_metrics. Other
    # keys are not sent. Returns the parsed response,
    # `{ "metric" => { "series" => {...} } }`.
    def get_newsletter_content_metrics(newsletter_id, content_id, options = {})
      validate_whole_number!(newsletter_id, "newsletter_id")
      validate_whole_number!(content_id, "content_id")
      path = newsletters_path(newsletter_id, "contents", content_id, "metrics")

      deliver(with_query(path, options, %i[period steps]), nil, :get)
    end

    # Gets the link click metrics of one content variant of a newsletter over
    # time. options takes :period, :steps and :unique, like
    # #get_newsletter_metrics_links. Other keys are not sent. Returns the
    # parsed response, `{ "links" => [...] }`.
    def get_newsletter_content_metrics_links(newsletter_id, content_id, options = {})
      validate_whole_number!(newsletter_id, "newsletter_id")
      validate_whole_number!(content_id, "content_id")
      path = newsletters_path(newsletter_id, "contents", content_id, "metrics", "links")

      deliver(with_query(path, options, %i[period steps unique]), nil, :get)
    end

    # Lists the messages a newsletter sent. Without :start_ts and :end_ts the
    # API returns every message of the newsletter.
    #
    # options filters and pages the list; each key is optional:
    #   :start                 - the `next` cursor from the previous page
    #   :limit                 - the most messages to return
    #   :metric                - only messages with this metric, like "delivered"
    #   :start_ts, :end_ts     - only messages created in this window (Unix seconds)
    #   :get_tracked_responses - true to include in-app survey responses
    #
    # Other keys are not sent, nor are nil values. Returns the parsed
    # response, `{ "messages" => [...], "next" => "..." }`.
    def get_newsletter_messages(newsletter_id, options = {})
      validate_whole_number!(newsletter_id, "newsletter_id")
      query = %i[start limit metric start_ts end_ts get_tracked_responses]

      deliver(with_query(newsletters_path(newsletter_id, "messages"), options, query), nil, :get)
    end

    # Lists the A/B test groups of a newsletter, with the content variant ids
    # of each. Returns the parsed response, `{ "test_groups" => [...] }`.
    def get_newsletter_test_groups(newsletter_id)
      validate_whole_number!(newsletter_id, "newsletter_id")

      deliver(newsletters_path(newsletter_id, "test_groups"), nil, :get)
    end

    # Gets the variant of a newsletter A/B test group in one language, such as
    # "fr". An empty string gets the group's default language. Returns the
    # parsed response, `{ "content" => {...} }`; the API answers 400 when the
    # group has no variant in that language.
    def get_newsletter_test_group_language(newsletter_id, test_group_id, language)
      validate_whole_number!(newsletter_id, "newsletter_id")
      validate_whole_number!(test_group_id, "test_group_id")
      validate_language!(language)

      path = newsletters_path(newsletter_id, "test_group", test_group_id, "language", escape(language))
      deliver(path, nil, :get)
    end

    # Updates one content variant of a newsletter, by the variant's numeric
    # id. data is a Hash of the fields to change, like
    # `{ subject: "...", body: "..." }`; only those fields change. A sent
    # newsletter can't be changed. Returns the parsed response,
    # `{ "content" => {...} }`.
    def update_newsletter_content(newsletter_id, content_id, data)
      validate_whole_number!(newsletter_id, "newsletter_id")
      validate_whole_number!(content_id, "content_id")
      validate_hash!(data, "data")

      deliver(newsletters_path(newsletter_id, "contents", content_id), data, :put)
    end

    # Adds a translation to a newsletter. data is a Hash with the :language
    # of the new variant, like "fr", and its content, like
    # `{ language: "fr", subject: "...", body: "..." }`. Send the content
    # the newsletter's channel requires (an email needs :subject and :body),
    # or the API answers 422. For a newsletter with A/B test groups, use
    # #create_newsletter_test_group_language.
    # Returns the parsed response, `{ "newsletter" => {...} }`, with the new
    # variant in its content_ids.
    def create_newsletter_language(newsletter_id, data)
      validate_whole_number!(newsletter_id, "newsletter_id")
      validate_hash!(data, "data")

      deliver(newsletters_path(newsletter_id, "language"), data)
    end

    # Updates the variant of a newsletter in one language, such as "fr". An
    # empty string updates the default language. data is a Hash of the fields
    # to change, like #update_newsletter_content takes; only those fields
    # change. Returns the parsed response, `{ "content" => {...} }`.
    def update_newsletter_language(newsletter_id, language, data)
      validate_whole_number!(newsletter_id, "newsletter_id")
      validate_language!(language)
      validate_hash!(data, "data")

      deliver(newsletters_path(newsletter_id, "language", escape(language)), data, :put)
    end

    # Deletes the translation of a newsletter in one language, such as "fr".
    # The default language can't be deleted, so language must not be empty.
    # Returns nil, because the API answers 204 No Content.
    def delete_newsletter_language(newsletter_id, language)
      validate_whole_number!(newsletter_id, "newsletter_id")
      validate_non_empty_string!(language, "language")

      deliver(newsletters_path(newsletter_id, "language", escape(language)), nil, :delete)
    end

    # Adds an A/B test group to a newsletter, a copy of its current content.
    # Sends no body. Returns the parsed response, `{ "newsletter" => {...} }`,
    # with the new group's variants in its content_ids.
    def create_newsletter_test_group(newsletter_id)
      validate_whole_number!(newsletter_id, "newsletter_id")

      deliver(newsletters_path(newsletter_id, "test_groups"), nil, :post)
    end

    # Adds a translation to one A/B test group of a newsletter. data is a
    # Hash with the :language of the new variant and its content, like
    # #create_newsletter_language takes. Returns the parsed response,
    # `{ "newsletter" => {...} }`.
    def create_newsletter_test_group_language(newsletter_id, test_group_id, data)
      validate_whole_number!(newsletter_id, "newsletter_id")
      validate_whole_number!(test_group_id, "test_group_id")
      validate_hash!(data, "data")

      deliver(newsletters_path(newsletter_id, "test_group", test_group_id, "language"), data)
    end

    # Updates the variant of a newsletter A/B test group in one language. An
    # empty string updates the group's default language. data is a Hash of
    # the fields to change, like #update_newsletter_content takes; only those
    # fields change. Returns the parsed response, `{ "content" => {...} }`.
    def update_newsletter_test_group_language(newsletter_id, test_group_id, language, data)
      validate_whole_number!(newsletter_id, "newsletter_id")
      validate_whole_number!(test_group_id, "test_group_id")
      validate_language!(language)
      validate_hash!(data, "data")

      path = newsletters_path(newsletter_id, "test_group", test_group_id, "language", escape(language))
      deliver(path, data, :put)
    end

    # Deletes the translation of a newsletter A/B test group in one language.
    # The default language can't be deleted, so language must not be empty.
    # Returns nil, because the API answers 204 No Content.
    def delete_newsletter_test_group_language(newsletter_id, test_group_id, language)
      validate_whole_number!(newsletter_id, "newsletter_id")
      validate_whole_number!(test_group_id, "test_group_id")
      validate_non_empty_string!(language, "language")

      path = newsletters_path(newsletter_id, "test_group", test_group_id, "language", escape(language))
      deliver(path, nil, :delete)
    end

    # Creates a one-time send (newsletter). data is a Hash of its settings and
    # content, sent as given, like
    # `{ name: "Weekly update", type: "email", recipients: { and: [...] },
    # subject: "...", body: "..." }`. :name is required, a non-empty String.
    # Set the audience with either :recipients (segment and attribute
    # conditions) or :recipient_file_url (a CSV of recipients), not both.
    # With neither :send_now nor :scheduled_at it's created as a draft; with
    # `send_now: true` it sends to real recipients right away, and with a
    # future :scheduled_at Unix timestamp it sends to them then.
    #
    # To create a repeatable send instead, set `trigger_mode: "api"` (the
    # default is "none", a one-time send). A repeatable send is not active
    # after you create it: activate it with #activate_newsletter, then send it
    # with #trigger_newsletter. The API answers 400 for any other
    # trigger_mode value.
    #
    # Returns the parsed response, `{ "newsletter" => {...} }`, with the new
    # newsletter's numeric `id`, its `trigger_mode` and its
    # `trigger_activated_at` (nil until it is activated).
    def create_newsletter(data)
      validate_hash!(data, "data")
      name = data.fetch(:name) { data["name"] }
      raise ArgumentError, "name must be a non-empty string" unless name.is_a?(String) && !name.empty?

      deliver(newsletters_path, data)
    end

    # Deletes a one-time send (newsletter) by its numeric id, with its content,
    # settings and metrics. Deleting an in-app newsletter also cancels its
    # undelivered messages. Returns nil, because the API answers 204 No Content.
    def delete_newsletter(newsletter_id)
      validate_whole_number!(newsletter_id, "newsletter_id")

      deliver(newsletters_path(newsletter_id), nil, :delete)
    end

    # Sends a draft one-time send (newsletter) right away, to real recipients:
    # the audience set when it was created. data is an optional Hash of send
    # settings, sent as given, like
    # `{ rate_limit_email_rate: 1000, rate_limit_time_period: 3600 }` or
    # `{ expires_after: 21600 }`; with none, the body is `{}`. The API answers
    # 400 when the newsletter was already sent. Returns the parsed response,
    # `{ "newsletter" => {...} }`.
    def send_newsletter(newsletter_id, data = {})
      validate_whole_number!(newsletter_id, "newsletter_id")
      validate_hash!(data, "data")

      deliver(newsletters_path(newsletter_id, "send"), data)
    end

    # Schedules a draft one-time send (newsletter) to send to real recipients
    # later, or moves its scheduled time. data is a Hash sent as given, like
    # `{ scheduled_at: 1719849600, timezone: "America/New_York" }`.
    # :scheduled_at is required, an Integer Unix timestamp in the future, and
    # so is :timezone, an IANA timezone name. `scheduled_at: 0` deschedules
    # the newsletter and needs no :timezone. Optional keys include
    # :tz_match_enabled, :expires_after and the rate limit settings
    # #send_newsletter takes. Returns the parsed response,
    # `{ "newsletter" => {...} }`.
    def schedule_newsletter(newsletter_id, data)
      validate_whole_number!(newsletter_id, "newsletter_id")
      validate_hash!(data, "data")
      scheduled_at = data.fetch(:scheduled_at) { data["scheduled_at"] }
      raise ArgumentError, "scheduled_at must be an integer" unless scheduled_at.is_a?(Integer)

      deliver(newsletters_path(newsletter_id, "schedule"), data)
    end

    # Activates a repeatable send (a "newsletter" in the API) by its numeric
    # id, so that #trigger_newsletter can send it. Create it with
    # #create_newsletter and `trigger_mode: "api"` first. The request has no
    # body. The repeatable send needs a valid
    # channel, at least one template and a sender. The API answers 400 when
    # it is already active, canceled, not created with `trigger_mode: "api"`
    # or uses a setting repeatable sends do not support, 402 when the
    # workspace's Flex wallet cannot pay for it, and 404 when it does not
    # exist. Returns the parsed response, `{ "newsletter" => {...} }`, with
    # `trigger_activated_at` set to the activation time, a Unix timestamp in
    # seconds.
    def activate_newsletter(newsletter_id)
      validate_whole_number!(newsletter_id, "newsletter_id")

      deliver(newsletters_path(newsletter_id, "activate"), nil, :post)
    end

    # Triggers a repeatable send (a "newsletter" in the API), with a
    # TriggerNewsletterRequest: its numeric newsletter_id, at most one audience
    # field and optional data for liquid. It sends to real people, now or at
    # :scheduled_at. The API answers 400 when the repeatable send is not
    # active or is paused, 404 when it does not exist, 422 for a validation
    # error or a repeatable send on the Daily ramp rate limit, and 429 when
    # the workspace sent a trigger request in the last 10 seconds (shared with
    # broadcast triggers) or the repeatable send has 5 unfinished triggers.
    # Returns the parsed response, `{ "id" => ... }`, the trigger id that
    # #cancel_newsletter_trigger takes.
    def trigger_newsletter(req)
      validate_request!(req, TriggerNewsletterRequest)

      deliver(newsletters_path(req.newsletter_id, "triggers"), req.message)
    end

    # Cancels a trigger of a repeatable send (a "newsletter" in the API), by
    # the repeatable send's numeric id and the trigger id #trigger_newsletter
    # returned. A trigger that has not started never sends; one that is
    # sending with a rate limit stops at its next batch. Canceling a trigger
    # that is already canceled succeeds and returns the time of the first
    # cancel. The API answers 404 when the trigger does not exist for this
    # repeatable send, and 409 when it already ended or expired, or is sending
    # without a rate limit. Returns the parsed response,
    # `{ "id" => ..., "cancelled_at" => ... }`, cancelled_at a Unix timestamp
    # in seconds.
    def cancel_newsletter_trigger(newsletter_id, trigger_id)
      validate_whole_number!(newsletter_id, "newsletter_id")
      validate_whole_number!(trigger_id, "trigger_id")

      deliver(newsletters_path(newsletter_id, "triggers", trigger_id, "cancel"), nil, :post)
    end

    # Lists the collections in the workspace: tables of data, like a product
    # catalog, that messages can use. Each collection has its numeric `id`,
    # `name`, `schema`, `rows` and `bytes`; its rows are read with
    # #get_collection_content. Returns the parsed response,
    # `{ "collections" => [...] }`, where `collections` is nil when there are
    # none.
    def list_collections
      deliver(collections_path, nil, :get)
    end

    # Gets a collection by its numeric id: its `name`, `schema`, row count
    # and size, without its rows. Returns the parsed response,
    # `{ "collection" => {...} }`.
    def get_collection(collection_id)
      validate_whole_number!(collection_id, "collection_id")

      deliver(collections_path(collection_id), nil, :get)
    end

    # Gets a collection's rows.
    #
    # Without options it reads the whole collection, which the API answers as
    # JSON Lines, one row per line. This returns those rows as an Array of
    # Hashes, `[]` for a collection with no rows. The API answers 400 when
    # the collection is too large to return whole; page through it instead.
    #
    # options reads some of the rows; each key is optional:
    #   :keys   - an Array of the keys of the rows to read, as Strings; the
    #             collection needs a key field. Rows come back in the order of
    #             :keys, and keys that match no row are left out. Each key is
    #             sent as its own `keys` parameter, so a key may hold a comma
    #             when you pass more than one. With :keys the API ignores
    #             :cursor and :limit.
    #   :cursor - the `next_cursor` from the previous page; leave it out to
    #             read the first page
    #   :limit  - the most rows in a page, 1 to 1000 (the default); a page
    #             holds up to 4 MB of rows, so it can hold fewer
    #
    # With any of them it returns the parsed response,
    # `{ "rows" => [...], "next_cursor" => "..." }`, where `next_cursor` is
    # absent on the last page and on reads by key. The API answers 409 when
    # the collection's rows were replaced since the cursor was read (start
    # again without one), and 422 for :keys when the collection has no key
    # field. Other keys are not sent, nor are nil values.
    def get_collection_content(collection_id, options = {})
      validate_whole_number!(collection_id, "collection_id")
      validate_hash!(options, "options")
      keys = options[:keys]
      unless keys.nil? || (keys.is_a?(Array) && !keys.empty? && keys.all? { |key| key.is_a?(String) && !key.empty? })
        raise ArgumentError, "keys must be a non-empty array of non-empty strings"
      end

      allowed = %i[keys cursor limit]
      path = with_query(collections_path(collection_id, "content"), options, allowed)
      deliver(path, nil, :get, json_lines: options.slice(*allowed).compact.empty?)
    end

    # Gets the result of a write to a collection: its `state` and, when it
    # failed, why. write_id is the write's `id`, a String, as returned when
    # the write was submitted. Each result is kept for 24 hours; the API
    # answers 404 after that, or for an id it doesn't know. Returns the
    # parsed response, `{ "write" => {...} }`.
    def get_collection_write(collection_id, write_id)
      validate_whole_number!(collection_id, "collection_id")
      validate_non_empty_string!(write_id, "write_id")

      deliver(collections_path(collection_id, "writes", escape(write_id)), nil, :get)
    end

    # Gets a collection's sync: the collection source and folder it loads
    # files from, its schedule, its `state`, the last file it loaded and the
    # last error. The API answers 404 when the collection has no sync.
    # Returns the parsed response, `{ "sync" => {...} }`.
    def get_collection_sync(collection_id)
      validate_whole_number!(collection_id, "collection_id")

      deliver(collections_path(collection_id, "sync"), nil, :get)
    end

    # Lists the rows of a collection's synced files that couldn't be loaded,
    # sorted by file and then by row. Rejected rows are kept for 90 days. The
    # API answers 404 when the collection has no sync.
    #
    # options pages the list; each key is optional:
    #   :cursor - the `next_cursor` from the previous page; leave it out to
    #             read the first page
    #   :limit  - the most rows in a page, 1 to 1000 (default 100)
    #
    # Other keys are not sent, nor are nil values. Returns the parsed
    # response, `{ "rejects" => [...], "next_cursor" => "..." }`, where
    # `next_cursor` is absent on the last page.
    def get_collection_sync_rejects(collection_id, options = {})
      validate_whole_number!(collection_id, "collection_id")

      deliver(with_query(collections_path(collection_id, "sync", "rejects"), options, %i[cursor limit]), nil, :get)
    end

    # Lists the collection sources in the workspace: buckets in Amazon S3,
    # Google Cloud Storage or Azure Blob Storage connected to load collection
    # rows from. A source's credentials are never returned. Returns the
    # parsed response, `{ "sources" => [...] }`.
    def list_collection_sources
      deliver(collections_path("sources"), nil, :get)
    end

    # Gets a collection source by its `id`, a String, without its
    # credentials. The API answers 404 when the workspace has no source with
    # that id. Returns the parsed response, `{ "source" => {...} }`.
    def get_collection_source(source_id)
      validate_non_empty_string!(source_id, "source_id")

      deliver(collections_path("sources", escape(source_id)), nil, :get)
    end

    # Creates a collection. collection is a Hash, sent as given, like
    # `{ name: "products", data: [{ sku: "A-100", price: 19 }], key_field: "sku" }`:
    #   :name         - the collection's name, which messages use to reference
    #                   it; a non-empty String, required
    #   :data         - an Array of row Hashes
    #   :url          - the URL of a CSV or JSON file of rows, instead of :data
    #   :key_field    - the field that holds each row's unique key, like "sku";
    #                   needed to write, delete or read rows by key
    #   :delete_field - a field that marks a row for deletion, like "deleted";
    #                   it can't be the same as :key_field
    #
    # Send :data or :url, not both. A collection sent in a request can be up
    # to 10 MB. Returns the parsed response, `{ "collection" => {...} }`,
    # with the new collection's numeric `id`.
    def create_collection(collection)
      validate_hash!(collection, "collection")
      validate_non_empty_string!(collection.fetch(:name) { collection["name"] }, "name")

      deliver(collections_path, collection)
    end

    # Updates a collection, by its numeric id. updates is a Hash of the fields
    # to change, sent as given; it takes the fields #create_collection takes.
    # :name renames the collection, and :data or :url replaces all of its
    # rows. :key_field or :delete_field sent without :data or :url changes
    # only that field, and an empty String removes it. Returns the parsed
    # response, `{ "collection" => {...} }`. When :key_field or :delete_field
    # changes, the API queues the change and answers 202 with
    # `{ "collection" => {...}, "write" => { "id" => ..., "state" => ... } }`;
    # read its result with #get_collection_write. Renaming a collection that
    # messages reference by name makes those references come back empty.
    def update_collection(collection_id, updates)
      validate_whole_number!(collection_id, "collection_id")
      validate_hash!(updates, "updates")

      deliver(collections_path(collection_id), updates, :put)
    end

    # Deletes a collection and its rows, by its numeric id. The API answers
    # 422 while an automation or broadcast, even an archived one, queries the
    # collection. Returns nil, because the API answers 204 No Content.
    def delete_collection(collection_id)
      validate_whole_number!(collection_id, "collection_id")

      deliver(collections_path(collection_id), nil, :delete)
    end

    # Replaces all of a collection's rows, by its numeric id. content is an
    # Array of row Hashes, sent as a JSON array; include every row to keep.
    # Returns the parsed response, `{ "collection" => {...} }`, with the
    # updated `schema`. When the replace doesn't finish in time, the API
    # queues it and answers 202 with
    # `{ "collection" => {...}, "write" => { "id" => ..., "state" => ... } }`;
    # read its result with #get_collection_write.
    def update_collection_content(collection_id, content)
      validate_whole_number!(collection_id, "collection_id")
      raise ArgumentError, "content must be an array" unless content.is_a?(Array)

      deliver(collections_path(collection_id, "content"), content, :put)
    end

    # Adds, updates or deletes rows by key, without replacing the whole
    # collection; the collection needs a key field. write is a Hash, sent as
    # given, with the rows one of three ways:
    #   :data                - an Array of row Hashes, each holding the key field
    #   :url                 - the http or https URL of a CSV or JSON file of rows
    #   :source_id and :path - a file in a collection source, its path relative
    #                          to the source's prefix
    #
    # A row whose key exists replaces it, and a new key adds a row. A row that
    # sets the collection's delete field to true deletes the row with its key.
    # The API queues the write and answers 202 with the parsed response,
    # `{ "write" => { "id" => ..., "state" => "queued" } }`; read the result
    # with #get_collection_write. It answers 422 when it can't queue the write.
    def submit_collection_write(collection_id, write)
      validate_whole_number!(collection_id, "collection_id")
      validate_hash!(write, "write")

      deliver(collections_path(collection_id, "writes"), write)
    end

    # Makes a collection load each new or changed file in a folder of a
    # collection source, saving and deleting rows by key like
    # #submit_collection_write, so the collection needs a key field. sync is a
    # Hash, sent as given, like `{ source_id: "...", prefix: "daily/", poll_hours: 1 }`:
    #   :source_id  - the `id` of the source to read files from; a non-empty
    #                 String, required
    #   :prefix     - the folder to watch, relative to the source's prefix;
    #                 leave it out to watch every file the source can read
    #   :poll_hours - how often the folder is checked, in hours, 1 to 24
    #                 (default 1)
    #
    # A collection has one sync, and sending it again replaces it: changing
    # only :poll_hours keeps its place, and a different source or :prefix
    # starts over from the first file. Returns the parsed response,
    # `{ "sync" => {...} }`.
    def set_collection_sync(collection_id, sync)
      validate_whole_number!(collection_id, "collection_id")
      validate_hash!(sync, "sync")
      validate_non_empty_string!(sync.fetch(:source_id) { sync["source_id"] }, "source_id")

      deliver(collections_path(collection_id, "sync"), sync, :put)
    end

    # Checks a collection's sync folder for new or changed files now, instead
    # of at the next scheduled check; none starts while one is running. The
    # API answers 202 without waiting for the check, and 404 when the
    # collection has no sync; read the result with #get_collection_sync.
    # Returns the parsed response.
    def poll_collection_sync(collection_id)
      validate_whole_number!(collection_id, "collection_id")

      deliver(collections_path(collection_id, "sync", "poll"), nil)
    end

    # Stops a collection's sync and deletes its rejected rows; the rows it
    # already loaded stay in the collection. The API answers 404 when the
    # collection has no sync. Returns nil, because the API answers 204 No
    # Content.
    def delete_collection_sync(collection_id)
      validate_whole_number!(collection_id, "collection_id")

      deliver(collections_path(collection_id, "sync"), nil, :delete)
    end

    # Connects a bucket in Amazon S3, Google Cloud Storage or Azure Blob
    # Storage as a collection source, to load files from. source is a Hash,
    # sent as given:
    #   :name        - a name for the source; a non-empty String, required
    #   :provider    - "s3", "gcs" or "azure"; required
    #   :bucket      - the S3 or Cloud Storage bucket (not for "azure")
    #   :prefix      - a folder in the bucket; only files under it are read
    #   :region      - the bucket's AWS region, like "us-east-1" ("s3" only)
    #   :credentials - a Hash: :access_key_id and :secret_access_key for
    #                  "s3", :service_account_key (the JSON key file, as a
    #                  String) for "gcs", :sas_url (a container SAS URL that
    #                  grants read and list) for "azure"; required
    #
    # Before saving the source, the API lists the bucket and reads the first
    # file under :prefix, and answers 422 when it can't. Returns the parsed
    # response, `{ "source" => {...} }`, without the credentials. A missing
    # name or provider, or missing or empty credentials, raise ArgumentError
    # with the API's own message before anything is sent.
    def create_collection_source(source)
      validate_hash!(source, "source")
      validate_non_empty_string!(source.fetch(:name) { source["name"] }, "name")
      validate_collection_source_credentials!(source)

      deliver(collections_path("sources"), source)
    end

    # Checks that a collection source's credentials can still read its bucket,
    # by its `id`, a String, with the same check as when it was connected. The
    # API answers 422 when they can't. Returns the parsed response,
    # `{ "readable" => true }`.
    def check_collection_source(source_id)
      validate_non_empty_string!(source_id, "source_id")

      deliver(collections_path("sources", escape(source_id), "check"), nil)
    end

    # Deletes a collection source by its `id`, a String. Collections written
    # from it keep their rows; a write queued before the delete fails, and a
    # sync that reads from it stops with the `state` "failed". Returns nil,
    # because the API answers 204 No Content.
    def delete_collection_source(source_id)
      validate_non_empty_string!(source_id, "source_id")

      deliver(collections_path("sources", escape(source_id)), nil, :delete)
    end

    # Lists the file assets in the workspace: the images and PDFs in its
    # asset library. options takes:
    #   :parent_folder_id        - only files in this folder, by its numeric
    #                              id; 0 or left out is the root
    #   :direct_descendants_only - true for only the files directly in that
    #                              folder, false (the default) for its whole
    #                              subtree. Left out with no folder, every
    #                              file in the workspace is listed.
    #   :page                    - the page, from 1 (the default)
    #   :limit                   - files per page, 1 to 10000 (default 1000)
    #
    # Other keys are not sent, nor are nil values. Returns the parsed
    # response, `{ "assets" => [...], "meta" => { "pagination" => {...}, "filters" => {...} } }`,
    # where the pagination has the `page`, `limit` and `total`.
    def list_assets(options = {})
      deliver(with_query(assets_path, options, ASSET_LIST_OPTIONS), nil, :get)
    end

    # Gets a file asset by its numeric id. Returns the parsed response,
    # `{ "asset" => {...} }`, with its `name`, `parent_folder_id`, `path`
    # (the URL the file is served from) and `size` in bytes. The API answers
    # 404 for a folder's id.
    def get_asset(asset_id)
      validate_whole_number!(asset_id, "asset_id")

      deliver(assets_path("files", asset_id), nil, :get)
    end

    # Uploads a file to the asset library, as multipart/form-data. file is a
    # Hash:
    #   :data             - the file's bytes, a String (read it with
    #                       File.binread) or an IO to read them from; required.
    #                       An IO's raw bytes are read from its current
    #                       position; it is not rewound, closed or switched
    #                       to binary mode.
    #   :filename         - the file's name, like "logo.png"; a non-empty
    #                       String, required. It is the asset's name unless
    #                       you send :name.
    #   :content_type     - the file's MIME type. Left out, it comes from the
    #                       :filename extension (.bmp, .gif, .jpg, .jpeg, .png
    #                       or .pdf).
    #   :name             - the asset's name
    #   :parent_folder_id - the numeric id of the folder to put it in; 0 or
    #                       left out is the root
    #
    # The API takes BMP, JPEG, PNG and GIF images and PDFs, up to 2 MB, with
    # images up to 4096px on each side. Returns the parsed response,
    # `{ "asset" => {...} }`, with the new asset's numeric `id`.
    def create_asset(file)
      validate_hash!(file, "file")

      parts = [asset_file_part(file)]
      name = hash_value(file, :name)
      parts << ["name", name] unless name.nil?
      parent_folder_id = hash_value(file, :parent_folder_id)
      unless parent_folder_id.nil?
        validate_whole_number!(parent_folder_id, "parent_folder_id")
        parts << ["parent_folder_id", parent_folder_id]
      end

      handle_response(@client.request_multipart(:post, assets_path("files"), parts))
    end

    # Renames a file asset or moves it to another folder, by its numeric id.
    # updates is a Hash, sent as given, with one or both of :name and
    # :parent_folder_id (a folder's numeric id, or nil to move it to the
    # root); the file itself can't be changed. Returns nil, because the API
    # answers 204 No Content.
    def update_asset(asset_id, updates)
      validate_whole_number!(asset_id, "asset_id")
      validate_hash!(updates, "updates")

      deliver(assets_path("files", asset_id), updates, :put)
    end

    # Deletes a file asset by its numeric id. The API answers 400 for an
    # asset in use. Returns nil, because the API answers 204 No Content.
    def delete_asset(asset_id)
      validate_whole_number!(asset_id, "asset_id")

      deliver(assets_path("files", asset_id), nil, :delete)
    end

    # Lists the folders of the asset library. options takes the keys
    # #list_assets takes, for folders: :parent_folder_id,
    # :direct_descendants_only, :page and :limit. Other keys are not sent,
    # nor are nil values. Returns the parsed response,
    # `{ "folders" => [...], "meta" => { "pagination" => {...}, "filters" => {...} } }`.
    def list_asset_folders(options = {})
      deliver(with_query(assets_path("folders"), options, ASSET_LIST_OPTIONS), nil, :get)
    end

    # Gets an asset folder by its numeric id. Returns the parsed response,
    # `{ "folder" => {...} }`, with its `name` and `parent_folder_id`.
    def get_asset_folder(folder_id)
      validate_whole_number!(folder_id, "folder_id")

      deliver(assets_path("folders", folder_id), nil, :get)
    end

    # Creates an asset folder. folder is a Hash, sent as given, like
    # `{ name: "Banners", parent_folder_id: 12 }`: :name is a non-empty
    # String, unique among the folders in the same parent, and
    # :parent_folder_id is the numeric id of the folder to create it in (0
    # or left out is the root). The API answers 409 when the name is taken.
    # Returns the parsed response, `{ "folder" => {...} }`, with the new
    # folder's numeric `id`.
    def create_asset_folder(folder)
      validate_hash!(folder, "folder")
      validate_non_empty_string!(hash_value(folder, :name), "name")

      deliver(assets_path("folders"), folder)
    end

    # Renames an asset folder or moves it, by its numeric id. updates is a
    # Hash, sent as given, with one or both of :name and :parent_folder_id (a
    # folder's numeric id, or nil to move it to the root). A folder can't
    # move into itself or one of its subfolders. Returns nil, because the API
    # answers 204 No Content.
    def update_asset_folder(folder_id, updates)
      validate_whole_number!(folder_id, "folder_id")
      validate_hash!(updates, "updates")

      deliver(assets_path("folders", folder_id), updates, :put)
    end

    # Deletes an empty asset folder by its numeric id. The API answers 400
    # while the folder still holds files or folders. Returns nil.
    def delete_asset_folder(folder_id)
      validate_whole_number!(folder_id, "folder_id")

      deliver(assets_path("folders", folder_id), nil, :delete)
    end

    # Lists the sender identities in the workspace: who your messages are
    # "from". Each sender has its numeric `id`, `name`, `email`, `phone`,
    # `address`, `template_type` ("email" or "phone"), `auto_generated` and
    # `hidden`.
    #
    # options pages, sorts and filters the list; each key is optional:
    #   :start  - the `next` cursor from the previous page
    #   :limit  - the most senders to return, up to 100
    #   :sort   - "asc" for chronological order, "desc" for the newest first
    #   :hidden - true lists only hidden senders, false only visible ones;
    #             left out, hidden and visible senders are both listed
    #
    # Other keys are not sent, nor are nil values. Returns the parsed
    # response, `{ "sender_identities" => [...], "next" => "..." }`. Stop
    # when `next` is empty or `sender_identities` is empty: a `:start` of ""
    # returns the first page again, so following `next` loops forever.
    def list_sender_identities(options = {})
      deliver(with_query(sender_identities_path, options, %i[start limit sort hidden]), nil, :get)
    end

    # Gets a sender identity by its numeric id. Returns the parsed response,
    # `{ "sender_identity" => {...} }`. The API answers 404 for a sender that
    # doesn't exist.
    def get_sender_identity(sender_id)
      validate_whole_number!(sender_id, "sender_id")

      deliver(sender_identities_path(sender_id), nil, :get)
    end

    # Lists the messages that use a sender identity, by its numeric id: a
    # message uses a sender when the sender is its from or reply-to address.
    # Returns the parsed response,
    # `{ "campaigns" => [...], "sent_newsletters" => [...], "draft_newsletters" => [...] }`,
    # each an Array of numeric message ids:
    #   campaigns         - one id per campaign (automation) message that uses
    #                       the sender; these identify messages, they are not
    #                       campaign ids
    #   sent_newsletters  - the content ids (a newsletter's `content_ids`, as
    #                       #get_newsletter_contents lists them) of the variants
    #                       of sent one-time sends that used the sender
    #   draft_newsletters - the content ids of the variants of one-time send
    #                       drafts that use it
    #
    # A list is nil when nothing of that kind uses the sender. The API
    # answers 404, raised as InvalidResponse, both for a sender that doesn't
    # exist and for one that no campaign or one-time send message uses.
    def get_sender_identity_used_by(sender_id)
      validate_whole_number!(sender_id, "sender_id")

      deliver(sender_identities_path(sender_id, "used_by"), nil, :get)
    end

    # Lists the workspace's subscription topics: the kinds of message people
    # can opt in to or out of on their subscription center. Returns the parsed
    # response, `{ "topics" => [...] }`. Each topic has its numeric `id` (ids
    # count up from 1), `identifier` (the topic's key, "topic_<id>"), `name`,
    # `description` and `subscribed_by_default` (true when people are opted in
    # by default, false when they are opted out until they opt in).
    #
    # The list is empty when the workspace has no topics.
    def list_subscription_topics
      deliver(subscription_topics_path, nil, :get)
    end

    # Lists the channels on the workspace's subscription center: the delivery
    # methods (email, SMS, push and so on) people can subscribe to or
    # unsubscribe from. Returns the parsed response, `{ "channels" => [...] }`.
    # Each channel has its numeric `id`, `type` (such as "email", "twilio" for
    # SMS, "push", "web_push" for web browsers, "in_app", "inbox" or
    # "whatsapp"), `name`, `description` and `subscribed_by_default` (true when
    # people are subscribed by default, false when they are unsubscribed until
    # they opt in).
    #
    # The list is empty when the subscription center has no channel options
    # set up.
    def list_subscription_channels
      deliver(subscription_channels_path, nil, :get)
    end

    # Gets a signed link to a person's standalone subscription center page.
    # Returns the parsed response, `{ "token" => "...", "url" => "..." }`:
    # `url` is the full link to the page where the person manages their
    # subscription preferences, ready to use, and `token` is the signed token
    # in it. Both are valid for 24 hours. To use a custom link tracking domain,
    # link to `https://<your-tracking-domain>/u/i/<token>`, optionally followed
    # by `/<language-code>`.
    #
    # customer_id is the person's id (their `id` attribute) or their `cio_id`
    # without a `cio_` prefix. The API answers 400, raised as InvalidResponse,
    # when it matches nobody in the workspace. The API doesn't look people up
    # by email address or by a `cio_`-prefixed `cio_id`: those get the same
    # 400.
    def get_subscription_center_token(customer_id)
      validate_customer_id!(customer_id)

      deliver(subscription_center_path(escape(customer_id), "token"), nil, :get)
    end

    # Lists the IP addresses Customer.io sends from, for allowlisting.
    # Returns the parsed response, `{ "ip_addresses" => [...] }`, each item an
    # IP address as a plain String, such as "35.188.196.183". Takes no
    # parameters.
    def list_ip_addresses
      deliver(ip_addresses_path, nil, :get)
    end

    # Looks up whether, and why, the email service provider (ESP) suppressed
    # an address, checking the bounces and spam reports on all of the
    # workspace's sending domains. Returns the parsed response,
    # `{ "category" => "bounces", "suppressions" => [...] }`: `category` is
    # the list the address is on, "bounces" or "spam_reports", and each
    # suppression has `created` (when the ESP suppressed the address, in Unix
    # seconds), `email`, `reason` and `status` (normally "550"); `reason` and
    # `status` are empty for a spam report. When the address isn't
    # suppressed, `suppressions` is nil and there is no `category`.
    def search_suppression(email)
      validate_non_empty_string!(email, "email")

      deliver(esp_path("search_suppression", escape(email)), nil, :get)
    end

    # Lists the addresses the ESP suppressed for one reason. suppression_type
    # is "bounces", "spam_reports", "blocks" or "invalid_emails"; only
    # bounces and spam reports return addresses.
    #
    # options pages and filters the list; each key is optional:
    #   :limit  - the most addresses to return, up to 1000 (100 by default)
    #   :offset - the number of addresses to skip
    #   :domain - only addresses suppressed on this sending domain, like
    #             "mail.example.com"
    #
    # Other keys are not sent, nor are nil values. Returns the parsed
    # response, `{ "category" => "bounces", "suppressions" => [...] }`, each
    # suppression as #search_suppression describes; `suppressions` is nil,
    # with no `category`, when no addresses match. An address can be
    # suppressed on more than one sending domain, so with several domains,
    # read one at a time with :domain. For a large list,
    # #list_domain_suppressions is faster.
    def list_suppressions(suppression_type, options = {})
      validate_non_empty_string!(suppression_type, "suppression_type")

      path = esp_path("suppression", escape(suppression_type))
      deliver(with_query(path, options, %i[limit offset domain]), nil, :get)
    end

    # Lists the addresses the ESP suppressed for one reason on one sending
    # domain, one page at a time. suppression_type is "bounces" or
    # "spam_reports"; the API answers 400, raised as InvalidResponse, for
    # another type, and 404 for a domain that isn't one of the workspace's
    # sending domains.
    #
    # options pages and filters the list; each key is optional:
    #   :limit - the most addresses to return on a page, up to 1000 (100 by
    #            default)
    #   :email - only this address: the page holds at most one suppression
    #            and :start does not apply
    #   :start - the `next` value of the previous page
    #
    # Other keys are not sent, nor are nil values. Returns the parsed
    # response, `{ "category" => "bounces", "suppressions" => [...], "next" => "..." }`,
    # each suppression as #search_suppression describes. Pass `next` as
    # :start to read the next page. The list ends with a page that has no
    # suppressions, and no `category` or `next`.
    def list_domain_suppressions(domain_name, suppression_type, options = {})
      validate_non_empty_string!(domain_name, "domain_name")
      validate_non_empty_string!(suppression_type, "suppression_type")

      path = esp_path("domains", escape(domain_name), "suppression", escape(suppression_type))
      deliver(with_query(path, options, %i[limit email start]), nil, :get)
    end

    # Suppresses an address at the ESP, on every sending domain.
    # suppression_type is "bounces" or "spam_reports"; the API answers 400,
    # raised as InvalidResponse, for another type. The address is suppressed
    # only at the ESP, not in Customer.io: the person stays in the workspace,
    # but the ESP blocks email to the address. Returns the parsed response,
    # an empty Hash.
    def create_suppression(suppression_type, email)
      validate_non_empty_string!(suppression_type, "suppression_type")
      validate_non_empty_string!(email, "email")

      deliver(esp_path("suppression", escape(suppression_type), escape(email)), nil, :post)
    end

    # Removes an address from one of the ESP's suppression lists.
    # suppression_type is "bounces" or "spam_reports"; the API answers 400,
    # raised as InvalidResponse, for another type. Removing an address that
    # isn't on the list succeeds. Returns nil, because the API answers 204 No
    # Content.
    def delete_suppression(suppression_type, email)
      validate_non_empty_string!(suppression_type, "suppression_type")
      validate_non_empty_string!(email, "email")

      deliver(esp_path("suppression", escape(suppression_type), escape(email)), nil, :delete)
    end

    # Adds attributes to the workspace's data index, or updates the ones it
    # has, with a description of what each means; descriptions help
    # Customer.io's AI tools understand your data. This describes attributes
    # and doesn't set them on people: use the Track or Pipelines API for that.
    #
    # attributes is a non-empty Array of up to 100 Hashes, sent as given, like
    # `[{ name: "plan", description: "The person's plan." }]`:
    #   :name          - the attribute's name; required
    #   :description   - what the attribute means, up to 255 characters
    #   :privacy_level - 0 if the attribute is not sensitive, 1 if it is. Only
    #                    accounts with sensitive attributes, a Premium plan
    #                    feature, can set it; for other accounts the API
    #                    refuses it
    #
    # A name the data index doesn't have yet is added, and shows in the Data
    # Index once a person has the attribute. The API answers 422, raised as
    # InvalidResponse, for more than 100 attributes, an attribute without a
    # name, a description over 255 characters or a refused privacy_level.
    # Returns nil, because the API answers 204 No Content.
    def batch_update_attributes(attributes)
      validate_hash_array!(attributes, "attributes")

      deliver(data_index_path("attributes"), { attributes: attributes })
    end

    # Adds events to the workspace's data index, or updates the ones it has,
    # with a description of what each means, like #batch_update_attributes.
    # This describes events and doesn't send them: use the Track or Pipelines
    # API for that.
    #
    # events is a non-empty Array of up to 100 Hashes, sent as given, like
    # `[{ name: "purchase_completed", description: "A paid order." }]`:
    #   :name        - the event's name; required
    #   :description - what the event means, up to 255 characters
    #
    # A name the data index doesn't have yet is added, and shows in the Data
    # Index once a person performs the event. The API answers 422, raised as
    # InvalidResponse, for more than 100 events, an event without a name or a
    # description over 255 characters. Returns nil, because the API answers
    # 204 No Content.
    def batch_update_events(events)
      validate_hash_array!(events, "events")

      deliver(data_index_path("events"), { events: events })
    end

    # Lists the workspaces in your account: every workspace in the account,
    # not only the one the API key belongs to. Returns the parsed response,
    # `{ "workspaces" => [...] }`. Each workspace has its `id` and `name`,
    # and its counts:
    #   messages_sent          - messages sent via any channel in the current
    #                            billing period
    #   billable_messages_sent - emails sent that count toward billing in the
    #                            current billing period
    #   people                 - the current count of people profiles in the
    #                            workspace
    #   object_types           - the current count of object types in the
    #                            workspace
    #   objects                - the current count of object profiles in the
    #                            workspace
    #
    # Customer.io caches these counts, so they can be up to two hours old.
    # Takes no parameters.
    def list_workspaces
      deliver(workspaces_path, nil, :get)
    end

    # Lists the audit log of the workspace the API key belongs to, newest
    # first: changes to automations, segments, imports and the like. To
    # collect logs from several workspaces, use a key from each one. Entries
    # include the IP address of each change and the email address of each
    # team member named. Results cover the audit log history your plan
    # includes.
    #
    # options filters and pages the list; each key is optional:
    #   :limit              - the number of entries to return, up to 100
    #                         (default 20); ask for more and you get 100
    #   :sort_order         - "desc" (the default) for the newest first, or
    #                         "asc"; to poll for new entries, use "asc" and
    #                         pass the `id` of the last entry you received as
    #                         :cursor
    #   :cursor             - an entry `id`: the entries after it with "asc",
    #                         before it with "desc". Pass the `next_cursor`
    #                         of the previous page to get the next one
    #   :user_id            - only changes by this team member
    #   :service_account_id - only changes by this service account
    #   :ip_addr            - only changes from IP addresses that start with
    #                         this value
    #   :start_time         - only entries at or after this time, a String in
    #                         RFC 3339 format like "2026-11-01T00:00:00Z"
    #                         (Time#iso8601 gives one)
    #   :end_time           - only entries at or before this time, in RFC 3339
    #                         format
    #   :object_type        - only one kind of object, by the name in each
    #                         entry's `object_type`, like "Segment"
    #   :object_id          - only one object; needs :object_type
    #   :action             - only one kind of change: "created", "updated"
    #                         or "deleted"; needs :object_type or :object_id
    #   :attribute_name     - only entries where this field changed; needs
    #                         :object_type or :object_id
    #   :campaign_id        - only the actions in one automation; needs
    #                         :object_type "CampaignAction"
    #   :campaign_type      - "triggered_broadcast" for only API-triggered
    #                         broadcasts, "exclude_triggered_broadcast" to
    #                         leave them out; needs :object_type "Campaign"
    #
    # Other keys are not sent, nor are nil values. Returns the parsed
    # response, `{ "data" => [...], "users" => [...], "pagination" => {...} }`,
    # with `service_accounts` too when a service account is named. The
    # pagination has `limit`, `sort_order` and `next_cursor`: pass
    # `next_cursor` as :cursor to get the next page; it is 0 on the last page,
    # which can still hold entries. On large workspaces, filter by
    # :object_type and page with :cursor rather than raising :limit. The API
    # answers 400, raised as InvalidResponse, for an invalid parameter, like
    # a :start_time that isn't in RFC 3339 format.
    def list_audit_logs(options = {})
      deliver(with_query(audit_logs_path, options, AUDIT_LOG_OPTIONS), nil, :get)
    end

    # Gets one entry of the workspace's audit log by its numeric `id`.
    # Returns the parsed response, `{ "data" => {...} }`, with `user` or
    # `service_account` too when a team member or service account made the
    # change. For an update, the entry includes the fields that changed, in
    # `changed_from` and `changed_to`. The API answers 404, raised as
    # InvalidResponse, for an id that isn't in the key's workspace.
    def get_audit_log(audit_log_id)
      validate_whole_number!(audit_log_id, "audit_log_id")

      deliver(audit_logs_path(audit_log_id), nil, :get)
    end

    # Lists the account-wide audit log, newest first: sign-ins and failed
    # sign-ins, team members, roles, API keys, and single sign-on (SSO)
    # settings. Entries include the IP address of each change and the email
    # address of each team member named. Results cover the audit log history
    # your plan includes.
    #
    # This call needs an audit log key, which an account admin creates in the
    # UI, and works only while the team member who created the key is an
    # account admin. Other App API keys get a 403, raised as InvalidResponse.
    #
    # options takes the keys #list_audit_logs describes, without
    # :campaign_id and :campaign_type; other keys are not sent, nor are nil
    # values. Returns the parsed response in the shape #list_audit_logs
    # returns, paged the same way.
    def list_account_audit_logs(options = {})
      deliver(with_query(account_audit_logs_path, options, ACCOUNT_AUDIT_LOG_OPTIONS), nil, :get)
    end

    # Gets one entry of the account-wide audit log by its numeric `id`, in
    # the shape #get_audit_log returns. Like #list_account_audit_logs, it
    # needs an audit log key; other App API keys get a 403, raised as
    # InvalidResponse. The API answers 404 for an id with no account audit
    # log entry.
    def get_account_audit_log(audit_log_id)
      validate_whole_number!(audit_log_id, "audit_log_id")

      deliver(account_audit_logs_path(audit_log_id), nil, :get)
    end

    # Starts a live notification, an iOS Live Activity or an Android live
    # notification, for a person, and returns the activity's `instance_id`,
    # `{ "instance_id" => "..." }`: the one you sent, or one Customer.io
    # generates when you leave it out. Pass it to #update_live_notification,
    # #end_live_notification and #get_live_notification.
    #
    # request is a Hash sent as given, with the reference's snake_case keys
    # as Symbols or Strings:
    #   :identifiers       - the person, who must already exist: exactly one
    #                        of :id, :email, :phone or :cio_id (the person's
    #                        cio_id without the `cio_` prefix; :internal, its
    #                        old name, still works). You can't target
    #                        anonymous profiles. Required
    #   :notification_type - the reverse-DNS identifier of the activity type,
    #                        like "io.customer.livenotifications.segments";
    #                        it must match a type your app registered with
    #                        the SDK. Required
    #   :attributes        - static fields used to create the activity, at
    #                        least one; on iOS they can't change after
    #                        start. Required
    #   :content_state     - the initial dynamic content, at least one
    #                        field. Required
    #   :instance_id       - your own ID for the activity, a ULID you
    #                        generated in the last 24 hours; use a new one
    #                        for each person and each activity. A start
    #                        repeated with the same instance_id answers 200
    #                        and doesn't start a second activity, even if the
    #                        first start failed, so you can safely retry a
    #                        start you got no response to. Without it,
    #                        Customer.io generates one
    #   :device_id         - the device token of the device to start it on
    #   :platform          - "ios" or "android"
    #   :app_identifier    - the bundle ID or package name of the app to
    #                        start it on, when your workspace has multiple
    #                        apps
    #   :push_payload      - the alert shown when the activity starts,
    #                        `{ alert: { title:, body:, sound: } }`; required
    #                        for iOS
    #   :deep_link         - a link to open when the person taps the activity
    #   :expiration        - a Unix timestamp (seconds), at most 8 hours from
    #                        now, for when Customer.io marks the activity
    #                        `expired`; after that, Customer.io doesn't send
    #                        any more updates or ends for it. It doesn't
    #                        change or remove anything on the person's
    #                        phone; use :stale_date for that. Left out, 0
    #                        or a time in the past, the activity expires 8
    #                        hours after it starts
    #   :stale_date        - a Unix timestamp (seconds) for when the
    #                        content goes out of date on an iPhone, like
    #                        when a delivery should have arrived; it must be
    #                        in the future and at most 8 hours away. At
    #                        about that time, iOS tells your app's widget,
    #                        and the widget chooses what to show. Set it at
    #                        least a few minutes ahead: an iPhone doesn't
    #                        show an activity that arrives after its
    #                        stale_date. Android ignores it
    #
    # On iOS this is a push-to-start, which needs iOS 17.2 or later and a
    # push-to-start token for the notification_type on the device (the iOS
    # SDK registers one); on Android the SDK renders an FCM data message. The
    # activity is queued, so #get_live_notification can answer 404 for a
    # moment after this returns. The API answers 400, raised as
    # InvalidResponse, for a malformed request, like a missing required field,
    # a `cio_`-prefixed :cio_id, an :instance_id that isn't a recent ULID or
    # a :stale_date that isn't in the future or is more than 8 hours away;
    # 404 for a person who doesn't exist; and 409 for an :instance_id you
    # already used to start an activity for another person or another
    # notification_type (until that start is processed, it answers 200 and
    # sends nothing).
    # A request or identifiers that aren't a Hash, a missing
    # notification_type, or missing or empty attributes or content_state,
    # raise ArgumentError before anything is sent.
    def start_live_notification(request)
      validate_hash!(request, "request")
      validate_hash!(hash_value(request, :identifiers), "identifiers")
      validate_non_empty_string!(hash_value(request, :notification_type), "notification_type")
      %i[attributes content_state].each do |field|
        value = hash_value(request, field)
        raise ArgumentError, "#{field} is required to start a live notification" if value.nil? || value == {}
      end

      deliver(live_notifications_path("start"), request)
    end

    # Pushes a new content state to a running live notification, by the
    # `instance_id` #start_live_notification returned. The device re-renders
    # the activity from the state you send, so send the full content state
    # every time, not just the fields that changed: the platforms don't
    # support partial updates.
    #
    # request is a Hash sent as given, with Symbol or String keys:
    #   :instance_id   - the activity's instance ID. Required
    #   :content_state - the complete new content state. Required
    #   :attributes    - static fields, for renderers that need them
    #                    alongside the content state; on iOS they can't
    #                    change after start
    #   :push_payload  - an alert to go with the update,
    #                    `{ alert: { title:, body:, sound: } }`; an alert
    #                    needs both its title and body
    #   :deep_link     - a link to open when the person taps the activity
    #   :stale_date    - a Unix timestamp (seconds), at most 8 hours from
    #                    now, for when the new content goes out of date on
    #                    an iPhone. At about that time, iOS tells your
    #                    app's widget, and the widget chooses what to show.
    #                    A time that has already passed makes the content
    #                    out of date as soon as it arrives. An update
    #                    without :stale_date clears the earlier one, so
    #                    send it with every update. Android ignores it
    #
    # Returns the parsed response, `{ "instance_id" => "..." }`. The API
    # answers 400, raised as InvalidResponse, for a malformed request, an
    # instance_id that isn't a valid ULID, a stale_date that is negative or
    # more than 8 hours from now, or an alert without a title or body. A
    # request that isn't a Hash, or a missing instance_id, raises
    # ArgumentError before anything is sent.
    def update_live_notification(request)
      validate_live_notification_instance!(request)

      deliver(live_notifications_path("update"), request)
    end

    # Ends a running live notification, by the `instance_id`
    # #start_live_notification returned, optionally with a final content
    # state to show. On iPhone the final content can stay on the Lock Screen
    # for up to 4 hours; set :dismissal_date to choose when iOS removes it.
    # On Android the SDK normally renders the final content as a notification
    # that is no longer ongoing.
    #
    # request is a Hash sent as given, with Symbol or String keys:
    #   :instance_id    - the activity's instance ID. Required
    #   :content_state  - the final content state to show; defaults to the
    #                     last state you sent
    #   :attributes     - static fields, for renderers that need them
    #                     alongside the content state
    #   :push_payload   - an alert to go with the end event,
    #                     `{ alert: { title:, body:, sound: } }`; an alert
    #                     needs both its title and body
    #   :deep_link      - a link to open when the person taps the activity
    #   :dismissal_date - a Unix timestamp in seconds, at most 4 hours from
    #                     now, for when iOS removes the ended activity from
    #                     the Lock Screen; 0 or a time in the past removes
    #                     it right away. Left out, iOS decides, and it can
    #                     stay for up to 4 hours. Android ignores it
    #
    # Returns the parsed response, `{ "instance_id" => "..." }`. The API
    # answers 400, raised as InvalidResponse, for a malformed request, an
    # instance_id that isn't a valid ULID, a dismissal_date that is negative
    # or more than 4 hours from now, or an alert without a title or body. A
    # request that isn't a Hash, or a missing instance_id, raises
    # ArgumentError before anything is sent.
    def end_live_notification(request)
      validate_live_notification_instance!(request)

      deliver(live_notifications_path("end"), request)
    end

    # Gets a live notification's current state, lifecycle timestamps and the
    # status of its most recent delivery, by the `instance_id`
    # #start_live_notification returned. Returns the parsed response:
    #   instance_id       - the activity's instance ID
    #   notification_type - the activity's reverse-DNS type identifier
    #   platform          - the device platform, "ios" or "android"
    #   state             - "active", "ended", "expired" or "failed"
    #   failure_reason    - why the activity failed, when state is
    #                       "failed"; otherwise nil
    #   started_at        - when the activity started (Unix timestamp)
    #   ended_at          - when it ended (Unix timestamp), or nil
    #   expires_at        - when it expires (Unix timestamp), or nil
    #   last_delivery     - the most recent delivery, `{ "id" => ...,
    #                       "operation" => ..., "status" => ...,
    #                       "source" => ..., "created_at" => ... }`, or nil.
    #                       operation is "start", "update" or "end", and
    #                       status "queued", "sent", "failed" or
    #                       "undeliverable"
    #
    # A recently started activity can answer 404, raised as InvalidResponse,
    # until it's processed. The API answers 400 for an instance_id that isn't
    # a valid ULID. A missing instance_id raises ArgumentError before
    # anything is sent.
    def get_live_notification(instance_id)
      validate_non_empty_string!(instance_id, "instance_id")

      deliver(live_notifications_path(escape(instance_id)), nil, :get)
    end

    private

    # Sends a GET to one of a person's resources, like "segments", with the
    # options named in `allowed` as the query string.
    def get_customer_resource(customer_id, resource, options, allowed)
      validate_customer_id!(customer_id)

      deliver(with_query(customers_path(escape(customer_id), resource), options, allowed), nil, :get)
    end

    # Sends a GET to one of an object's resources, like "attributes", with the
    # options named in `allowed` as the query string.
    def get_object_resource(object_type_id, object_id, resource, options, allowed)
      validate_whole_number!(object_type_id, "object_type_id")
      valid = object_id.is_a?(Integer) || (object_id.is_a?(String) && !object_id.strip.empty?)
      raise ArgumentError, "object_id must be a non-empty string or an integer" unless valid

      path = objects_path(object_type_id, escape(object_id), resource)
      deliver(with_query(path, options, allowed), nil, :get)
    end

    # Sends a request and returns the parsed response. With json_lines, a
    # successful body is JSON Lines, one JSON value per line, and comes back
    # as an Array of them.
    def deliver(path, message, method = :post, json_lines: false)
      handle_response(@client.request(method, path, message), json_lines: json_lines)
    end

    # Returns the parsed body of a response, as #deliver describes.
    def handle_response(response, json_lines: false)
      case response
      when Net::HTTPNoContent
        nil
      when Net::HTTPSuccess
        json_lines ? parse_json_lines(response.body) : JSON.parse(response.body)
      when Net::HTTPBadRequest
        raise InvalidResponse.new(response.code, bad_request_reason(response.body), response)
      else
        raise InvalidResponse.new(response.code, response.body, response)
      end
    end

    # Parses a JSON Lines body into an Array, skipping blank lines. The API
    # answers `null` for a collection with no rows, which gives `[]`.
    def parse_json_lines(body)
      body.to_s.each_line.reject { |line| line.strip.empty? }.map { |line| JSON.parse(line) }.compact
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

    def validate_customer_id!(customer_id)
      valid = customer_id.is_a?(Integer) || (customer_id.is_a?(String) && !customer_id.strip.empty?)
      raise ArgumentError, "customer_id must be a non-empty string or an integer" unless valid
    end

    def validate_message_id!(message_id)
      validate_non_empty_string!(message_id, "message_id")
    end

    def validate_non_empty_string!(value, name)
      valid = value.is_a?(String) && !value.strip.empty?
      raise ArgumentError, "#{name} must be a non-empty string" unless valid
    end

    def validate_hash_array!(value, name)
      valid = value.is_a?(Array) && !value.empty? && value.all?(Hash)
      raise ArgumentError, "#{name} must be a non-empty array of hashes" unless valid
    end

    # Raises the API's own error when a push, SMS, WhatsApp, inbox or in-app
    # send leaves out one of the request's REQUIRED_FIELDS.
    def validate_send_fields!(req)
      req.class::REQUIRED_FIELDS.each do |field|
        raise ArgumentError, SEND_FIELD_ERRORS.fetch(field) if hash_value(req.message, field).nil?
      end
    end

    # Raises the API's own error when a collection source leaves out its
    # provider, or its credentials for a provider the API names.
    def validate_collection_source_credentials!(source)
      provider = hash_value(source, :provider).to_s.strip.downcase
      raise ArgumentError, "provider must be s3, gcs or azure" if provider.empty?

      credentials = hash_value(source, :credentials)
      return unless credentials.nil? || credentials == {}

      error = COLLECTION_SOURCE_CREDENTIAL_ERRORS[provider]
      raise ArgumentError, error if error
    end

    # Checks a live notification update or end request before it is sent.
    def validate_live_notification_instance!(request)
      validate_hash!(request, "request")
      validate_non_empty_string!(hash_value(request, :instance_id), "instance_id")
    end

    # Reads an IO's remaining bytes for #create_asset. IO#read with a length
    # reads raw bytes without transcoding, so a file opened in text mode or
    # with an internal encoding hands over its bytes, and the caller's IO (or
    # a StringIO's string) is left as it was: no binmode.
    def read_asset_bytes(io)
      bytes = String.new(encoding: Encoding::BINARY)
      while (chunk = io.read(ASSET_READ_CHUNK))
        bytes << chunk
      end
      bytes
    end

    # Builds the multipart file part of #create_asset from its file Hash.
    def asset_file_part(file)
      data = hash_value(file, :data)
      data = read_asset_bytes(data) if data.respond_to?(:read)
      raise ArgumentError, "data must be a string or an IO" unless data.is_a?(String)

      filename = hash_value(file, :filename)
      validate_non_empty_string!(filename, "filename")

      content_type = hash_value(file, :content_type)
      content_type = nil if content_type.is_a?(String) && content_type.strip.empty?
      content_type ||= ASSET_CONTENT_TYPES[File.extname(filename).delete_prefix(".").downcase]

      ["file", data, { filename: filename, content_type: content_type }]
    end

    # Reads a key from a Hash that may have symbol or string keys.
    def hash_value(hash, key)
      hash.fetch(key) { hash[key.to_s] }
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

    def customers_path(*segments)
      ["/v1/customers", *segments].join("/")
    end

    def optouts_path
      "/v1/optouts"
    end

    def segments_path(*segments)
      ["/v1/segments", *segments].join("/")
    end

    def exports_path(*segments)
      ["/v1/exports", *segments].join("/")
    end

    def object_types_path
      "/v1/object_types"
    end

    def objects_path(*segments)
      ["/v1/objects", *segments].join("/")
    end

    def activities_path
      "/v1/activities"
    end

    def messages_path(*segments)
      ["/v1/messages", *segments].join("/")
    end

    def snippets_path(*segments)
      ["/v1/snippets", *segments].join("/")
    end

    def reporting_webhooks_path(*segments)
      ["/v1/reporting_webhooks", *segments].join("/")
    end

    def campaigns_path(*segments)
      ["/v1/campaigns", *segments].join("/")
    end

    def newsletters_path(*segments)
      ["/v1/newsletters", *segments].join("/")
    end

    def collections_path(*segments)
      ["/v1/collections", *segments].join("/")
    end

    def assets_path(*segments)
      ["/v1/assets", *segments].join("/")
    end

    def sender_identities_path(*segments)
      ["/v1/sender_identities", *segments].join("/")
    end

    def subscription_topics_path
      "/v1/subscription_topics"
    end

    def subscription_channels_path
      "/v1/subscription_channels"
    end

    def subscription_center_path(*segments)
      ["/v1/subscription_center", *segments].join("/")
    end

    def ip_addresses_path
      "/v1/info/ip_addresses"
    end

    def esp_path(*segments)
      ["/v1/esp", *segments].join("/")
    end

    def data_index_path(kind)
      "/v1/data_index/#{kind}"
    end

    def workspaces_path
      "/v1/workspaces"
    end

    def audit_logs_path(*segments)
      ["/v1/audit_logs", *segments].join("/")
    end

    def account_audit_logs_path(*segments)
      ["/v1/account/audit_logs", *segments].join("/")
    end

    def live_notifications_path(*segments)
      ["/v1/live_notifications", *segments].join("/")
    end
  end
end

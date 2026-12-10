# frozen_string_literal: true

require "addressable/uri"

module Customerio
  class IdentifierType
    ID = "id"
    EMAIL = "email"
    CIOID = "cio_id"
  end

  class Client
    DELIVERY_OPENED = "opened"
    DELIVERY_CLICKED = "clicked"
    DELIVERY_CONVERTED = "converted"
    DELIVERY_DELIVERED = "delivered"
    DELIVERY_BOUNCED = "bounced"
    DELIVERY_DEFERRED = "deferred"
    DELIVERY_DROPPED = "dropped"
    DELIVERY_SPAMMED = "spammed"

    VALID_DELIVERY_METRICS = [
      DELIVERY_OPENED, DELIVERY_CLICKED, DELIVERY_CONVERTED,
      DELIVERY_DELIVERED, DELIVERY_BOUNCED, DELIVERY_DEFERRED,
      DELIVERY_DROPPED, DELIVERY_SPAMMED
    ].freeze

    VALID_PUSH_EVENTS = [DELIVERY_OPENED, DELIVERY_CONVERTED, DELIVERY_DELIVERED].freeze

    # @deprecated Use DELIVERY_OPENED, DELIVERY_CONVERTED, DELIVERY_DELIVERED instead.
    PUSH_OPENED = DELIVERY_OPENED
    PUSH_CONVERTED = DELIVERY_CONVERTED
    PUSH_DELIVERED = DELIVERY_DELIVERED

    class MissingIdAttributeError < StandardError; end
    class ParamError < StandardError; end

    def initialize(site_id, api_key, options = {})
      options = options.dup
      options[:region] = Regions::US if options[:region].nil?
      unless options[:region].is_a?(Regions::Region)
        raise ArgumentError, "region must be an instance of Customerio::Regions::Region"
      end

      options[:url] = options[:region].track_url if options[:url].nil? || options[:url].empty?
      @client = BaseClient.new({ site_id: site_id, api_key: api_key }, options)
    end

    def identify(attributes)
      create_or_update(attributes)
    end

    def delete(customer_id)
      raise ParamError, "customer_id must be a non-empty string" if empty?(customer_id)

      @client.request_and_verify_response(:delete, customer_path(customer_id))
    end

    def suppress(customer_id)
      raise ParamError, "customer_id must be a non-empty string" if empty?(customer_id)

      @client.request_and_verify_response(:post, suppress_path(customer_id))
    end

    def unsuppress(customer_id)
      raise ParamError, "customer_id must be a non-empty string" if empty?(customer_id)

      @client.request_and_verify_response(:post, unsuppress_path(customer_id))
    end

    # Sends an event for a person. `event_type` (optional) is sent as the event's `type`:
    # "page", "screen" or "event". Without it, the API records an "event".
    def track(customer_id, event_name, attributes = {}, id: nil, timestamp: nil, event_type: nil) # rubocop:disable Metrics/ParameterLists
      raise ParamError, "customer_id must be a non-empty string" if empty?(customer_id)
      raise ParamError, "event_name must be a non-empty string" if empty?(event_name)

      create_customer_event(customer_id, event_name, attributes, id: id, timestamp: timestamp, event_type: event_type)
    end

    def pageview(customer_id, page, attributes = {})
      raise ParamError, "customer_id must be a non-empty string" if empty?(customer_id)
      raise ParamError, "page must be a non-empty string" if empty?(page)

      create_pageview_event(customer_id, page, attributes)
    end

    # Sends an event without a person. `event_type` (optional) is sent as the event's `type`:
    # "page", "screen" or "event". Without it, the API records an "event".
    def track_anonymous(anonymous_id, event_name, attributes = {}, id: nil, timestamp: nil, event_type: nil) # rubocop:disable Metrics/ParameterLists
      raise ParamError, "event_name must be a non-empty string" if empty?(event_name)

      create_anonymous_event(anonymous_id, event_name, attributes, id: id, timestamp: timestamp, event_type: event_type)
    end

    def add_device(customer_id, device_id, platform, data = {})
      raise ParamError, "customer_id must be a non-empty string" if empty?(customer_id)
      raise ParamError, "device_id must be a non-empty string" if empty?(device_id)
      raise ParamError, "platform must be a non-empty string" if empty?(platform)

      data = {} if data.nil?

      raise ParamError, "data parameter must be a hash" unless data.is_a?(Hash)

      @client.request_and_verify_response(
        :put,
        device_path(customer_id),
        device: data.merge(id: device_id, platform: platform)
      )
    end

    def delete_device(customer_id, device_id)
      raise ParamError, "customer_id must be a non-empty string" if empty?(customer_id)
      raise ParamError, "device_id must be a non-empty string" if empty?(device_id)

      @client.request_and_verify_response(:delete, device_id_path(customer_id, device_id))
    end

    def track_push_notification_event(event_name, attributes = {})
      keys = %i[delivery_id device_id timestamp]
      attributes = symbolize_keys(attributes).slice(*keys)

      unless VALID_PUSH_EVENTS.include?(event_name)
        raise ParamError, "event_name must be one of opened, converted, or delivered"
      end

      raise ParamError, "delivery_id must be a non-empty string" if empty?(attributes[:delivery_id])
      raise ParamError, "device_id must be a non-empty string" if empty?(attributes[:device_id])
      raise ParamError, "timestamp must be a valid timestamp" unless valid_timestamp?(attributes[:timestamp])

      @client.request_and_verify_response(
        :post,
        track_push_notification_event_path,
        attributes.merge(event: event_name)
      )
    end

    def track_delivery_metric(metric_name, attributes = {})
      keys = %i[delivery_id timestamp recipient reason href]
      attributes = symbolize_keys(attributes).slice(*keys)

      unless VALID_DELIVERY_METRICS.include?(metric_name)
        raise ParamError, "metric_name must be one of: #{VALID_DELIVERY_METRICS.join(', ')}"
      end

      raise ParamError, "delivery_id must be a non-empty string" if empty?(attributes[:delivery_id])

      body = { delivery_id: attributes[:delivery_id], metric: metric_name }
      validate_timestamp!(attributes[:timestamp])
      body[:timestamp] = attributes[:timestamp] if valid_timestamp?(attributes[:timestamp])
      body[:recipient] = attributes[:recipient] unless empty?(attributes[:recipient])
      body[:reason] = attributes[:reason] unless empty?(attributes[:reason])
      body[:href] = attributes[:href] unless empty?(attributes[:href])

      @client.request_and_verify_response(:post, delivery_metrics_path, body)
    end

    def merge_customers(primary_id_type, primary_id, secondary_id_type, secondary_id)
      raise ParamError, "invalid primary_id_type" unless valid_id_type?(primary_id_type)
      raise ParamError, "primary_id must be a non-empty string" if empty?(primary_id)
      raise ParamError, "invalid secondary_id_type" unless valid_id_type?(secondary_id_type)
      raise ParamError, "secondary_id must be a non-empty string" if empty?(secondary_id)

      body = { primary: { primary_id_type => primary_id }, secondary: { secondary_id_type => secondary_id } }

      @client.request_and_verify_response(:post, merge_customers_path, body)
    end

    def batch(operations)
      raise ParamError, "operations must be a non-empty array" unless operations.is_a?(Array) && !operations.empty?

      @client.request_and_verify_response(:post, batch_path, batch: operations)
    end

    # Sends one Track v2 operation: a change to a person, an object or a
    # delivery, like identifying or deleting a person, tracking an event or
    # relating a person to an object. `operation` is a non-empty Hash in the
    # same shape as one item of #batch, such as
    # `{ type: "person", identifiers: { id: "42" }, action: "identify", attributes: { plan: "premium" } }`,
    # and is sent as given. The request must be smaller than 32 KB. Returns
    # the response, like #batch.
    def entity(operation)
      raise ParamError, "operation must be a non-empty hash" unless operation.is_a?(Hash) && !operation.empty?

      @client.request_and_verify_response(:post, entity_path, operation)
    end

    # Adds people to a manual segment. `segment_id` is the segment's numeric id.
    # `ids` is a non-empty array of up to 1000 identifiers, all of the kind
    # `id_type` names: "id" (the API's default when `id_type` is nil), "email",
    # "cio_id" or "phone" (E.164 format). `email` and `phone` work only when they
    # are identifiers in your workspace. The API doesn't check that the people
    # exist and doesn't create profiles. Data-driven segments can't be changed
    # this way.
    def add_customers_to_segment(segment_id, ids, id_type = nil)
      change_segment(segment_id, ids, id_type, "add_customers")
    end

    # Removes people from a manual segment. The arguments work as in
    # #add_customers_to_segment.
    def remove_customers_from_segment(segment_id, ids, id_type = nil)
      change_segment(segment_id, ids, id_type, "remove_customers")
    end

    # Looks up the region of the account these credentials belong to. Returns
    # the parsed response, `{ "url" => ..., "region" => ..., "environment_id" => ... }`:
    # `url` is the Track API URL to use ("https://track.customer.io" or
    # "https://track-eu.customer.io"), `region` is "us" or "eu", and
    # `environment_id` is the id of the workspace the credentials are for.
    def get_account_region # rubocop:disable Naming/AccessorMethodName
      JSON.parse(@client.request_and_verify_response(:get, account_region_path).body)
    end

    # Submits a form response on behalf of a person. `form_id` names the
    # form; an id Customer.io doesn't recognize creates a new form connection.
    # `data` is a non-empty Hash of form fields with String values, sent as
    # given. It must hold one identifier, `id` or `email` (depending on the
    # identifiers your workspace supports), or a field mapped to one; a
    # person who doesn't exist yet is created. Returns the response; the API
    # answers 204 No Content.
    def submit_form(form_id, data = {})
      raise ParamError, "form_id must be a non-empty string" if empty?(form_id)
      raise ParamError, "data must be a non-empty hash" unless data.is_a?(Hash) && !data.empty?

      @client.request_and_verify_response(:post, form_submit_path(form_id), data: data)
    end

    # Unsubscribes the person a delivery went to, for a custom unsubscribe
    # page: sets their `unsubscribed` attribute to true and attributes the
    # unsubscribe to that delivery. Pass `unsubscribe` false to set it back to
    # false. `delivery_id` is the delivery's id (the `CIO-Delivery-ID`).
    # The request goes to the Track API host root, `/unsubscribe/{delivery_id}`,
    # not under `/api/v1`; this endpoint doesn't need credentials. Returns the
    # response; the API answers 200 with an empty JSON object, and 400 for a
    # delivery id it doesn't recognize.
    def unsubscribe(delivery_id, unsubscribe = true) # rubocop:disable Style/OptionalBooleanParameter
      raise ParamError, "delivery_id must be a non-empty string" if empty?(delivery_id)

      @client.request_and_verify_response(:post, unsubscribe_path(delivery_id), unsubscribe: unsubscribe)
    end

    private

    def escape(val)
      # CGI.escape is recommended for escaping, however, it doesn't correctly escape spaces.
      Addressable::URI.encode_component(val.to_s, Addressable::URI::CharacterClasses::UNRESERVED)
    end

    def device_path(customer_id)
      "/api/v1/customers/#{escape(customer_id)}/devices"
    end

    def device_id_path(customer_id, device_id)
      "/api/v1/customers/#{escape(customer_id)}/devices/#{escape(device_id)}"
    end

    def customer_path(id)
      "/api/v1/customers/#{escape(id)}"
    end

    def suppress_path(customer_id)
      "/api/v1/customers/#{escape(customer_id)}/suppress"
    end

    def unsuppress_path(customer_id)
      "/api/v1/customers/#{escape(customer_id)}/unsuppress"
    end

    def track_push_notification_event_path
      "/push/events"
    end

    def delivery_metrics_path
      "/api/v1/metrics"
    end

    def merge_customers_path
      "/api/v1/merge_customers"
    end

    def batch_path
      "/api/v2/batch"
    end

    def entity_path
      "/api/v2/entity"
    end

    def account_region_path
      "/api/v1/accounts/region"
    end

    def form_submit_path(form_id)
      "/api/v1/forms/#{escape(form_id)}/submit"
    end

    def unsubscribe_path(delivery_id)
      "/unsubscribe/#{escape(delivery_id)}"
    end

    def segment_path(segment_id, action)
      "/api/v1/segments/#{escape(segment_id)}/#{action}"
    end

    def create_or_update(attributes = {})
      attributes = symbolize_keys(attributes)
      if empty?(attributes[:id]) && empty?(attributes[:cio_id]) && empty?(attributes[:customer_id])
        raise MissingIdAttributeError, "Must provide a customer id"
      end

      # Use cio_id as the identifier, if present,
      # to allow the id and email identifiers to be updated.
      # The person is identified by a customer ID, which is included
      # in the path to the Track v1 API. Choose the ID in this order
      # from highest to lowest precedence:
      #
      # 1. customer_id: "id", an email address, or "cio_id" value.
      #    Any "cio_id" values need to be prefixed "cio_"
      #    so that the Track v1 API knows it's a cio_id.
      #
      # 2. cio_id: The cio_id value (no prefix required).
      #
      # 3. id: The id value.
      customer_id = attributes[:id]
      customer_id = "cio_#{attributes[:cio_id]}" unless empty?(attributes[:cio_id])
      customer_id = attributes[:customer_id] unless empty?(attributes[:customer_id])

      # customer_id is not an attribute, so remove it.
      attributes.delete(:customer_id)

      url = customer_path(customer_id)
      @client.request_and_verify_response(:put, url, attributes)
    end

    def change_segment(segment_id, ids, id_type, action)
      raise ParamError, "segment_id must be a non-empty string" if empty?(segment_id)
      raise ParamError, "ids must be a non-empty array" unless ids.is_a?(Array) && !ids.empty?

      path = segment_path(segment_id, action)
      path += "?id_type=#{escape(id_type)}" unless empty?(id_type)
      @client.request_and_verify_response(:post, path, ids: ids)
    end

    def create_customer_event(customer_id, event_name, attributes = {}, id: nil, timestamp: nil, event_type: nil) # rubocop:disable Metrics/ParameterLists
      create_event(
        url: "#{customer_path(customer_id)}/events",
        event_name: event_name,
        event_type: event_type,
        attributes: attributes,
        id: id,
        timestamp: timestamp
      )
    end

    def create_anonymous_event(anonymous_id, event_name, attributes = {}, id: nil, timestamp: nil, event_type: nil) # rubocop:disable Metrics/ParameterLists
      create_event(
        url: "/api/v1/events",
        event_name: event_name,
        anonymous_id: anonymous_id,
        event_type: event_type,
        attributes: attributes,
        id: id,
        timestamp: timestamp
      )
    end

    def create_pageview_event(customer_id, page, attributes = {})
      create_event(
        url: "#{customer_path(customer_id)}/events",
        event_type: "page",
        event_name: page,
        attributes: attributes
      )
    end

    def create_event(url:, event_name:, anonymous_id: nil, event_type: nil, attributes: {}, id: nil, timestamp: nil) # rubocop:disable Metrics/ParameterLists
      body = { name: event_name, data: attributes }
      effective_timestamp = timestamp || attributes[:timestamp]
      if effective_timestamp
        validate_timestamp!(effective_timestamp)
        body[:timestamp] = effective_timestamp
      end
      body[:anonymous_id] = anonymous_id unless empty?(anonymous_id)
      body[:type] = event_type unless empty?(event_type)
      body[:id] = id unless empty?(id)

      @client.request_and_verify_response(:post, url, body)
    end

    def valid_timestamp?(timestamp)
      timestamp.is_a?(Integer) && timestamp > 999_999_999 && timestamp < 100_000_000_000
    end

    def validate_timestamp!(timestamp)
      return if timestamp.nil?
      return if valid_timestamp?(timestamp)

      raise ParamError, "timestamp must be a valid integer (seconds since epoch, 10-digit range)"
    end

    def empty?(val)
      val.nil? || (val.is_a?(String) && val.strip.empty?)
    end

    def valid_id_type?(input)
      [IdentifierType::ID, IdentifierType::CIOID, IdentifierType::EMAIL].include? input
    end

    def symbolize_keys(hash)
      hash.transform_keys(&:to_sym)
    end
  end
end

# frozen_string_literal: true

require "json"
require "securerandom"
require "time"
require "uri"

module Customerio
  # Client for the Customer.io Pipelines (Data Pipelines) API, the
  # Segment-compatible identify, track, page, screen, group, alias and batch
  # calls at `cdp.customer.io` (`cdp-eu.customer.io` in the EU).
  #
  # Authenticates with a public (`pk_`) or secret (`sk_`) key as a Bearer
  # token, or with a legacy Data Pipelines source write key over Basic auth.
  # For a `pk_` / `sk_` key the region comes from the key, and Regions::US or
  # Regions::EU disagreeing with it raises ArgumentError. A write key defaults
  # to Regions::US.
  #
  # Payloads are Hashes with the Pipelines wire field names, which are
  # camelCase (`userId`, `anonymousId`, `groupId`, `previousId`, `messageId`).
  # `messageId`, `timestamp` and `context.library` are filled in on every call
  # when you leave them out; values you pass always win. A Time, DateTime or
  # Date `timestamp` is sent as ISO 8601 in UTC (a Date as midnight UTC).
  #
  # Every method returns the parsed JSON response, `{}` for an empty body, and
  # raises InvalidResponse when the API answers with a non-2xx status.
  #
  #   cdp = Customerio::PipelinesClient.new(ENV["CIO_API_KEY"])
  #   cdp.identify(userId: "123", traits: { email: "a@example.com" })
  #   cdp.track(userId: "123", event: "Signed Up")
  class PipelinesClient
    PIPELINES_URLS = {
      Regions::US => "https://cdp.customer.io",
      Regions::EU => "https://cdp-eu.customer.io"
    }.freeze

    KEY_REGIONS = { "us" => Regions::US, "eu" => Regions::EU }.freeze
    private_constant :KEY_REGIONS

    BATCH_TYPES = %w[identify track page screen group alias].freeze
    private_constant :BATCH_TYPES

    attr_reader :region

    # `write_key` is a `pk_` / `sk_` key, or a legacy Data Pipelines source
    # write key (Data Pipelines -> Sources).
    #
    # Options:
    # * `region`: Regions::US or Regions::EU. Defaults to the key's region, or
    #   Regions::US for a write key. A custom Regions::Region needs `url`.
    # * `url`: overrides the region's Pipelines host, like
    #   `"https://cdp.customer.io"`. Must be https with a `pk_` / `sk_` key.
    # * `strict_mode`: when true, sends `X-Strict-Mode: 1` on every request so
    #   the API validates payloads and answers with real HTTP errors.
    # * `default_context`: a Hash merged under every call's `context`; the
    #   call's own `context` wins on key conflicts.
    # * `timeout`: HTTP connect and read timeout in seconds (default 10).
    def initialize(write_key, options = {})
      write_key = write_key.to_s.strip
      raise ArgumentError, "write_key is required" if write_key.empty?

      match = UnifiedClient::KEY_PREFIX.match(write_key)
      @region = resolve_region(match && match[2], options[:region])
      url = pipelines_url(options[:url])
      check_https("url", url) if match

      @headers = options[:strict_mode] ? { "X-Strict-Mode" => "1" } : {}
      @auto_context = hash_with_symbol_keys(options[:default_context] || {}, "default_context")
                      .merge(library: { name: "customerio-ruby", version: VERSION })

      auth = match ? { app_key: write_key } : { site_id: write_key, api_key: "" }
      @client = BaseClient.new(auth, options.merge(url: url))
    end

    # Adds or updates a person and their `traits`. Needs `userId` or
    # `anonymousId`.
    def identify(payload)
      payload = normalize(payload)
      check_call!("identify", payload)

      deliver("/v1/identify", envelope(payload))
    end

    # Records an `event` for a person, or for the group `groupId`, with
    # optional `properties`. Needs `userId`, `anonymousId` or `groupId`, and
    # `event`.
    def track(payload)
      payload = normalize(payload)
      check_call!("track", payload)

      deliver("/v1/track", envelope(payload))
    end

    # Records a page view, with optional `name`, `category` and `properties`.
    # Needs `userId` or `anonymousId`.
    def page(payload)
      payload = normalize(payload)
      check_call!("page", payload)

      deliver("/v1/page", envelope(payload))
    end

    # Records a mobile screen view, with optional `name`, `category` and
    # `properties`. Needs `userId` or `anonymousId`.
    def screen(payload)
      payload = normalize(payload)
      check_call!("screen", payload)

      deliver("/v1/screen", envelope(payload))
    end

    # Sends the group `groupId` (an account or object) with optional group
    # `traits`, and associates the person `userId` or `anonymousId` with it
    # when one is given. Needs `groupId`.
    def group(payload)
      payload = normalize(payload)
      check_call!("group", payload)

      deliver("/v1/group", envelope(payload))
    end

    # Merges the identity `previousId` into `userId` or `anonymousId`. Needs
    # `userId` or `anonymousId`, and `previousId`.
    def alias(payload)
      payload = normalize(payload)
      check_call!("alias", payload)

      deliver("/v1/alias", envelope(payload))
    end

    # Sends several calls in one request. `items` is a non-empty Array of
    # payloads, each with a `type` of "identify", "track", "page", "screen",
    # "group" or "alias". Each item gets its own `messageId`, `timestamp` and
    # `context.library` when it has none.
    #
    # Every item is checked like its single call before anything is sent: an
    # item with no `type`, another `type`, or a missing field raises
    # ArgumentError naming its index, like "items[2]: groupId is required".
    def batch(items)
      raise ArgumentError, "items must be a non-empty Array" unless items.is_a?(Array) && !items.empty?

      items = items.map { |item| normalize(item) }
      items.each_with_index { |item, index| check_batch_item!(item, index) }

      batch = items.map { |item| envelope(item).merge(type: item[:type]) }
      deliver("/v1/batch", { batch: batch })
    end

    private

    # A prefixed key belongs to one region; the other built-in region would
    # accept the events and drop them, so a mismatch can only fail.
    def resolve_region(key_region, region)
      check_region(region)
      return region || Regions::US if key_region.nil?
      return KEY_REGIONS[key_region] if region.nil?

      name = KEY_REGIONS.key(region)
      if name && name != key_region
        raise ArgumentError, "region #{name} does not match the #{key_region} region of this key"
      end

      region
    end

    def check_region(region)
      return if region.nil? || region.is_a?(Regions::Region)

      raise ArgumentError, "region must be an instance of Customerio::Regions::Region"
    end

    def pipelines_url(url)
      return url.to_s unless url.nil? || url.to_s.empty?

      PIPELINES_URLS.fetch(@region) do
        raise ArgumentError, "url is required with a custom region"
      end
    end

    # The key goes out as a Bearer token, so never send it over plain http.
    def check_https(name, url)
      uri = begin
        URI.parse(url)
      rescue URI::InvalidURIError
        raise ArgumentError, "#{name} is not a valid URL: #{url}"
      end
      raise ArgumentError, "#{name} must start with https://" unless uri.scheme == "https"
      raise ArgumentError, "#{name} is not a valid URL: #{url}" if uri.host.to_s.empty?
    end

    def deliver(path, body)
      response = @client.request(:post, path, body, @headers)

      case response
      when Net::HTTPSuccess
        body = response.body.to_s
        body.strip.empty? ? {} : JSON.parse(body)
      else
        raise InvalidResponse.new(response.code, response.body, response)
      end
    end

    # Fills in `messageId`, `timestamp` and `context.library` when missing.
    # The call's own values win over these and over `default_context`.
    def envelope(payload)
      context = @auto_context.merge(hash_with_symbol_keys(payload[:context] || {}, "context"))
      context[:library] ||= @auto_context[:library]

      payload.merge(
        messageId: payload[:messageId] || SecureRandom.uuid,
        timestamp: format_timestamp(payload[:timestamp]),
        context: context
      )
    end

    # The API reads ISO 8601, not Time#to_s ("2026-01-01 00:00:00 UTC"), and
    # replaces a timestamp it can't parse with the time it received the call.
    def format_timestamp(value)
      case value
      when nil then Time.now.utc.iso8601(3)
      when Time then value.getutc.iso8601(3)
      when DateTime then value.to_time.getutc.iso8601(3)
      when Date then Time.utc(value.year, value.month, value.day).iso8601(3)
      else value
      end
    end

    def normalize(payload)
      hash_with_symbol_keys(payload, "payload")
    end

    # The fields each call needs, which are the ones the API refuses a call
    # without in strict mode (and drops it without otherwise).
    def check_call!(type, payload)
      case type
      when "track"
        require_identity!(payload, :groupId)
        require_field!(payload, :event)
      when "group"
        require_field!(payload, :groupId)
      when "alias"
        require_identity!(payload)
        require_field!(payload, :previousId)
      else
        require_identity!(payload)
      end
    end

    def check_batch_item!(item, index)
      type = item[:type]
      raise ArgumentError, "type is required" if empty?(type)
      unless BATCH_TYPES.include?(type.to_s)
        raise ArgumentError, "type must be one of #{BATCH_TYPES[0..-2].join(', ')} or #{BATCH_TYPES[-1]}"
      end

      check_call!(type.to_s, item)
    rescue ArgumentError => e
      raise ArgumentError, "items[#{index}]: #{e.message}"
    end

    # Needs one of userId, anonymousId and any `also` fields, like
    # "userId, anonymousId or groupId is required".
    def require_identity!(payload, *also)
      fields = [:userId, :anonymousId, *also]
      return unless fields.all? { |field| empty?(payload[field]) }

      raise ArgumentError, "#{fields[0..-2].join(', ')} or #{fields[-1]} is required"
    end

    def require_field!(payload, field)
      raise ArgumentError, "#{field} is required" if empty?(payload[field])
    end

    def empty?(val)
      val.nil? || (val.is_a?(String) && val.strip.empty?)
    end

    # Top-level keys only, so `"userId"` and `:userId` are the same field.
    def hash_with_symbol_keys(hash, name)
      raise ArgumentError, "#{name} must be a Hash" unless hash.is_a?(Hash)

      hash.transform_keys(&:to_sym)
    end
  end
end

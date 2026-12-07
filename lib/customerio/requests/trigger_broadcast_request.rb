# frozen_string_literal: true

module Customerio
  class TriggerBroadcastRequest
    # At most one of these may be present. phones is an Array of phone numbers, matched to the phone
    # attribute of people in your workspace; include the country code.
    AUDIENCE_FIELDS = %i[recipients emails ids per_user_data data_file_url phones].freeze

    # Optional top-level fields, sent as given. scheduled_at is a Unix timestamp in seconds (0 or
    # omitted sends now); expires_after is a number of seconds, up to 30 days (0 or omitted: no
    # expiry, but a rate-limited send without it expires after 30 days); rate_limit is a Hash like
    # { rate: 1000, period: "hour", spread: true }; filter is a Hash of segment, attribute and
    # device_attribute conditions, combined with and, or and not, that narrows recipients or a
    # non-empty ids, emails, phones, per_user_data or data_file_url list. phone_ignore_missing skips
    # phone numbers that match no person instead of failing the trigger, and phone_add_duplicates
    # sends to every person who holds a number instead of failing the trigger; both apply to phones
    # and to the phone key in per_user_data and data_file_url entries.
    OPTIONAL_FIELDS = %i[
      data
      email_add_duplicates
      email_ignore_missing
      id_ignore_missing
      scheduled_at
      expires_after
      rate_limit
      filter
      phone_ignore_missing
      phone_add_duplicates
    ].freeze

    attr_reader :broadcast_id, :message

    def initialize(opts)
      raise ArgumentError, "broadcast_id is required" unless opts.key?(:broadcast_id)
      raise ArgumentError, "broadcast_id must be an integer" unless opts[:broadcast_id].is_a?(Integer)

      @broadcast_id = opts[:broadcast_id]
      @message = opts.select { |field, _value| valid_field?(field) }

      audience = AUDIENCE_FIELDS.select { |field| @message.key?(field) }
      raise ArgumentError, "only one of #{AUDIENCE_FIELDS.join(', ')} can be present" if audience.length > 1
    end

    private

    def valid_field?(field)
      OPTIONAL_FIELDS.include?(field) || AUDIENCE_FIELDS.include?(field)
    end
  end
end

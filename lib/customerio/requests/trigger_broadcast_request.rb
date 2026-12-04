# frozen_string_literal: true

module Customerio
  class TriggerBroadcastRequest
    AUDIENCE_FIELDS = %i[recipients emails ids per_user_data data_file_url].freeze

    # Optional top-level fields, sent as given. scheduled_at is a Unix timestamp in seconds (0 or
    # omitted sends now); expires_after is a number of seconds, up to 30 days (0 or omitted: no
    # expiry, but a rate-limited send without it expires after 30 days); rate_limit is a Hash like
    # { rate: 1000, period: "hour", spread: true }; filter is a Hash of segment, attribute and
    # device_attribute conditions, combined with and, or and not, that narrows recipients or a
    # non-empty ids, emails, per_user_data or data_file_url list.
    OPTIONAL_FIELDS = %i[
      data
      email_add_duplicates
      email_ignore_missing
      id_ignore_missing
      scheduled_at
      expires_after
      rate_limit
      filter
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

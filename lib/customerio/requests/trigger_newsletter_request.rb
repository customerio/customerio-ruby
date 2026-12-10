# frozen_string_literal: true

module Customerio
  # A trigger for a repeatable send (a "newsletter" in the API), for
  # APIClient#trigger_newsletter. The repeatable send must be active and not
  # paused; otherwise the API answers 400.
  class TriggerNewsletterRequest
    # At most one of these may be present. With none, the trigger goes to the
    # people who match the conditions set on the repeatable send, and the API
    # refuses it when the repeatable send has no conditions. recipients is a
    # Hash of conditions; ids, emails and phones are Arrays of up to 10,000
    # people who already exist (phones match the phone attribute; include the
    # country code); per_user_data is an Array of Hashes with an id, email or
    # phone key and a data key; data_file_url is the URL of a JSON Lines file
    # of such objects. An empty list is refused with a 422.
    AUDIENCE_FIELDS = %i[recipients ids emails phones per_user_data data_file_url].freeze

    # Optional top-level fields, sent as given. data is a Hash for liquid, as
    # {{trigger.<property>}}, up to 50KB by default. scheduled_at is a Unix
    # timestamp in seconds (0 or omitted sends now; more than 5 minutes in the
    # past is refused). expires_after is a number of seconds, up to 30 days (0
    # or omitted: the repeatable send's expiry). rate_limit is a Hash like
    # { rate: 1000, period: "hour", spread: true } (omitted or nil: the
    # repeatable send's rate limit; a repeatable send on the Daily ramp rate
    # limit refuses every trigger with a 422). filter is a Hash of segment,
    # attribute and device_attribute conditions that keeps only the people who
    # also match it; it needs recipients, a non-empty list or data_file_url,
    # else the API answers 422. The *_ignore_missing flags skip an identifier
    # that matches no person instead of failing the trigger, and
    # email_add_duplicates / phone_add_duplicates send to every person who
    # holds an address or number instead of failing it; the phone flags also
    # apply to the phone key in per_user_data and data_file_url.
    OPTIONAL_FIELDS = %i[
      data
      scheduled_at
      expires_after
      rate_limit
      filter
      id_ignore_missing
      email_ignore_missing
      email_add_duplicates
      phone_ignore_missing
      phone_add_duplicates
    ].freeze

    attr_reader :newsletter_id, :message

    # opts holds :newsletter_id, an Integer, and the fields above as Symbol
    # keys. Any other key raises ArgumentError rather than being dropped, so a
    # misspelled audience key can't turn the request into a send to the
    # repeatable send's own audience.
    def initialize(opts)
      validate_newsletter_id!(opts)

      @newsletter_id = opts[:newsletter_id]
      @message = opts.except(:newsletter_id)

      validate_fields!
    end

    private

    def validate_newsletter_id!(opts)
      raise ArgumentError, "newsletter_id is required" unless opts.key?(:newsletter_id)
      raise ArgumentError, "newsletter_id must be an integer" unless opts[:newsletter_id].is_a?(Integer)
    end

    def validate_fields!
      unknown = @message.keys.reject { |field| valid_field?(field) }
      raise ArgumentError, "unknown field #{unknown.first.inspect} for TriggerNewsletterRequest" unless unknown.empty?

      audience = AUDIENCE_FIELDS.select { |field| @message.key?(field) }
      raise ArgumentError, "only one of #{AUDIENCE_FIELDS.join(', ')} can be present" if audience.length > 1
    end

    def valid_field?(field)
      OPTIONAL_FIELDS.include?(field) || AUDIENCE_FIELDS.include?(field)
    end
  end
end

require 'spec_helper'
require 'json'
require 'base64'
require 'stringio'
require 'tempfile'

describe Customerio::APIClient do
  let(:app_key) { "appkey" }

  let(:client) { Customerio::APIClient.new(app_key) }
  let(:response) { double("Response", code: 200) }

  def api_uri(path)
    "https://api.customer.io#{path}"
  end

  def request_headers
    { 'Authorization': "Bearer #{app_key}", 'Content-Type': 'application/json', 'User-Agent': 'Customer.io Ruby Client/' + Customerio::VERSION }
  end

  def json(data)
    JSON.generate(data)
  end

  it "the base client is initialised with the correct values when no region is passed in" do
    app_key = "appkey"

    expect(Customerio::BaseClient).to(
      receive(:new)
        .with(
          { app_key: app_key },
          {
            region: Customerio::Regions::US,
            url: Customerio::Regions::US.api_url
          }
        )
    )

    client = Customerio::APIClient.new(app_key)
  end

  it "raises an error when an incorrect region is passed in" do
    expect {
      Customerio::APIClient.new("appkey", region: :au)
    }.to raise_error /region must be an instance of Customerio::Regions::Region/
  end

  [Customerio::Regions::US, Customerio::Regions::EU].each do |region|
    it "the base client is initialised with the correct values when the region \"#{region}\" is passed in" do
      app_key = "appkey"

      expect(Customerio::BaseClient).to(
        receive(:new)
          .with(
            { app_key: app_key },
            {
              region: region,
              url: region.api_url
            }
          )
      )

      client = Customerio::APIClient.new(app_key, { region: region })
    end
  end

  describe "#send_email" do
    it "sends a POST request to the /api/send/email path" do
      req = Customerio::SendEmailRequest.new(
        identifiers: {
          id: 'c1',
        },
        transactional_message_id: 1,
      )

      stub_request(:post, api_uri('/v1/send/email'))
        .with(headers: request_headers, body: req.message)
        .to_return(status: 200, body: { delivery_id: 1 }.to_json, headers: {})

      expect(client.send_email(req)).to eq({ "delivery_id" => 1 })
    end

    it "handles validation failures (400)" do
      req = Customerio::SendEmailRequest.new(
        identifiers: {
          id: 'c1',
        },
        transactional_message_id: 1,
      )

      err_json = { meta: { error: "example error" } }.to_json

      stub_request(:post, api_uri('/v1/send/email'))
        .with(headers: request_headers, body: req.message)
        .to_return(status: 400, body: err_json, headers: {})

      expect { client.send_email(req) }.to(
        raise_error(Customerio::InvalidResponse) { |error|
      expect(error.message).to eq("example error")
      expect(error.code).to eq("400")
        }
      )
    end

    it "handles other failures (5xx)" do
      req = Customerio::SendEmailRequest.new(
        identifiers: {
          id: 'c1',
        },
        transactional_message_id: 1,
      )

      stub_request(:post, api_uri('/v1/send/email'))
        .with(headers: request_headers, body: req.message)
        .to_return(status: 500, body: "Server unavailable", headers: {})

      expect { client.send_email(req) }.to(
        raise_error(Customerio::InvalidResponse) { |error|
      expect(error.message).to eq("Server unavailable")
      expect(error.code).to eq("500")
        }
      )
    end

    it "allows attaching file content without encoding" do
      content = 'sample content'

      req = Customerio::SendEmailRequest.new(
        customer_id: 'c1',
        transactional_message_id: 1,
      )

      req.attach('test', content, encode: false)
      expect(req.message[:attachments]['test']).to eq(content)

      stub_request(:post, api_uri('/v1/send/email'))
        .with(headers: request_headers, body: req.message)
        .to_return(status: 200, body: { delivery_id: 1 }.to_json, headers: {})

      client.send_email(req)
    end

    it "allows attaching files with encoding (default)" do
      content = 'sample content'

      req = Customerio::SendEmailRequest.new(
        customer_id: 'c1',
        transactional_message_id: 1,
      )

      req.attach('test', content)
      expect(req.message[:attachments]['test']).to eq(Base64.strict_encode64(content))

      stub_request(:post, api_uri('/v1/send/email'))
        .with(headers: request_headers, body: req.message)
        .to_return(status: 200, body: { delivery_id: 1 }.to_json, headers: {})

      client.send_email(req)
    end

    it "raises error when attaching the same key again" do
      req = Customerio::SendEmailRequest.new(
        customer_id: 'c1',
        transactional_message_id: 1,
      )

      req.attach('test', 'test-content')

      expect { req.attach('test', '') }.to raise_error(/attachment test already exists/)
      expect(req.message[:attachments]).to eq({ "test" => Base64.strict_encode64("test-content") })
    end
  end

  describe "#send_push" do
    it "sends a POST request to the /api/send/push path" do
      req = Customerio::SendPushRequest.new(
        identifiers: {
          id: 'c1',
        },
        transactional_message_id: 1,
      )

      stub_request(:post, api_uri('/v1/send/push'))
        .with(headers: request_headers, body: req.message)
        .to_return(status: 200, body: { delivery_id: 1 }.to_json, headers: {})

      expect(client.send_push(req)).to eq({ "delivery_id" => 1 })
    end

    it "handles validation failures (400)" do
      req = Customerio::SendPushRequest.new(
        identifiers: {
          id: 'c1',
        },
        transactional_message_id: 1,
      )

      err_json = { meta: { error: "example error" } }.to_json

      stub_request(:post, api_uri('/v1/send/push'))
        .with(headers: request_headers, body: req.message)
        .to_return(status: 400, body: err_json, headers: {})

      expect { client.send_push(req) }.to(
        raise_error(Customerio::InvalidResponse) { |error|
      expect(error.message).to eq("example error")
      expect(error.code).to eq("400")
        }
      )
    end

    it "handles other failures (5xx)" do
      req = Customerio::SendPushRequest.new(
        identifiers: {
          id: 'c1',
        },
        transactional_message_id: 1,
      )

      stub_request(:post, api_uri('/v1/send/push'))
        .with(headers: request_headers, body: req.message)
        .to_return(status: 500, body: "Server unavailable", headers: {})

      expect { client.send_push(req) }.to(
        raise_error(Customerio::InvalidResponse) { |error|
      expect(error.message).to eq("Server unavailable")
      expect(error.code).to eq("500")
        }
      )
    end

    it "sets custom_device correctly if device present in req" do
      req = Customerio::SendPushRequest.new(
        identifiers: {
          id: 'c1',
        },
        transactional_message_id: 1,
        device: {
          platform: 'ios',
          token: 'sample-token',
        }
      )

      expect(req.message[:custom_device]).to eq({
        platform: 'ios',
        token: 'sample-token',
      })

      stub_request(:post, api_uri('/v1/send/push'))
        .with(headers: request_headers, body: req.message)
        .to_return(status: 200, body: { delivery_id: 2 }.to_json, headers: {})

      expect(client.send_push(req)).to eq({ "delivery_id" => 2 })
    end
  end

  describe "#send_sms" do
    it "sends a POST request to the /api/send/sms path" do
      req = Customerio::SendSMSRequest.new(
        identifiers: {
          id: 'c1',
        },
        transactional_message_id: 1,
      )

      stub_request(:post, api_uri('/v1/send/sms'))
        .with(headers: request_headers, body: req.message)
        .to_return(status: 200, body: { delivery_id: 1 }.to_json, headers: {})

      expect(client.send_sms(req)).to eq({ "delivery_id" => 1 })
    end

    it "handles validation failures (400)" do
      req = Customerio::SendSMSRequest.new(
        identifiers: {
          id: 'c1',
        },
        transactional_message_id: 1,
      )

      err_json = { meta: { error: "example error" } }.to_json

      stub_request(:post, api_uri('/v1/send/sms'))
        .with(headers: request_headers, body: req.message)
        .to_return(status: 400, body: err_json, headers: {})

      expect { client.send_sms(req) }.to(
        raise_error(Customerio::InvalidResponse) { |error|
      expect(error.message).to eq("example error")
      expect(error.code).to eq("400")
        }
      )
    end

    it "handles other failures (5xx)" do
      req = Customerio::SendSMSRequest.new(
        identifiers: {
          id: 'c1',
        },
        transactional_message_id: 1,
      )

      stub_request(:post, api_uri('/v1/send/sms'))
        .with(headers: request_headers, body: req.message)
        .to_return(status: 500, body: "Server unavailable", headers: {})

      expect { client.send_sms(req) }.to(
        raise_error(Customerio::InvalidResponse) { |error|
      expect(error.message).to eq("Server unavailable")
      expect(error.code).to eq("500")
        }
      )
    end
  end

  describe "#send_whatsapp" do
    it "sends a POST request to the /api/send/whatsapp path" do
      req = Customerio::SendWhatsAppRequest.new(
        identifiers: {
          id: 'c1',
        },
        transactional_message_id: 1,
        to: '+15551234567',
        from: '+15559876543',
        tracked: true,
      )

      stub_request(:post, api_uri('/v1/send/whatsapp'))
        .with(headers: request_headers, body: req.message)
        .to_return(status: 200, body: { delivery_id: 1 }.to_json, headers: {})

      expect(client.send_whatsapp(req)).to eq({ "delivery_id" => 1 })
    end

    it "handles validation failures (400)" do
      req = Customerio::SendWhatsAppRequest.new(
        identifiers: {
          id: 'c1',
        },
        transactional_message_id: 1,
      )

      err_json = { meta: { error: "example error" } }.to_json

      stub_request(:post, api_uri('/v1/send/whatsapp'))
        .with(headers: request_headers, body: req.message)
        .to_return(status: 400, body: err_json, headers: {})

      expect { client.send_whatsapp(req) }.to(
        raise_error(Customerio::InvalidResponse) { |error|
      expect(error.message).to eq("example error")
      expect(error.code).to eq("400")
        }
      )
    end

    it "handles other failures (5xx)" do
      req = Customerio::SendWhatsAppRequest.new(
        identifiers: {
          id: 'c1',
        },
        transactional_message_id: 1,
      )

      stub_request(:post, api_uri('/v1/send/whatsapp'))
        .with(headers: request_headers, body: req.message)
        .to_return(status: 500, body: "Server unavailable", headers: {})

      expect { client.send_whatsapp(req) }.to(
        raise_error(Customerio::InvalidResponse) { |error|
      expect(error.message).to eq("Server unavailable")
      expect(error.code).to eq("500")
        }
      )
    end
  end

  describe "#send_inbox_message" do
    it "sends a POST request to the /api/send/inbox_message path" do
      req = Customerio::SendInboxMessageRequest.new(
        identifiers: {
          id: 'c1',
        },
        transactional_message_id: 1,
      )

      stub_request(:post, api_uri('/v1/send/inbox_message'))
        .with(headers: request_headers, body: req.message)
        .to_return(status: 200, body: { delivery_id: 1 }.to_json, headers: {})

      expect(client.send_inbox_message(req)).to eq({ "delivery_id" => 1 })
    end

    it "handles validation failures (400)" do
      req = Customerio::SendInboxMessageRequest.new(
        identifiers: {
          id: 'c1',
        },
        transactional_message_id: 1,
      )

      err_json = { meta: { error: "example error" } }.to_json

      stub_request(:post, api_uri('/v1/send/inbox_message'))
        .with(headers: request_headers, body: req.message)
        .to_return(status: 400, body: err_json, headers: {})

      expect { client.send_inbox_message(req) }.to(
        raise_error(Customerio::InvalidResponse) { |error|
      expect(error.message).to eq("example error")
      expect(error.code).to eq("400")
        }
      )
    end

    it "handles other failures (5xx)" do
      req = Customerio::SendInboxMessageRequest.new(
        identifiers: {
          id: 'c1',
        },
        transactional_message_id: 1,
      )

      stub_request(:post, api_uri('/v1/send/inbox_message'))
        .with(headers: request_headers, body: req.message)
        .to_return(status: 500, body: "Server unavailable", headers: {})

      expect { client.send_inbox_message(req) }.to(
        raise_error(Customerio::InvalidResponse) { |error|
      expect(error.message).to eq("Server unavailable")
      expect(error.code).to eq("500")
        }
      )
    end
  end

  describe "#send_in_app" do
    it "sends a POST request to the /api/send/in_app path" do
      req = Customerio::SendInAppRequest.new(
        identifiers: {
          id: 'c1',
        },
        transactional_message_id: 1,
      )

      stub_request(:post, api_uri('/v1/send/in_app'))
        .with(headers: request_headers, body: req.message)
        .to_return(status: 200, body: { delivery_id: 1 }.to_json, headers: {})

      expect(client.send_in_app(req)).to eq({ "delivery_id" => 1 })
    end

    it "handles validation failures (400)" do
      req = Customerio::SendInAppRequest.new(
        identifiers: {
          id: 'c1',
        },
        transactional_message_id: 1,
      )

      err_json = { meta: { error: "example error" } }.to_json

      stub_request(:post, api_uri('/v1/send/in_app'))
        .with(headers: request_headers, body: req.message)
        .to_return(status: 400, body: err_json, headers: {})

      expect { client.send_in_app(req) }.to(
        raise_error(Customerio::InvalidResponse) { |error|
      expect(error.message).to eq("example error")
      expect(error.code).to eq("400")
        }
      )
    end

    it "handles other failures (5xx)" do
      req = Customerio::SendInAppRequest.new(
        identifiers: {
          id: 'c1',
        },
        transactional_message_id: 1,
      )

      stub_request(:post, api_uri('/v1/send/in_app'))
        .with(headers: request_headers, body: req.message)
        .to_return(status: 500, body: "Server unavailable", headers: {})

      expect { client.send_in_app(req) }.to(
        raise_error(Customerio::InvalidResponse) { |error|
      expect(error.message).to eq("Server unavailable")
      expect(error.code).to eq("500")
        }
      )
    end
  end

  describe "#trigger_broadcast" do
    it "sends a POST request to the broadcast triggers path" do
      req = Customerio::TriggerBroadcastRequest.new(
        broadcast_id: 12,
        data: { headline: "Test" },
        recipients: { segment: { id: 7 } },
      )

      stub_request(:post, api_uri('/v1/campaigns/12/triggers'))
        .with(headers: request_headers, body: req.message)
        .to_return(status: 200, body: { trigger_id: "abc123" }.to_json, headers: {})

      expect(client.trigger_broadcast(req)).to eq({ "trigger_id" => "abc123" })
    end

    it "sends with email list audience" do
      req = Customerio::TriggerBroadcastRequest.new(
        broadcast_id: 12,
        emails: ["a@example.com", "b@example.com"],
        email_add_duplicates: false,
        email_ignore_missing: true,
      )

      stub_request(:post, api_uri('/v1/campaigns/12/triggers'))
        .with(headers: request_headers, body: req.message)
        .to_return(status: 200, body: { trigger_id: "abc123" }.to_json, headers: {})

      expect(client.trigger_broadcast(req)).to eq({ "trigger_id" => "abc123" })
    end

    it "sends with id list audience" do
      req = Customerio::TriggerBroadcastRequest.new(
        broadcast_id: 12,
        ids: [1, 2, 3],
        id_ignore_missing: true,
      )

      stub_request(:post, api_uri('/v1/campaigns/12/triggers'))
        .with(headers: request_headers, body: req.message)
        .to_return(status: 200, body: { trigger_id: "abc123" }.to_json, headers: {})

      expect(client.trigger_broadcast(req)).to eq({ "trigger_id" => "abc123" })
    end

    it "sends with data_file_url audience" do
      req = Customerio::TriggerBroadcastRequest.new(
        broadcast_id: 12,
        data_file_url: "https://example.com/data.json",
      )

      stub_request(:post, api_uri('/v1/campaigns/12/triggers'))
        .with(headers: request_headers, body: req.message)
        .to_return(status: 200, body: { trigger_id: "abc123" }.to_json, headers: {})

      expect(client.trigger_broadcast(req)).to eq({ "trigger_id" => "abc123" })
    end

    it "sends scheduled_at, expires_after and rate_limit at the top level" do
      req = Customerio::TriggerBroadcastRequest.new(
        broadcast_id: 12,
        data: { headline: "Test" },
        recipients: { segment: { id: 7 } },
        scheduled_at: 1796128200,
        expires_after: 3600,
        rate_limit: { rate: 1000, period: "hour", spread: false },
      )

      body = {
        data: { headline: "Test" },
        recipients: { segment: { id: 7 } },
        scheduled_at: 1796128200,
        expires_after: 3600,
        rate_limit: { rate: 1000, period: "hour", spread: false },
      }

      stub_request(:post, api_uri('/v1/campaigns/12/triggers'))
        .with(headers: request_headers, body: body.to_json)
        .to_return(status: 200, body: { trigger_id: "abc123" }.to_json, headers: {})

      expect(client.trigger_broadcast(req)).to eq({ "trigger_id" => "abc123" })
    end

    it "sends a rate_limit without spread, and zero schedule and expiry, as given" do
      req = Customerio::TriggerBroadcastRequest.new(
        broadcast_id: 12,
        ids: [1, 2],
        scheduled_at: 0,
        expires_after: 0,
        rate_limit: { rate: 50, period: "minute" },
      )

      body = { ids: [1, 2], scheduled_at: 0, expires_after: 0, rate_limit: { rate: 50, period: "minute" } }

      stub_request(:post, api_uri('/v1/campaigns/12/triggers'))
        .with(headers: request_headers, body: body.to_json)
        .to_return(status: 200, body: { trigger_id: "abc123" }.to_json, headers: {})

      expect(client.trigger_broadcast(req)).to eq({ "trigger_id" => "abc123" })
    end

    it "sends a device_attribute filter next to an ids audience" do
      filter = { device_attribute: { field: "id", operator: "exists" } }

      req = Customerio::TriggerBroadcastRequest.new(
        broadcast_id: 12,
        ids: %w[a b],
        id_ignore_missing: true,
        filter: filter,
      )

      body = { ids: %w[a b], id_ignore_missing: true, filter: filter }

      stub_request(:post, api_uri('/v1/campaigns/12/triggers'))
        .with(headers: request_headers, body: body.to_json)
        .to_return(status: 200, body: { trigger_id: "abc123" }.to_json, headers: {})

      expect(client.trigger_broadcast(req)).to eq({ "trigger_id" => "abc123" })
    end

    it "sends a nested and, or and not filter with an emails audience and a schedule" do
      filter = {
        and: [
          { attribute: { field: "plan", operator: "eq", value: "pro" } },
          {
            or: [
              { segment: { id: 3 } },
              { device_attribute: { field: "platform", operator: "eq", value: "ios" } },
            ],
          },
          { not: { device_attribute: { field: "id", operator: "exists", inverse: true } } },
        ],
      }

      req = Customerio::TriggerBroadcastRequest.new(
        broadcast_id: 12,
        emails: ["a@example.com"],
        filter: filter,
        scheduled_at: 1796128200,
      )

      body = { emails: ["a@example.com"], filter: filter, scheduled_at: 1796128200 }

      stub_request(:post, api_uri('/v1/campaigns/12/triggers'))
        .with(headers: request_headers, body: body.to_json)
        .to_return(status: 200, body: { trigger_id: "abc123" }.to_json, headers: {})

      expect(client.trigger_broadcast(req)).to eq({ "trigger_id" => "abc123" })
    end

    it "sends a phones audience at the top level" do
      req = Customerio::TriggerBroadcastRequest.new(
        broadcast_id: 12,
        data: { headline: "Test" },
        phones: ["+12065550101", "+14155550102"],
      )

      body = { data: { headline: "Test" }, phones: ["+12065550101", "+14155550102"] }

      stub_request(:post, api_uri('/v1/campaigns/12/triggers'))
        .with(headers: request_headers, body: body.to_json)
        .to_return(status: 200, body: { trigger_id: "abc123" }.to_json, headers: {})

      expect(client.trigger_broadcast(req)).to eq({ "trigger_id" => "abc123" })
    end

    it "sends phone_ignore_missing with a phones audience" do
      req = Customerio::TriggerBroadcastRequest.new(
        broadcast_id: 12,
        phones: ["+12065550101"],
        phone_ignore_missing: true,
      )

      body = { phones: ["+12065550101"], phone_ignore_missing: true }

      stub_request(:post, api_uri('/v1/campaigns/12/triggers'))
        .with(headers: request_headers, body: body.to_json)
        .to_return(status: 200, body: { trigger_id: "abc123" }.to_json, headers: {})

      expect(client.trigger_broadcast(req)).to eq({ "trigger_id" => "abc123" })
    end

    it "sends phone_add_duplicates with a phones audience, a filter and a schedule" do
      filter = { segment: { id: 3 } }

      req = Customerio::TriggerBroadcastRequest.new(
        broadcast_id: 12,
        phones: ["(206) 555-0101"],
        phone_add_duplicates: false,
        filter: filter,
        scheduled_at: 1796128200,
      )

      body = { phones: ["(206) 555-0101"], phone_add_duplicates: false, filter: filter, scheduled_at: 1796128200 }

      stub_request(:post, api_uri('/v1/campaigns/12/triggers'))
        .with(headers: request_headers, body: body.to_json)
        .to_return(status: 200, body: { trigger_id: "abc123" }.to_json, headers: {})

      expect(client.trigger_broadcast(req)).to eq({ "trigger_id" => "abc123" })
    end

    it "leaves the phone flags out when they are not given" do
      req = Customerio::TriggerBroadcastRequest.new(broadcast_id: 12, phones: ["+12065550101"])

      expect(req.message).to eq({ phones: ["+12065550101"] })
      expect(req.message.to_json).to eq('{"phones":["+12065550101"]}')
    end

    it "sends the phone flags with a per_user_data audience" do
      per_user_data = [
        { phone: "+12065550101", data: { voucher_code: "FAST50" } },
        { email: "a@example.com", data: { voucher_code: "cYm6XJ" } },
      ]

      req = Customerio::TriggerBroadcastRequest.new(
        broadcast_id: 12,
        per_user_data: per_user_data,
        phone_ignore_missing: true,
        phone_add_duplicates: true,
      )

      body = { per_user_data: per_user_data, phone_ignore_missing: true, phone_add_duplicates: true }

      stub_request(:post, api_uri('/v1/campaigns/12/triggers'))
        .with(headers: request_headers, body: body.to_json)
        .to_return(status: 200, body: { trigger_id: "abc123" }.to_json, headers: {})

      expect(client.trigger_broadcast(req)).to eq({ "trigger_id" => "abc123" })
    end

    it "sends the phone flags with a data_file_url audience" do
      req = Customerio::TriggerBroadcastRequest.new(
        broadcast_id: 12,
        data_file_url: "https://example.com/data.json",
        phone_add_duplicates: true,
        phone_ignore_missing: false,
      )

      body = { data_file_url: "https://example.com/data.json", phone_add_duplicates: true, phone_ignore_missing: false }

      stub_request(:post, api_uri('/v1/campaigns/12/triggers'))
        .with(headers: request_headers, body: body.to_json)
        .to_return(status: 200, body: { trigger_id: "abc123" }.to_json, headers: {})

      expect(client.trigger_broadcast(req)).to eq({ "trigger_id" => "abc123" })
    end

    it "raises an error when phones is given with another audience field" do
      expect {
        Customerio::TriggerBroadcastRequest.new(
          broadcast_id: 12,
          phones: ["+12065550101"],
          emails: ["a@example.com"],
        )
      }.to raise_error(ArgumentError, /only one of .*phones/)
    end

    it "serializes the existing request shapes to the same JSON as before" do
      shapes = [
        [{ broadcast_id: 12 }, "{}"],
        [
          { broadcast_id: 12, data: { headline: "Test" }, recipients: { segment: { id: 7 } }, unknown: 1 },
          '{"data":{"headline":"Test"},"recipients":{"segment":{"id":7}}}',
        ],
        [
          { broadcast_id: 12, emails: ["a@example.com"], email_add_duplicates: false, email_ignore_missing: true },
          '{"emails":["a@example.com"],"email_add_duplicates":false,"email_ignore_missing":true}',
        ],
        [
          { broadcast_id: 12, ids: [1, 2], id_ignore_missing: true, filter: { segment: { id: 3 } } },
          '{"ids":[1,2],"id_ignore_missing":true,"filter":{"segment":{"id":3}}}',
        ],
        [
          { broadcast_id: 12, per_user_data: [{ id: "a", data: {} }], scheduled_at: 1796128200, "phones" => ["1"] },
          '{"per_user_data":[{"id":"a","data":{}}],"scheduled_at":1796128200}',
        ],
        [
          { broadcast_id: 12, data_file_url: "https://example.com/data.json", rate_limit: { rate: 5, period: "day" } },
          '{"data_file_url":"https://example.com/data.json","rate_limit":{"rate":5,"period":"day"}}',
        ],
      ]

      shapes.each do |opts, json|
        expect(Customerio::TriggerBroadcastRequest.new(opts).message.to_json).to eq(json)
      end
    end

    it "builds the same message as before when none of the new fields are given" do
      shapes = [
        [{ broadcast_id: 12 }, {}],
        [
          { broadcast_id: 12, data: { headline: "Test" }, recipients: { segment: { id: 7 } }, unknown: 1 },
          { data: { headline: "Test" }, recipients: { segment: { id: 7 } } },
        ],
        [
          { broadcast_id: 12, emails: ["a@example.com"], email_add_duplicates: false, email_ignore_missing: true },
          { emails: ["a@example.com"], email_add_duplicates: false, email_ignore_missing: true },
        ],
        [
          { broadcast_id: 12, per_user_data: [{ id: "a", data: {} }], "scheduled_at" => 1796128200 },
          { per_user_data: [{ id: "a", data: {} }] },
        ],
      ]

      shapes.each do |opts, message|
        expect(Customerio::TriggerBroadcastRequest.new(opts).message).to eq(message)
      end
    end

    it "raises an error when broadcast_id is missing" do
      expect {
        Customerio::TriggerBroadcastRequest.new(data: { headline: "Test" })
      }.to raise_error(ArgumentError, "broadcast_id is required")
    end

    it "raises an error when broadcast_id is not an integer" do
      expect {
        Customerio::TriggerBroadcastRequest.new(broadcast_id: "12")
      }.to raise_error(ArgumentError, "broadcast_id must be an integer")
    end

    it "raises an error when multiple audience fields are provided" do
      expect {
        Customerio::TriggerBroadcastRequest.new(
          broadcast_id: 12,
          emails: ["a@example.com"],
          ids: [1, 2],
        )
      }.to raise_error(ArgumentError, /only one of/)
    end

    it "raises an error when request is not a TriggerBroadcastRequest" do
      expect {
        client.trigger_broadcast("not a request")
      }.to raise_error(ArgumentError, /must be an instance of/)
    end

    it "handles validation failures (400)" do
      req = Customerio::TriggerBroadcastRequest.new(
        broadcast_id: 12,
        emails: ["a@example.com"],
      )

      err_json = { meta: { error: "example error" } }.to_json

      stub_request(:post, api_uri('/v1/campaigns/12/triggers'))
        .with(headers: request_headers, body: req.message)
        .to_return(status: 400, body: err_json, headers: {})

      expect { client.trigger_broadcast(req) }.to(
        raise_error(Customerio::InvalidResponse) { |error|
      expect(error.message).to eq("example error")
      expect(error.code).to eq("400")
        }
      )
    end

    it "handles other failures (5xx)" do
      req = Customerio::TriggerBroadcastRequest.new(
        broadcast_id: 12,
      )

      stub_request(:post, api_uri('/v1/campaigns/12/triggers'))
        .with(headers: request_headers, body: req.message)
        .to_return(status: 500, body: "Server unavailable", headers: {})

      expect { client.trigger_broadcast(req) }.to(
        raise_error(Customerio::InvalidResponse) { |error|
      expect(error.message).to eq("Server unavailable")
      expect(error.code).to eq("500")
        }
      )
    end
  end

  describe "#create_import" do
    let(:import_body) do
      {
        import: {
          id: "15",
          type: "device",
          state: "preparing",
          name: "Push tokens",
          description: "",
          identifier: "id",
          error: "",
          created_at: 1511315635,
          updated_at: 1511315635,
        },
      }
    end

    it "sends a POST request to the imports path" do
      req = Customerio::CreateImportRequest.new(
        name: "Push tokens",
        data_file_url: "https://example.com/devices.csv",
        type: "device",
        identifier: "id",
      )

      stub_request(:post, api_uri('/v1/imports'))
        .with(headers: request_headers, body: { import: req.message })
        .to_return(status: 200, body: import_body.to_json, headers: {})

      expect(client.create_import(req)).to eq(JSON.parse(import_body.to_json))
    end

    it "raises the API's error without sending when name is missing or empty" do
      [{}, { name: nil }, { name: "" }].each do |name|
        req = Customerio::CreateImportRequest.new(
          data_file_url: "https://example.com/devices.csv", type: "device", identifier: "id", **name,
        )

        expect {
          client.create_import(req)
        }.to raise_error(ArgumentError, "name must be a non-empty string")
      end

      expect(a_request(:any, api_uri('/v1/imports'))).not_to have_been_made
    end

    it "leaves a name that isn't a String to the API" do
      req = Customerio::CreateImportRequest.new(
        name: :push_tokens, data_file_url: "https://example.com/devices.csv", type: "device", identifier: "id",
      )
      stub = stub_request(:post, api_uri('/v1/imports'))
        .with(body: '{"import":{"name":"push_tokens","data_file_url":"https://example.com/devices.csv","type":"device","identifier":"id"}}')
        .to_return(status: 200, body: import_body.to_json, headers: {})

      client.create_import(req)

      expect(stub).to have_been_requested
    end

    it "sends an import with a name exactly as before" do
      req = Customerio::CreateImportRequest.new(
        name: "Push tokens",
        data_file_url: "https://example.com/devices.csv",
        type: "device",
        identifier: "id",
      )
      body = '{"import":{"name":"Push tokens","data_file_url":"https://example.com/devices.csv","type":"device","identifier":"id"}}'

      stub = stub_request(:post, api_uri('/v1/imports'))
        .with(headers: request_headers, body: body)
        .to_return(status: 200, body: import_body.to_json, headers: {})

      client.create_import(req)

      expect(stub).to have_been_requested
    end

    it "raises an error when data_file_url is missing" do
      expect {
        Customerio::CreateImportRequest.new(name: "Push tokens", type: "device", identifier: "id")
      }.to raise_error(ArgumentError, "data_file_url is required")

      expect {
        Customerio::CreateImportRequest.new(data_file_url: "", type: "device")
      }.to raise_error(ArgumentError, "data_file_url is required")
    end

    it "raises an error when type is missing" do
      expect {
        Customerio::CreateImportRequest.new(name: "Push tokens", data_file_url: "https://example.com/devices.csv")
      }.to raise_error(ArgumentError, "type is required")

      expect {
        Customerio::CreateImportRequest.new(data_file_url: "https://example.com/devices.csv", type: "")
      }.to raise_error(ArgumentError, "type is required")
    end

    it "drops unknown fields from the message" do
      req = Customerio::CreateImportRequest.new(
        name: "Push tokens",
        data_file_url: "https://example.com/devices.csv",
        type: "device",
        identifier: "email",
        description: "Tokens from the old provider",
        unknown_field: "ignored",
      )

      expect(req.message).to eq(
        name: "Push tokens",
        data_file_url: "https://example.com/devices.csv",
        type: "device",
        identifier: "email",
        description: "Tokens from the old provider",
      )
    end

    it "sends the geoset fields of a geoset import" do
      req = Customerio::CreateImportRequest.new(
        name: "Store geofences",
        data_file_url: "https://example.com/stores.geojson",
        type: "geoset",
        geoset_id: "12",
        geoset_mode: "replace",
      )

      expect(req.message).to eq(
        name: "Store geofences",
        data_file_url: "https://example.com/stores.geojson",
        type: "geoset",
        geoset_id: "12",
        geoset_mode: "replace",
      )

      stub_request(:post, api_uri('/v1/imports'))
        .with(
          headers: request_headers,
          body: {
            import: {
              name: "Store geofences",
              data_file_url: "https://example.com/stores.geojson",
              type: "geoset",
              geoset_id: "12",
              geoset_mode: "replace",
            },
          },
        )
        .to_return(status: 200, body: import_body.to_json, headers: {})

      expect(client.create_import(req)).to eq(JSON.parse(import_body.to_json))
    end

    it "leaves geoset_mode out when it isn't set" do
      req = Customerio::CreateImportRequest.new(
        data_file_url: "https://example.com/stores.csv",
        type: "geoset",
        geoset_id: "12",
      )

      expect(req.message).to eq(
        data_file_url: "https://example.com/stores.csv",
        type: "geoset",
        geoset_id: "12",
      )
    end

    it "raises an error when request is not a CreateImportRequest" do
      expect {
        client.create_import("not a request")
      }.to raise_error(ArgumentError, /must be an instance of/)
    end

    it "handles bad requests (400) with the errors shape" do
      req = Customerio::CreateImportRequest.new(
        name: "Push tokens",
        data_file_url: "https://example.com/people.csv",
        type: "people",
        identifier: "id",
        people_to_process: "all",
        data_to_process: "all",
      )

      err_json = { errors: [{ detail: "example error", status: "400" }] }.to_json

      stub_request(:post, api_uri('/v1/imports'))
        .with(headers: request_headers, body: { import: req.message })
        .to_return(status: 400, body: err_json, headers: {})

      expect { client.create_import(req) }.to(
        raise_error(Customerio::InvalidResponse) { |error|
          expect(error.message).to eq("example error")
          expect(error.code).to eq("400")
        }
      )
    end

    it "keeps the raw body of a bad request (400) with an unknown shape" do
      req = Customerio::CreateImportRequest.new(
        name: "People",
        data_file_url: "https://example.com/people.csv",
        type: "people",
      )

      err_json = { message: "example error" }.to_json

      stub_request(:post, api_uri('/v1/imports'))
        .with(headers: request_headers, body: { import: req.message })
        .to_return(status: 400, body: err_json, headers: {})

      expect { client.create_import(req) }.to(
        raise_error(Customerio::InvalidResponse) { |error|
          expect(error.message).to eq(err_json)
          expect(error.code).to eq("400")
        }
      )
    end

    it "keeps the raw body of a bad request (400) that is not a JSON object with a known shape" do
      req = Customerio::CreateImportRequest.new(
        name: "People",
        data_file_url: "https://example.com/people.csv",
        type: "people",
      )

      ["Bad Request", "<html>Bad Request</html>", '["example error"]', '"example error"',
       '{"errors":["example error"]}', '{"meta":"example error"}'].each do |body|
        stub_request(:post, api_uri('/v1/imports'))
          .with(headers: request_headers, body: { import: req.message })
          .to_return(status: 400, body: body, headers: {})

        expect { client.create_import(req) }.to(
          raise_error(Customerio::InvalidResponse) { |error|
            expect(error.message).to eq(body)
            expect(error.code).to eq("400")
          }
        )
      end
    end

    it "handles validation failures (422)" do
      req = Customerio::CreateImportRequest.new(
        name: "Push tokens",
        data_file_url: "https://example.com/devices.csv",
        type: "device",
        identifier: "id",
        people_to_process: "all",
      )

      err_json = {
        errors: [
          {
            detail: "example error",
            source: { pointer: "/example" },
            status: "422",
          },
        ],
      }.to_json

      stub_request(:post, api_uri('/v1/imports'))
        .with(headers: request_headers, body: { import: req.message })
        .to_return(status: 422, body: err_json, headers: {})

      expect { client.create_import(req) }.to(
        raise_error(Customerio::InvalidResponse) { |error|
          expect(error.message).to eq(err_json)
          expect(error.code).to eq("422")
        }
      )
    end
  end

  describe "#get_import" do
    def get_request_headers
      { 'Authorization': "Bearer #{app_key}", 'User-Agent': 'Customer.io Ruby Client/' + Customerio::VERSION }
    end

    let(:import_body) do
      {
        import: {
          id: "15",
          type: "device",
          state: "imported",
          name: "Push tokens",
          description: "",
          identifier: "id",
          rows_to_import: 3,
          rows_imported: 2,
          error: "",
          error_download_url: "https://example.com/errors.csv",
          created_at: 1511315635,
          updated_at: 1511315700,
        },
      }
    end

    it "sends a GET request to the import path" do
      stub = stub_request(:get, api_uri('/v1/imports/15'))
        .with(headers: get_request_headers)
        .to_return(status: 200, body: import_body.to_json, headers: {})

      expect(client.get_import(15)).to eq(JSON.parse(import_body.to_json))
      expect(client.get_import("15")).to eq(JSON.parse(import_body.to_json))
      expect(stub).to have_been_requested.twice
    end

    it "sends no body and no Content-Type" do
      stub_request(:get, api_uri('/v1/imports/15'))
        .to_return(status: 200, body: import_body.to_json, headers: {})

      client.get_import(15)

      expect(
        a_request(:get, api_uri('/v1/imports/15')).with { |request|
          request.body.nil? && !request.headers.key?("Content-Type")
        }
      ).to have_been_made
    end

    it "raises an error when the import id is not a whole number" do
      [nil, "", "abc", "15/../1", "1.5", 1.5, -15, "15\n"].each do |import_id|
        expect {
          client.get_import(import_id)
        }.to raise_error(ArgumentError, "import_id must be a whole number")
      end
    end

    it "handles failures (404)" do
      stub_request(:get, api_uri('/v1/imports/15'))
        .with(headers: get_request_headers)
        .to_return(status: 404, body: "not found", headers: {})

      expect { client.get_import(15) }.to(
        raise_error(Customerio::InvalidResponse) { |error|
          expect(error.message).to eq("not found")
          expect(error.code).to eq("404")
        }
      )
    end
  end

  describe "optional send fields" do
    it "sends auto_create on an email" do
      req = Customerio::SendEmailRequest.new(
        to: "person@example.com",
        identifiers: { id: "c1" },
        transactional_message_id: "welcome",
        auto_create: true,
      )

      expect(req.message[:auto_create]).to eq(true)

      stub_request(:post, api_uri('/v1/send/email'))
        .with(headers: request_headers, body: req.message)
        .to_return(status: 200, body: { delivery_id: 1 }.to_json, headers: {})

      expect(client.send_email(req)).to eq({ "delivery_id" => 1 })
    end

    it "sends auto_create and custom_payload on a push" do
      custom_payload = {
        ios: { apns: { aps: { sound: "default" } } },
        android: { message: { data: { key: "value" } } },
      }

      req = Customerio::SendPushRequest.new(
        identifiers: { id: "c1" },
        transactional_message_id: "welcome",
        custom_payload: custom_payload,
        auto_create: true,
      )

      expect(req.message).to include(custom_payload: custom_payload, auto_create: true)

      stub_request(:post, api_uri('/v1/send/push'))
        .with(headers: request_headers, body: req.message)
        .to_return(status: 200, body: { delivery_id: 1 }.to_json, headers: {})

      expect(client.send_push(req)).to eq({ "delivery_id" => 1 })
    end

    it "sends auto_create on an SMS" do
      req = Customerio::SendSMSRequest.new(
        identifiers: { id: "c1" },
        transactional_message_id: "welcome",
        auto_create: true,
      )

      expect(req.message[:auto_create]).to eq(true)

      stub_request(:post, api_uri('/v1/send/sms'))
        .with(headers: request_headers, body: req.message)
        .to_return(status: 200, body: { delivery_id: 1 }.to_json, headers: {})

      expect(client.send_sms(req)).to eq({ "delivery_id" => 1 })
    end

    it "sends to and auto_create on an inbox message" do
      req = Customerio::SendInboxMessageRequest.new(
        identifiers: { id: "c1" },
        transactional_message_id: "order_shipped",
        to: "c1",
        auto_create: false,
      )

      expect(req.message).to include(to: "c1", auto_create: false)

      stub_request(:post, api_uri('/v1/send/inbox_message'))
        .with(headers: request_headers, body: req.message)
        .to_return(status: 200, body: { delivery_id: 1 }.to_json, headers: {})

      expect(client.send_inbox_message(req)).to eq({ "delivery_id" => 1 })
    end

    it "sends auto_create on an in-app message" do
      req = Customerio::SendInAppRequest.new(
        identifiers: { id: "c1" },
        transactional_message_id: "order_confirmation",
        auto_create: true,
      )

      expect(req.message[:auto_create]).to eq(true)

      stub_request(:post, api_uri('/v1/send/in_app'))
        .with(headers: request_headers, body: req.message)
        .to_return(status: 200, body: { delivery_id: 1 }.to_json, headers: {})

      expect(client.send_in_app(req)).to eq({ "delivery_id" => 1 })
    end
  end

  describe "required send fields" do
    [
      [Customerio::SendPushRequest, :send_push, '/v1/send/push', '{"identifiers":{"id":"c1"},"transactional_message_id":1}'],
      [Customerio::SendSMSRequest, :send_sms, '/v1/send/sms', '{"identifiers":{"id":"c1"},"transactional_message_id":1,"attachments":{}}'],
      [Customerio::SendWhatsAppRequest, :send_whatsapp, '/v1/send/whatsapp', '{"identifiers":{"id":"c1"},"transactional_message_id":1,"attachments":{}}'],
      [Customerio::SendInboxMessageRequest, :send_inbox_message, '/v1/send/inbox_message', '{"identifiers":{"id":"c1"},"transactional_message_id":1}'],
      [Customerio::SendInAppRequest, :send_in_app, '/v1/send/in_app', '{"identifiers":{"id":"c1"},"transactional_message_id":1}'],
    ].each do |request_class, method, path, valid_body|
      context "##{method}" do
        it "raises the API's error without sending when transactional_message_id is missing" do
          [{ identifiers: { id: "c1" } }, { identifiers: { id: "c1" }, transactional_message_id: nil }].each do |opts|
            expect {
              client.public_send(method, request_class.new(opts))
            }.to raise_error(ArgumentError, 'Missing required field: "transactional_message_id"')
          end

          expect(a_request(:any, api_uri(path))).not_to have_been_made
        end

        it "raises the API's error without sending when identifiers is missing" do
          [{ transactional_message_id: 1 }, { identifiers: nil, transactional_message_id: 1 }].each do |opts|
            expect {
              client.public_send(method, request_class.new(opts))
            }.to raise_error(ArgumentError, 'Missing required field: "identifiers".')
          end

          expect(a_request(:any, api_uri(path))).not_to have_been_made
        end

        it "sends a request with both fields exactly as before" do
          stub = stub_request(:post, api_uri(path))
            .with(headers: request_headers, body: valid_body)
            .to_return(status: 200, body: { delivery_id: 1 }.to_json, headers: {})

          req = request_class.new(identifiers: { id: "c1" }, transactional_message_id: 1)

          expect(client.public_send(method, req)).to eq({ "delivery_id" => 1 })
          expect(stub).to have_been_requested
        end
      end
    end
  end

  context "transactional messages" do
    def get_request_headers
      { 'Authorization': "Bearer #{app_key}", 'User-Agent': 'Customer.io Ruby Client/' + Customerio::VERSION }
    end

    let(:message_body) do
      {
        message: {
          id: 2,
          name: "password reset",
          description: "",
          send_to_unsubscribed: true,
          link_tracking: true,
          open_tracking: true,
          hide_message_body: false,
          queue_drafts: false,
          created_at: 1552341937,
          updated_at: 1552341937,
        },
      }
    end

    let(:content_body) do
      {
        content: {
          id: 139,
          name: "password reset",
          body: "<p>Hi</p>",
          language: "fr",
          type: "email",
          subject: "Bonjour",
        },
      }
    end

    describe "#list_transactional_messages" do
      it "sends a GET request to the transactional path" do
        body = { messages: [message_body[:message]] }

        stub_request(:get, api_uri('/v1/transactional'))
          .with(headers: get_request_headers)
          .to_return(status: 200, body: body.to_json, headers: {})

        expect(client.list_transactional_messages).to eq(JSON.parse(body.to_json))
      end

      it "sends no body and no Content-Type" do
        stub_request(:get, api_uri('/v1/transactional'))
          .to_return(status: 200, body: { messages: [] }.to_json, headers: {})

        client.list_transactional_messages

        expect(
          a_request(:get, api_uri('/v1/transactional')).with { |request|
            request.body.nil? && !request.headers.key?("Content-Type")
          }
        ).to have_been_made
      end

      it "handles other failures (5xx)" do
        stub_request(:get, api_uri('/v1/transactional'))
          .to_return(status: 500, body: "Server unavailable", headers: {})

        expect { client.list_transactional_messages }.to(
          raise_error(Customerio::InvalidResponse) { |error|
            expect(error.message).to eq("Server unavailable")
            expect(error.code).to eq("500")
          }
        )
      end
    end

    describe "#get_transactional_message" do
      it "sends a GET request to the transactional message path" do
        stub = stub_request(:get, api_uri('/v1/transactional/2'))
          .with(headers: get_request_headers)
          .to_return(status: 200, body: message_body.to_json, headers: {})

        expect(client.get_transactional_message(2)).to eq(JSON.parse(message_body.to_json))
        expect(client.get_transactional_message("2")).to eq(JSON.parse(message_body.to_json))
        expect(stub).to have_been_requested.twice
      end

      it "raises an error when the transactional id is not a whole number" do
        [nil, "", "abc", "2/../1", "1.5", 1.5, -2, "2\n", "welcome"].each do |transactional_id|
          expect {
            client.get_transactional_message(transactional_id)
          }.to raise_error(ArgumentError, "transactional_id must be a whole number")
        end
      end

      it "handles failures (404)" do
        stub_request(:get, api_uri('/v1/transactional/2'))
          .to_return(status: 404, body: "not found", headers: {})

        expect { client.get_transactional_message(2) }.to(
          raise_error(Customerio::InvalidResponse) { |error|
            expect(error.message).to eq("not found")
            expect(error.code).to eq("404")
          }
        )
      end
    end

    describe "#get_transactional_message_contents" do
      it "sends a GET request to the contents path" do
        body = { contents: [content_body[:content]] }

        stub_request(:get, api_uri('/v1/transactional/2/contents'))
          .with(headers: get_request_headers)
          .to_return(status: 200, body: body.to_json, headers: {})

        expect(client.get_transactional_message_contents(2)).to eq(JSON.parse(body.to_json))
      end

      it "raises an error when the transactional id is not a whole number" do
        expect {
          client.get_transactional_message_contents("abc")
        }.to raise_error(ArgumentError, "transactional_id must be a whole number")
      end
    end

    describe "#get_transactional_message_content" do
      it "sends a GET request to the content path" do
        stub_request(:get, api_uri('/v1/transactional/2/contents/139'))
          .with(headers: get_request_headers)
          .to_return(status: 200, body: content_body.to_json, headers: {})

        expect(client.get_transactional_message_content(2, "139")).to eq(JSON.parse(content_body.to_json))
      end

      it "raises an error when an id is not a whole number" do
        expect {
          client.get_transactional_message_content("abc", 139)
        }.to raise_error(ArgumentError, "transactional_id must be a whole number")

        expect {
          client.get_transactional_message_content(2, nil)
        }.to raise_error(ArgumentError, "content_id must be a whole number")
      end

      it "handles bad requests (400) with the meta shape" do
        err_json = { meta: { error: "example error" } }.to_json

        stub_request(:get, api_uri('/v1/transactional/2/contents/139'))
          .to_return(status: 400, body: err_json, headers: {})

        expect { client.get_transactional_message_content(2, 139) }.to(
          raise_error(Customerio::InvalidResponse) { |error|
            expect(error.message).to eq("example error")
            expect(error.code).to eq("400")
          }
        )
      end
    end

    describe "#get_transactional_message_language" do
      it "sends a GET request to the language path" do
        body = content_body

        stub_request(:get, api_uri('/v1/transactional/2/language/fr'))
          .with(headers: get_request_headers)
          .to_return(status: 200, body: body.to_json, headers: {})

        expect(client.get_transactional_message_language(2, "fr")).to eq(JSON.parse(body.to_json))
      end

      it "escapes the language" do
        stub = stub_request(:get, api_uri('/v1/transactional/2/language/x%2F..%3Fa%20b'))
          .to_return(status: 200, body: content_body.to_json, headers: {})

        client.get_transactional_message_language(2, "x/..?a b")

        expect(stub).to have_been_requested
      end

      it "asks for the default language when the language is empty" do
        stub = stub_request(:get, api_uri('/v1/transactional/2/language/'))
          .to_return(status: 200, body: content_body.to_json, headers: {})

        client.get_transactional_message_language(2, "")

        expect(stub).to have_been_requested
      end

      it "raises an error when the language is not a string" do
        [nil, :fr, 1].each do |language|
          expect {
            client.get_transactional_message_language(2, language)
          }.to raise_error(ArgumentError, "language must be a string")
        end
      end
    end

    describe "#get_transactional_message_deliveries" do
      let(:deliveries_body) { { messages: [{ id: "abc", type: "email" }], next: "def" } }

      it "sends a GET request to the messages path" do
        stub_request(:get, api_uri('/v1/transactional/2/messages'))
          .with(headers: get_request_headers)
          .to_return(status: 200, body: deliveries_body.to_json, headers: {})

        expect(client.get_transactional_message_deliveries(2)).to eq(JSON.parse(deliveries_body.to_json))
      end

      it "sends the filters it knows as a query string" do
        stub = stub_request(:get, api_uri('/v1/transactional/2/messages'))
          .with(query: {
            start: "abc", limit: "10", metric: "delivered",
            start_ts: "1700000000", end_ts: "1700086400", get_tracked_responses: "false",
          })
          .to_return(status: 200, body: deliveries_body.to_json, headers: {})

        client.get_transactional_message_deliveries(
          2,
          start: "abc", limit: 10, metric: "delivered", state: "sent",
          start_ts: 1700000000, end_ts: 1700086400, get_tracked_responses: false,
          type: "email", campaign_id: nil,
        )

        expect(stub).to have_been_requested
      end

      it "leaves out options that are nil" do
        stub = stub_request(:get, api_uri('/v1/transactional/2/messages?limit=5'))
          .to_return(status: 200, body: deliveries_body.to_json, headers: {})

        client.get_transactional_message_deliveries(2, limit: 5, start: nil)

        expect(stub).to have_been_requested
      end

      it "raises an error when options is not a hash" do
        expect {
          client.get_transactional_message_deliveries(2, "limit=5")
        }.to raise_error(ArgumentError, "options must be a hash")
      end
    end

    describe "#get_transactional_message_metrics" do
      let(:metrics_body) { { metric: { series: { sent: [1, 2], delivered: [1, 2] } } } }

      it "sends a GET request to the metrics path" do
        stub_request(:get, api_uri('/v1/transactional/2/metrics'))
          .with(headers: get_request_headers)
          .to_return(status: 200, body: metrics_body.to_json, headers: {})

        expect(client.get_transactional_message_metrics(2)).to eq(JSON.parse(metrics_body.to_json))
      end

      it "sends period and steps as a query string" do
        stub = stub_request(:get, api_uri('/v1/transactional/2/metrics'))
          .with(query: { period: "weeks", steps: "4" })
          .to_return(status: 200, body: metrics_body.to_json, headers: {})

        client.get_transactional_message_metrics(2, period: "weeks", steps: 4, unique: true)

        expect(stub).to have_been_requested
      end

      it "raises an error when the transactional id is not a whole number" do
        expect {
          client.get_transactional_message_metrics("abc")
        }.to raise_error(ArgumentError, "transactional_id must be a whole number")
      end
    end

    describe "#get_transactional_message_link_metrics" do
      let(:links_body) { { links: [{ link: { id: 1, href: "https://example.com" }, metric: { series: { clicked: [1] } } }] } }

      it "sends a GET request to the link metrics path" do
        stub_request(:get, api_uri('/v1/transactional/2/metrics/links'))
          .with(headers: get_request_headers)
          .to_return(status: 200, body: links_body.to_json, headers: {})

        expect(client.get_transactional_message_link_metrics(2)).to eq(JSON.parse(links_body.to_json))
      end

      it "sends period, steps and unique as a query string" do
        stub = stub_request(:get, api_uri('/v1/transactional/2/metrics/links'))
          .with(query: { period: "days", steps: "7", unique: "true" })
          .to_return(status: 200, body: links_body.to_json, headers: {})

        client.get_transactional_message_link_metrics(2, period: "days", steps: 7, unique: true)

        expect(stub).to have_been_requested
      end
    end

    describe "#update_transactional_message_content" do
      let(:data) { { body: "<p>Hello</p>", subject: "Hello" } }

      it "sends a PUT request with the data to the content path" do
        body = { content: [content_body[:content]] }

        stub_request(:put, api_uri('/v1/transactional/2/content/139'))
          .with(headers: request_headers, body: data)
          .to_return(status: 200, body: body.to_json, headers: {})

        expect(client.update_transactional_message_content(2, 139, data)).to eq(JSON.parse(body.to_json))
      end

      it "raises an error when an id is not a whole number" do
        expect {
          client.update_transactional_message_content("abc", 139, data)
        }.to raise_error(ArgumentError, "transactional_id must be a whole number")

        expect {
          client.update_transactional_message_content(2, "", data)
        }.to raise_error(ArgumentError, "content_id must be a whole number")
      end

      it "raises an error when data is not a hash" do
        [nil, "body", []].each do |bad|
          expect {
            client.update_transactional_message_content(2, 139, bad)
          }.to raise_error(ArgumentError, "data must be a hash")
        end
      end

      it "handles bad requests (400) with the meta shape" do
        err_json = { meta: { error: "example error" } }.to_json

        stub_request(:put, api_uri('/v1/transactional/2/content/139'))
          .with(body: data)
          .to_return(status: 400, body: err_json, headers: {})

        expect { client.update_transactional_message_content(2, 139, data) }.to(
          raise_error(Customerio::InvalidResponse) { |error|
            expect(error.message).to eq("example error")
            expect(error.code).to eq("400")
          }
        )
      end
    end

    describe "#update_transactional_message_language" do
      let(:data) { { body: "<p>Bonjour</p>", subject: "Bonjour" } }

      it "sends a PUT request with the data to the language path" do
        body = { content: [content_body[:content]] }

        stub_request(:put, api_uri('/v1/transactional/2/language/fr'))
          .with(headers: request_headers, body: data)
          .to_return(status: 200, body: body.to_json, headers: {})

        expect(client.update_transactional_message_language(2, "fr", data)).to eq(JSON.parse(body.to_json))
      end

      it "raises an error when an argument is invalid" do
        expect {
          client.update_transactional_message_language("abc", "fr", data)
        }.to raise_error(ArgumentError, "transactional_id must be a whole number")

        expect {
          client.update_transactional_message_language(2, nil, data)
        }.to raise_error(ArgumentError, "language must be a string")

        expect {
          client.update_transactional_message_language(2, "fr", nil)
        }.to raise_error(ArgumentError, "data must be a hash")
      end
    end
  end

  context "broadcasts" do
    def get_request_headers
      { 'Authorization': "Bearer #{app_key}", 'User-Agent': 'Customer.io Ruby Client/' + Customerio::VERSION }
    end

    let(:broadcast_body) do
      {
        broadcast: {
          id: 2,
          deduplicate_id: "2:1520467200",
          name: "Weekly digest",
          type: "triggered_broadcast",
          created: 1520467200,
          updated: 1520467200,
          active: true,
          state: "running",
          actions: [{ id: 5 }],
          tags: [],
        },
      }
    end

    let(:action_body) do
      {
        action: {
          id: 5,
          broadcast_id: 2,
          name: "Digest email",
          type: "email",
          language: "",
          subject: "This week",
          body: "<p>Hi</p>",
        },
      }
    end

    let(:metrics_body) { { metric: { series: { sent: [1, 2], delivered: [1, 2] } } } }
    let(:links_body) { { links: [{ link: { id: 1, href: "https://example.com" }, metric: { series: { clicked: [1] } } }] } }

    describe "#list_broadcasts" do
      it "sends a GET request to the broadcasts path" do
        body = { broadcasts: [broadcast_body[:broadcast]] }

        stub_request(:get, api_uri('/v1/broadcasts'))
          .with(headers: get_request_headers)
          .to_return(status: 200, body: body.to_json, headers: {})

        expect(client.list_broadcasts).to eq(JSON.parse(body.to_json))
      end

      it "sends no body and no Content-Type" do
        stub_request(:get, api_uri('/v1/broadcasts'))
          .to_return(status: 200, body: { broadcasts: [] }.to_json, headers: {})

        client.list_broadcasts

        expect(
          a_request(:get, api_uri('/v1/broadcasts')).with { |request|
            request.body.nil? && !request.headers.key?("Content-Type")
          }
        ).to have_been_made
      end

      it "handles other failures (5xx)" do
        stub_request(:get, api_uri('/v1/broadcasts'))
          .to_return(status: 500, body: "Server unavailable", headers: {})

        expect { client.list_broadcasts }.to(
          raise_error(Customerio::InvalidResponse) { |error|
            expect(error.message).to eq("Server unavailable")
            expect(error.code).to eq("500")
          }
        )
      end
    end

    describe "#get_broadcast" do
      it "sends a GET request to the broadcast path" do
        stub = stub_request(:get, api_uri('/v1/broadcasts/2'))
          .with(headers: get_request_headers)
          .to_return(status: 200, body: broadcast_body.to_json, headers: {})

        expect(client.get_broadcast(2)).to eq(JSON.parse(broadcast_body.to_json))
        expect(client.get_broadcast("2")).to eq(JSON.parse(broadcast_body.to_json))
        expect(stub).to have_been_requested.twice
      end

      it "raises an error when the broadcast id is not a whole number" do
        [nil, "", "abc", "2/../1", "1.5", 1.5, -2, "2\n"].each do |broadcast_id|
          expect {
            client.get_broadcast(broadcast_id)
          }.to raise_error(ArgumentError, "broadcast_id must be a whole number")
        end
      end

      it "handles bad requests (400) with the meta shape" do
        err_json = { meta: { error: "example error" } }.to_json

        stub_request(:get, api_uri('/v1/broadcasts/2'))
          .to_return(status: 400, body: err_json, headers: {})

        expect { client.get_broadcast(2) }.to(
          raise_error(Customerio::InvalidResponse) { |error|
            expect(error.message).to eq("example error")
            expect(error.code).to eq("400")
          }
        )
      end

      it "handles failures (404)" do
        stub_request(:get, api_uri('/v1/broadcasts/2'))
          .to_return(status: 404, body: "not found", headers: {})

        expect { client.get_broadcast(2) }.to(
          raise_error(Customerio::InvalidResponse) { |error|
            expect(error.message).to eq("not found")
            expect(error.code).to eq("404")
          }
        )
      end
    end

    describe "#get_broadcast_actions" do
      it "sends a GET request to the actions path" do
        body = { actions: [action_body[:action]] }

        stub_request(:get, api_uri('/v1/broadcasts/2/actions'))
          .with(headers: get_request_headers)
          .to_return(status: 200, body: body.to_json, headers: {})

        expect(client.get_broadcast_actions(2)).to eq(JSON.parse(body.to_json))
      end

      it "sends start, limit and sort as a query string and returns next" do
        body = { actions: [action_body[:action]], next: "MTA=" }

        stub = stub_request(:get, api_uri('/v1/broadcasts/2/actions'))
          .with(headers: get_request_headers, query: { start: "MTA=", limit: "1", sort: "desc" })
          .to_return(status: 200, body: body.to_json, headers: {})

        page = client.get_broadcast_actions(2, start: "MTA=", limit: 1, sort: "desc", metric: "sent")

        expect(stub).to have_been_requested
        expect(page["next"]).to eq("MTA=")
      end

      it "raises an error when the broadcast id is not a whole number" do
        expect {
          client.get_broadcast_actions("abc")
        }.to raise_error(ArgumentError, "broadcast_id must be a whole number")
      end
    end

    describe "#get_broadcast_action" do
      it "sends a GET request to the action path" do
        stub_request(:get, api_uri('/v1/broadcasts/2/actions/5'))
          .with(headers: get_request_headers)
          .to_return(status: 200, body: action_body.to_json, headers: {})

        expect(client.get_broadcast_action(2, "5")).to eq(JSON.parse(action_body.to_json))
      end

      it "raises an error when an id is not a whole number" do
        expect {
          client.get_broadcast_action("abc", 5)
        }.to raise_error(ArgumentError, "broadcast_id must be a whole number")

        expect {
          client.get_broadcast_action(2, nil)
        }.to raise_error(ArgumentError, "action_id must be a whole number")
      end
    end

    describe "#get_broadcast_action_language" do
      it "sends a GET request to the language path" do
        stub_request(:get, api_uri('/v1/broadcasts/2/actions/5/language/fr'))
          .with(headers: get_request_headers)
          .to_return(status: 200, body: action_body.to_json, headers: {})

        expect(client.get_broadcast_action_language(2, 5, "fr")).to eq(JSON.parse(action_body.to_json))
      end

      it "escapes the language" do
        stub = stub_request(:get, api_uri('/v1/broadcasts/2/actions/5/language/x%2F..%3Fa%20b'))
          .to_return(status: 200, body: action_body.to_json, headers: {})

        client.get_broadcast_action_language(2, 5, "x/..?a b")

        expect(stub).to have_been_requested
      end

      it "asks for the default language when the language is empty" do
        stub = stub_request(:get, api_uri('/v1/broadcasts/2/actions/5/language/'))
          .to_return(status: 200, body: action_body.to_json, headers: {})

        client.get_broadcast_action_language(2, 5, "")

        expect(stub).to have_been_requested
      end

      it "raises an error when an argument is invalid" do
        expect {
          client.get_broadcast_action_language(2, "abc", "fr")
        }.to raise_error(ArgumentError, "action_id must be a whole number")

        [nil, :fr, 1].each do |language|
          expect {
            client.get_broadcast_action_language(2, 5, language)
          }.to raise_error(ArgumentError, "language must be a string")
        end
      end
    end

    describe "#get_broadcast_action_metrics" do
      it "sends a GET request to the action metrics path" do
        stub_request(:get, api_uri('/v1/broadcasts/2/actions/5/metrics'))
          .with(headers: get_request_headers)
          .to_return(status: 200, body: metrics_body.to_json, headers: {})

        expect(client.get_broadcast_action_metrics(2, 5)).to eq(JSON.parse(metrics_body.to_json))
      end

      it "sends period and steps as a query string" do
        stub = stub_request(:get, api_uri('/v1/broadcasts/2/actions/5/metrics'))
          .with(query: { period: "weeks", steps: "4" })
          .to_return(status: 200, body: metrics_body.to_json, headers: {})

        client.get_broadcast_action_metrics(2, 5, period: "weeks", steps: 4, type: "email", unique: true)

        expect(stub).to have_been_requested
      end

      it "raises an error when options is not a hash" do
        expect {
          client.get_broadcast_action_metrics(2, 5, "period=weeks")
        }.to raise_error(ArgumentError, "options must be a hash")
      end
    end

    describe "#get_broadcast_action_metrics_links" do
      it "sends a GET request to the action link metrics path" do
        stub_request(:get, api_uri('/v1/broadcasts/2/actions/5/metrics/links'))
          .with(headers: get_request_headers)
          .to_return(status: 200, body: links_body.to_json, headers: {})

        expect(client.get_broadcast_action_metrics_links(2, 5)).to eq(JSON.parse(links_body.to_json))
      end

      it "sends period, steps and unique as a query string" do
        stub = stub_request(:get, api_uri('/v1/broadcasts/2/actions/5/metrics/links'))
          .with(query: { period: "days", steps: "7", unique: "true" })
          .to_return(status: 200, body: links_body.to_json, headers: {})

        client.get_broadcast_action_metrics_links(2, 5, period: "days", steps: 7, type: "email", unique: true)

        expect(stub).to have_been_requested
      end
    end

    describe "#get_broadcast_messages" do
      let(:messages_body) { { messages: [{ id: "abc", type: "email" }], next: "def" } }

      it "sends a GET request to the messages path" do
        stub_request(:get, api_uri('/v1/broadcasts/2/messages'))
          .with(headers: get_request_headers)
          .to_return(status: 200, body: messages_body.to_json, headers: {})

        expect(client.get_broadcast_messages(2)).to eq(JSON.parse(messages_body.to_json))
      end

      it "sends the filters it knows as a query string" do
        stub = stub_request(:get, api_uri('/v1/broadcasts/2/messages'))
          .with(query: {
            start: "abc", limit: "10", metric: "delivered", type: "email",
            start_ts: "1700000000", end_ts: "1700086400", get_tracked_responses: "true",
          })
          .to_return(status: 200, body: messages_body.to_json, headers: {})

        client.get_broadcast_messages(
          2,
          start: "abc", limit: 10, metric: "delivered", state: "sent", type: "email",
          start_ts: 1700000000, end_ts: 1700086400, get_tracked_responses: true,
          campaign_id: 3,
        )

        expect(stub).to have_been_requested
      end

      it "leaves out options that are nil" do
        stub = stub_request(:get, api_uri('/v1/broadcasts/2/messages?limit=5'))
          .to_return(status: 200, body: messages_body.to_json, headers: {})

        client.get_broadcast_messages(2, limit: 5, start: nil)

        expect(stub).to have_been_requested
      end
    end

    describe "#get_broadcast_metrics" do
      it "sends a GET request to the metrics path" do
        stub_request(:get, api_uri('/v1/broadcasts/2/metrics'))
          .with(headers: get_request_headers)
          .to_return(status: 200, body: metrics_body.to_json, headers: {})

        expect(client.get_broadcast_metrics(2)).to eq(JSON.parse(metrics_body.to_json))
      end

      it "sends period, steps and type as a query string" do
        stub = stub_request(:get, api_uri('/v1/broadcasts/2/metrics'))
          .with(query: { period: "months", steps: "3", type: "push" })
          .to_return(status: 200, body: metrics_body.to_json, headers: {})

        client.get_broadcast_metrics(2, period: "months", steps: 3, type: "push", unique: true)

        expect(stub).to have_been_requested
      end
    end

    describe "#get_broadcast_metrics_links" do
      it "sends a GET request to the link metrics path" do
        stub_request(:get, api_uri('/v1/broadcasts/2/metrics/links'))
          .with(headers: get_request_headers)
          .to_return(status: 200, body: links_body.to_json, headers: {})

        expect(client.get_broadcast_metrics_links(2)).to eq(JSON.parse(links_body.to_json))
      end

      it "sends period, steps and unique as a query string" do
        stub = stub_request(:get, api_uri('/v1/broadcasts/2/metrics/links'))
          .with(query: { period: "days", steps: "7", unique: "false" })
          .to_return(status: 200, body: links_body.to_json, headers: {})

        client.get_broadcast_metrics_links(2, period: "days", steps: 7, unique: false, type: "email")

        expect(stub).to have_been_requested
      end
    end

    describe "#get_broadcast_triggers" do
      it "sends a GET request to the triggers path" do
        body = { triggers: [{ id: 9, broadcast_id: 2, created_at: 1520467200, processed_at: 1520467260 }] }

        stub_request(:get, api_uri('/v1/broadcasts/2/triggers'))
          .with(headers: get_request_headers)
          .to_return(status: 200, body: body.to_json, headers: {})

        expect(client.get_broadcast_triggers(2)).to eq(JSON.parse(body.to_json))
      end

      it "sends start and limit as a query string" do
        stub = stub_request(:get, api_uri('/v1/broadcasts/2/triggers'))
          .with(headers: get_request_headers, query: { start: "9", limit: "5" })
          .to_return(status: 200, body: { triggers: [] }.to_json, headers: {})

        client.get_broadcast_triggers(2, start: 9, limit: 5, sort: "desc")

        expect(stub).to have_been_requested
      end

      it "raises an error when the broadcast id is not a whole number" do
        expect {
          client.get_broadcast_triggers("abc")
        }.to raise_error(ArgumentError, "broadcast_id must be a whole number")
      end
    end

    describe "#get_broadcast_trigger_status" do
      let(:trigger_body) do
        { trigger: { id: 9, broadcast_id: 2, created_at: 1520467200, processed_at: 1520467260, scheduled_at: 0, cancelled_at: 0 } }
      end

      it "sends a GET request to the trigger path" do
        stub = stub_request(:get, api_uri('/v1/campaigns/2/triggers/9'))
          .with(headers: get_request_headers)
          .to_return(status: 200, body: trigger_body.to_json, headers: {})

        expect(client.get_broadcast_trigger_status(2, 9)).to eq(JSON.parse(trigger_body.to_json))
        expect(client.get_broadcast_trigger_status("2", "9")).to eq(JSON.parse(trigger_body.to_json))
        expect(stub).to have_been_requested.twice
      end

      it "sends no body and no Content-Type" do
        stub_request(:get, api_uri('/v1/campaigns/2/triggers/9'))
          .to_return(status: 200, body: trigger_body.to_json, headers: {})

        client.get_broadcast_trigger_status(2, 9)

        expect(
          a_request(:get, api_uri('/v1/campaigns/2/triggers/9')).with { |request|
            request.body.nil? && !request.headers.key?("Content-Type")
          }
        ).to have_been_made
      end

      it "raises an error when an id is not a whole number" do
        [nil, "", "abc", "2/../1", 1.5, -2].each do |broadcast_id|
          expect {
            client.get_broadcast_trigger_status(broadcast_id, 9)
          }.to raise_error(ArgumentError, "broadcast_id must be a whole number")
        end

        [nil, "", "abc", "9/../1", 1.5, -9].each do |trigger_id|
          expect {
            client.get_broadcast_trigger_status(2, trigger_id)
          }.to raise_error(ArgumentError, "trigger_id must be a whole number")
        end
      end

      it "handles failures (404)" do
        stub_request(:get, api_uri('/v1/campaigns/2/triggers/9'))
          .to_return(status: 404, body: "not found", headers: {})

        expect { client.get_broadcast_trigger_status(2, 9) }.to(
          raise_error(Customerio::InvalidResponse) { |error|
            expect(error.message).to eq("not found")
            expect(error.code).to eq("404")
          }
        )
      end
    end

    describe "#get_broadcast_trigger_errors" do
      let(:errors_body) { { errors: ["line 2: missing email"], next: 14 } }

      it "sends a GET request to the trigger errors path" do
        stub = stub_request(:get, api_uri('/v1/campaigns/2/triggers/9/errors'))
          .with(headers: get_request_headers)
          .to_return(status: 200, body: errors_body.to_json, headers: {})

        expect(client.get_broadcast_trigger_errors(2, 9)).to eq(JSON.parse(errors_body.to_json))
        expect(client.get_broadcast_trigger_errors("2", "9", {})).to eq(JSON.parse(errors_body.to_json))
        expect(stub).to have_been_requested.twice
      end

      it "sends start and limit as a query string and returns next" do
        stub = stub_request(:get, api_uri('/v1/campaigns/2/triggers/9/errors'))
          .with(headers: get_request_headers, query: { start: "14", limit: "5" })
          .to_return(status: 200, body: errors_body.to_json, headers: {})

        page = client.get_broadcast_trigger_errors(2, 9, start: 14, limit: 5, sort: "desc")

        expect(stub).to have_been_requested
        expect(page["next"]).to eq(14)
      end

      it "leaves out nil options" do
        stub = stub_request(:get, api_uri('/v1/campaigns/2/triggers/9/errors?limit=5'))
          .to_return(status: 200, body: errors_body.to_json, headers: {})

        client.get_broadcast_trigger_errors(2, 9, start: nil, limit: 5)

        expect(stub).to have_been_requested
      end

      it "raises an error when an argument is invalid" do
        expect {
          client.get_broadcast_trigger_errors("abc", 9)
        }.to raise_error(ArgumentError, "broadcast_id must be a whole number")

        expect {
          client.get_broadcast_trigger_errors(2, "9/..")
        }.to raise_error(ArgumentError, "trigger_id must be a whole number")

        expect {
          client.get_broadcast_trigger_errors(2, 9, "limit=5")
        }.to raise_error(ArgumentError, "options must be a hash")
      end
    end

    describe "#cancel_broadcast_trigger" do
      let(:trigger_body) do
        { trigger: { id: 9, broadcast_id: 2, created_at: 1520467200, scheduled_at: 1520470800, cancelled_at: 1520467500 } }
      end

      it "sends a POST request with no body to the cancel path" do
        stub = stub_request(:post, api_uri('/v1/campaigns/2/triggers/9/cancel'))
          .with(headers: get_request_headers)
          .to_return(status: 200, body: trigger_body.to_json, headers: {})

        expect(client.cancel_broadcast_trigger(2, 9)).to eq(JSON.parse(trigger_body.to_json))
        expect(client.cancel_broadcast_trigger("2", "9")).to eq(JSON.parse(trigger_body.to_json))
        expect(stub).to have_been_requested.twice
        expect(
          a_request(:post, api_uri('/v1/campaigns/2/triggers/9/cancel')).with { |request|
            request.body.to_s.empty? && request.headers["Content-Type"] != "application/json"
          }
        ).to have_been_made.twice
      end

      it "raises an error when an id is not a whole number" do
        [nil, "", "abc", "2/../1", 1.5, -2].each do |broadcast_id|
          expect {
            client.cancel_broadcast_trigger(broadcast_id, 9)
          }.to raise_error(ArgumentError, "broadcast_id must be a whole number")
        end

        [nil, "", "abc", "9/../1", 1.5, -9].each do |trigger_id|
          expect {
            client.cancel_broadcast_trigger(2, trigger_id)
          }.to raise_error(ArgumentError, "trigger_id must be a whole number")
        end
      end

      it "handles conflicts (409)" do
        stub_request(:post, api_uri('/v1/campaigns/2/triggers/9/cancel'))
          .to_return(status: 409, body: "conflict", headers: {})

        expect { client.cancel_broadcast_trigger(2, 9) }.to(
          raise_error(Customerio::InvalidResponse) { |error|
            expect(error.message).to eq("conflict")
            expect(error.code).to eq("409")
          }
        )
      end

      it "handles bad requests (400) with the errors shape" do
        err_json = { errors: [{ detail: "example error", status: "400" }] }.to_json

        stub_request(:post, api_uri('/v1/campaigns/2/triggers/9/cancel'))
          .to_return(status: 400, body: err_json, headers: {})

        expect { client.cancel_broadcast_trigger(2, 9) }.to(
          raise_error(Customerio::InvalidResponse) { |error|
            expect(error.message).to eq("example error")
            expect(error.code).to eq("400")
          }
        )
      end
    end

    describe "#update_broadcast_action" do
      let(:data) { { subject: "This week", body: "<p>Hello</p>" } }

      it "sends a PUT request with the data to the action path" do
        stub_request(:put, api_uri('/v1/broadcasts/2/actions/5'))
          .with(headers: request_headers, body: data)
          .to_return(status: 200, body: action_body.to_json, headers: {})

        expect(client.update_broadcast_action(2, "5", data)).to eq(JSON.parse(action_body.to_json))
      end

      it "sends only the fields given" do
        stub = stub_request(:put, api_uri('/v1/broadcasts/2/actions/5'))
          .with(body: { sending_state: "draft" })
          .to_return(status: 200, body: action_body.to_json, headers: {})

        client.update_broadcast_action(2, 5, sending_state: "draft")

        expect(stub).to have_been_requested
      end

      it "raises an error when an argument is invalid" do
        expect {
          client.update_broadcast_action("abc", 5, data)
        }.to raise_error(ArgumentError, "broadcast_id must be a whole number")

        expect {
          client.update_broadcast_action(2, "5/..", data)
        }.to raise_error(ArgumentError, "action_id must be a whole number")

        [nil, "body", []].each do |bad|
          expect {
            client.update_broadcast_action(2, 5, bad)
          }.to raise_error(ArgumentError, "data must be a hash")
        end
      end

      it "handles bad requests (400) with the meta shape" do
        err_json = { meta: { error: "example error" } }.to_json

        stub_request(:put, api_uri('/v1/broadcasts/2/actions/5'))
          .with(body: data)
          .to_return(status: 400, body: err_json, headers: {})

        expect { client.update_broadcast_action(2, 5, data) }.to(
          raise_error(Customerio::InvalidResponse) { |error|
            expect(error.message).to eq("example error")
            expect(error.code).to eq("400")
          }
        )
      end
    end

    describe "#update_broadcast_action_language" do
      let(:data) { { subject: "Cette semaine", body: "<p>Bonjour</p>" } }

      it "sends a PUT request with the data to the language path" do
        stub_request(:put, api_uri('/v1/broadcasts/2/actions/5/language/fr'))
          .with(headers: request_headers, body: data)
          .to_return(status: 200, body: action_body.to_json, headers: {})

        expect(client.update_broadcast_action_language(2, 5, "fr", data)).to eq(JSON.parse(action_body.to_json))
      end

      it "escapes the language" do
        stub = stub_request(:put, api_uri('/v1/broadcasts/2/actions/5/language/x%2F..%3Fa%20b'))
          .with(body: data)
          .to_return(status: 200, body: action_body.to_json, headers: {})

        client.update_broadcast_action_language(2, 5, "x/..?a b", data)

        expect(stub).to have_been_requested
      end

      it "updates the default language when the language is empty" do
        stub = stub_request(:put, api_uri('/v1/broadcasts/2/actions/5/language/'))
          .with(body: data)
          .to_return(status: 200, body: action_body.to_json, headers: {})

        client.update_broadcast_action_language(2, 5, "", data)

        expect(stub).to have_been_requested
      end

      it "raises an error when an argument is invalid" do
        expect {
          client.update_broadcast_action_language("abc", 5, "fr", data)
        }.to raise_error(ArgumentError, "broadcast_id must be a whole number")

        expect {
          client.update_broadcast_action_language(2, nil, "fr", data)
        }.to raise_error(ArgumentError, "action_id must be a whole number")

        [nil, :fr, 1].each do |language|
          expect {
            client.update_broadcast_action_language(2, 5, language, data)
          }.to raise_error(ArgumentError, "language must be a string")
        end

        expect {
          client.update_broadcast_action_language(2, 5, "fr", nil)
        }.to raise_error(ArgumentError, "data must be a hash")
      end
    end
  end

  context "customers" do
    def get_request_headers
      { 'Authorization': "Bearer #{app_key}", 'User-Agent': 'Customer.io Ruby Client/' + Customerio::VERSION }
    end

    let(:customer_body) do
      {
        customer: {
          id: "5",
          identifiers: { id: "5", email: "person@example.com", cio_id: "a3000001" },
          attributes: { id: "5", email: "person@example.com", plan: "pro" },
          timestamps: { id: 1520467200, email: 1520467200 },
          unsubscribed: false,
          devices: [],
        },
      }
    end

    describe "#get_customers_by_email" do
      let(:body) { { results: [{ id: "5", email: "person+news@example.com", cio_id: "a3000001" }] } }

      it "sends a GET request with the email, percent-encoded" do
        stub = stub_request(:get, api_uri('/v1/customers?email=person%2Bnews%40example.com'))
          .with(headers: get_request_headers)
          .to_return(status: 200, body: body.to_json, headers: {})

        expect(client.get_customers_by_email("person+news@example.com")).to eq(JSON.parse(body.to_json))
        expect(stub).to have_been_requested
      end

      it "sends no body and no Content-Type" do
        stub_request(:get, api_uri('/v1/customers?email=a%40example.com'))
          .to_return(status: 200, body: { results: [] }.to_json, headers: {})

        client.get_customers_by_email("a@example.com")

        expect(
          a_request(:get, api_uri('/v1/customers?email=a%40example.com')).with { |request|
            request.body.nil? && !request.headers.key?("Content-Type")
          }
        ).to have_been_made
      end

      it "raises an error when the email is not a non-empty string" do
        [nil, "", " ", 5, ["a@example.com"]].each do |email|
          expect {
            client.get_customers_by_email(email)
          }.to raise_error(ArgumentError, "email must be a non-empty string")
        end
      end

      it "handles bad requests (400) with the meta shape" do
        stub_request(:get, api_uri('/v1/customers?email=a%40example.com'))
          .to_return(status: 400, body: { meta: { error: "no search parameter" } }.to_json, headers: {})

        expect { client.get_customers_by_email("a@example.com") }.to(
          raise_error(Customerio::InvalidResponse) { |error|
            expect(error.message).to eq("no search parameter")
            expect(error.code).to eq("400")
          }
        )
      end
    end

    describe "#search_customers" do
      let(:filter) { { and: [{ segment: { id: 4 } }, { attribute: { field: "plan", operator: "eq", value: "pro" } }] } }
      let(:body) { { identifiers: [{ id: "5", email: "person@example.com", cio_id: "a3000001" }], ids: ["5"], next: "MDox" } }

      it "sends a POST request with the filter to the customers path" do
        stub_request(:post, api_uri('/v1/customers'))
          .with(headers: request_headers, body: { filter: filter })
          .to_return(status: 200, body: body.to_json, headers: {})

        expect(client.search_customers(filter)).to eq(JSON.parse(body.to_json))
      end

      it "sends start and limit as a query string" do
        stub = stub_request(:post, api_uri('/v1/customers'))
          .with(query: { start: "MDox", limit: "100" }, body: { filter: filter })
          .to_return(status: 200, body: body.to_json, headers: {})

        client.search_customers(filter, start: "MDox", limit: 100, id_type: "email")

        expect(stub).to have_been_requested
      end

      it "raises an error when an argument is not a hash" do
        [nil, "plan=pro", []].each do |bad|
          expect {
            client.search_customers(bad)
          }.to raise_error(ArgumentError, "filter must be a hash")
        end

        expect {
          client.search_customers(filter, "limit=1")
        }.to raise_error(ArgumentError, "options must be a hash")
      end
    end

    describe "#get_customers_attributes" do
      let(:body) { { customers: [customer_body[:customer]] } }

      it "sends a POST request with the ids as strings" do
        stub_request(:post, api_uri('/v1/customers/attributes'))
          .with(headers: request_headers, body: { ids: ["5", "6"] })
          .to_return(status: 200, body: body.to_json, headers: {})

        expect(client.get_customers_attributes([5, "6"])).to eq(JSON.parse(body.to_json))
      end

      it "sends id_type as a query string" do
        stub = stub_request(:post, api_uri('/v1/customers/attributes'))
          .with(query: { id_type: "email" }, body: { ids: ["person@example.com"] })
          .to_return(status: 200, body: body.to_json, headers: {})

        client.get_customers_attributes(["person@example.com"], id_type: "email", limit: 1)

        expect(stub).to have_been_requested
      end

      it "raises an error when ids is not a non-empty array of strings or integers" do
        [nil, [], "5", [nil], [{ id: 5 }], [1.5]].each do |ids|
          expect {
            client.get_customers_attributes(ids)
          }.to raise_error(ArgumentError, "ids must be a non-empty array of strings or integers")
        end
      end
    end

    describe "#get_customer_attributes" do
      it "sends a GET request to the attributes path" do
        stub = stub_request(:get, api_uri('/v1/customers/5/attributes'))
          .with(headers: get_request_headers)
          .to_return(status: 200, body: customer_body.to_json, headers: {})

        expect(client.get_customer_attributes(5)).to eq(JSON.parse(customer_body.to_json))
        expect(client.get_customer_attributes("5")).to eq(JSON.parse(customer_body.to_json))
        expect(stub).to have_been_requested.twice
      end

      it "escapes the customer id and sends id_type" do
        stub = stub_request(:get, api_uri('/v1/customers/person%2Bnews%40example.com%2F..%3F/attributes'))
          .with(query: { id_type: "email" })
          .to_return(status: 200, body: customer_body.to_json, headers: {})

        client.get_customer_attributes("person+news@example.com/..?", id_type: "email", start: "x")

        expect(stub).to have_been_requested
      end

      it "raises an error when the customer id is empty" do
        [nil, "", "  ", 1.5, :id, ["5"]].each do |customer_id|
          expect {
            client.get_customer_attributes(customer_id)
          }.to raise_error(ArgumentError, "customer_id must be a non-empty string or an integer")
        end
      end

      it "handles failures (404)" do
        stub_request(:get, api_uri('/v1/customers/5/attributes'))
          .to_return(status: 404, body: "not found", headers: {})

        expect { client.get_customer_attributes(5) }.to(
          raise_error(Customerio::InvalidResponse) { |error|
            expect(error.message).to eq("not found")
            expect(error.code).to eq("404")
          }
        )
      end
    end

    describe "#get_customer_activities" do
      let(:body) { { activities: [{ id: "01AB", type: "event", name: "purchase", timestamp: 1520467200 }], next: "17" } }

      it "sends a GET request to the activities path" do
        stub_request(:get, api_uri('/v1/customers/5/activities'))
          .with(headers: get_request_headers)
          .to_return(status: 200, body: body.to_json, headers: {})

        expect(client.get_customer_activities(5)).to eq(JSON.parse(body.to_json))
      end

      it "sends the filters it knows as a query string" do
        stub = stub_request(:get, api_uri('/v1/customers/5/activities'))
          .with(query: { id_type: "cio_id", start: "17", limit: "20", type: "event", name: "purchase" })
          .to_return(status: 200, body: body.to_json, headers: {})

        client.get_customer_activities(
          5,
          id_type: "cio_id", start: "17", limit: 20, type: "event", name: "purchase", deleted: true,
        )

        expect(stub).to have_been_requested
      end

      it "raises an error when an argument is invalid" do
        expect {
          client.get_customer_activities("")
        }.to raise_error(ArgumentError, "customer_id must be a non-empty string or an integer")

        expect {
          client.get_customer_activities(5, "type=event")
        }.to raise_error(ArgumentError, "options must be a hash")
      end
    end

    describe "#get_customer_messages" do
      let(:body) { { messages: [{ id: "abc", type: "email" }], next: "def" } }

      it "sends a GET request to the messages path" do
        stub_request(:get, api_uri('/v1/customers/5/messages'))
          .with(headers: get_request_headers)
          .to_return(status: 200, body: body.to_json, headers: {})

        expect(client.get_customer_messages(5)).to eq(JSON.parse(body.to_json))
      end

      it "sends the filters it knows as a query string" do
        stub = stub_request(:get, api_uri('/v1/customers/5/messages'))
          .with(query: { id_type: "id", start: "abc", limit: "10", start_ts: "1700000000", end_ts: "1700086400" })
          .to_return(status: 200, body: body.to_json, headers: {})

        client.get_customer_messages(
          5,
          id_type: "id", start: "abc", limit: 10, start_ts: 1700000000, end_ts: 1700086400, state: "sent",
        )

        expect(stub).to have_been_requested
      end
    end

    describe "#get_customer_relationships" do
      let(:body) { { cio_relationships: [{ object_type_id: 1, identifiers: { object_id: "acme" } }], next: "MTow" } }

      it "sends a GET request to the relationships path" do
        stub_request(:get, api_uri('/v1/customers/5/relationships'))
          .with(headers: get_request_headers)
          .to_return(status: 200, body: body.to_json, headers: {})

        expect(client.get_customer_relationships(5)).to eq(JSON.parse(body.to_json))
      end

      it "sends id_type, start and limit as a query string" do
        stub = stub_request(:get, api_uri('/v1/customers/a3000001/relationships'))
          .with(query: { id_type: "cio_id", start: "MTow", limit: "5" })
          .to_return(status: 200, body: body.to_json, headers: {})

        client.get_customer_relationships("a3000001", id_type: "cio_id", start: "MTow", limit: 5, sort: "desc")

        expect(stub).to have_been_requested
      end
    end

    describe "#get_customer_segments" do
      let(:body) { { segments: [{ id: 4, name: "Pro plan", description: "" }] } }

      it "sends a GET request to the segments path" do
        stub_request(:get, api_uri('/v1/customers/5/segments'))
          .with(headers: get_request_headers)
          .to_return(status: 200, body: body.to_json, headers: {})

        expect(client.get_customer_segments(5)).to eq(JSON.parse(body.to_json))
      end

      it "sends id_type as a query string" do
        stub = stub_request(:get, api_uri('/v1/customers/a%40example.com/segments?id_type=email'))
          .to_return(status: 200, body: body.to_json, headers: {})

        client.get_customer_segments("a@example.com", id_type: "email", limit: 1)

        expect(stub).to have_been_requested
      end
    end

    describe "#get_customer_subscription_preferences" do
      let(:body) { { customer: { id: "5", topics: [{ id: "topic_1", subscribed: true, name: "News" }], unsubscribed: false } } }

      it "sends a GET request to the subscription preferences path" do
        stub_request(:get, api_uri('/v1/customers/5/subscription_preferences'))
          .with(headers: get_request_headers)
          .to_return(status: 200, body: body.to_json, headers: {})

        expect(client.get_customer_subscription_preferences(5)).to eq(JSON.parse(body.to_json))
      end

      it "sends id_type and language as a query string" do
        stub = stub_request(:get, api_uri('/v1/customers/5/subscription_preferences'))
          .with(query: { id_type: "id", language: "fr" })
          .to_return(status: 200, body: body.to_json, headers: {})

        client.get_customer_subscription_preferences(5, id_type: "id", language: "fr", start: "x")

        expect(stub).to have_been_requested
      end
    end

    describe "#get_customer_optouts" do
      let(:body) { { optouts: [{ from: "+15551234567", channel: "sms" }] } }

      it "sends a GET request to the optouts path" do
        stub = stub_request(:get, api_uri('/v1/customers/5/optouts'))
          .with(headers: get_request_headers)
          .to_return(status: 200, body: body.to_json, headers: {})

        expect(client.get_customer_optouts(5)).to eq(JSON.parse(body.to_json))
        expect(stub).to have_been_requested
      end

      it "escapes the customer id" do
        stub = stub_request(:get, api_uri('/v1/customers/a%2Fb/optouts'))
          .to_return(status: 200, body: body.to_json, headers: {})

        client.get_customer_optouts("a/b")

        expect(stub).to have_been_requested
      end

      it "raises an error when the customer id is empty" do
        expect {
          client.get_customer_optouts(nil)
        }.to raise_error(ArgumentError, "customer_id must be a non-empty string or an integer")
      end
    end

    describe "#update_customer_optouts" do
      let(:optouts) { [{ from: "+15551234567", optout: true, channel: "whatsapp" }, { from: "+15557654321", optout: false }] }

      it "sends a PUT request with the optouts and returns nil on 204" do
        stub = stub_request(:put, api_uri('/v1/customers/5/optouts'))
          .with(headers: request_headers, body: json(optouts: optouts))
          .to_return(status: 204, body: "", headers: {})

        expect(client.update_customer_optouts(5, optouts)).to be_nil
        expect(stub).to have_been_requested
      end

      it "escapes the customer id" do
        stub = stub_request(:put, api_uri('/v1/customers/person%40example.com%2F..%3Fa%20b/optouts'))
          .with(body: json(optouts: optouts))
          .to_return(status: 204, body: "", headers: {})

        client.update_customer_optouts("person@example.com/..?a b", optouts)

        expect(stub).to have_been_requested
      end

      it "raises an error when an argument is invalid" do
        ["", " ", nil, 1.5].each do |bad|
          expect {
            client.update_customer_optouts(bad, optouts)
          }.to raise_error(ArgumentError, "customer_id must be a non-empty string or an integer")
        end

        [nil, [], { from: "+15551234567", optout: true }].each do |bad|
          expect {
            client.update_customer_optouts(5, bad)
          }.to raise_error(ArgumentError, "optouts must be a non-empty array")
        end
      end

      it "handles bad requests (400) with the meta shape" do
        stub_request(:put, api_uri('/v1/customers/5/optouts'))
          .to_return(status: 400, body: { meta: { error: "invalid optout channel" } }.to_json, headers: {})

        expect { client.update_customer_optouts(5, [{ from: "+15551234567", optout: true, channel: "email" }]) }.to(
          raise_error(Customerio::InvalidResponse) { |error|
            expect(error.message).to eq("invalid optout channel")
            expect(error.code).to eq("400")
          }
        )
      end

      it "handles failures (404)" do
        stub_request(:put, api_uri('/v1/customers/5/optouts'))
          .to_return(status: 404, body: "not found", headers: {})

        expect { client.update_customer_optouts(5, optouts) }.to(
          raise_error(Customerio::InvalidResponse) { |error|
            expect(error.message).to eq("not found")
            expect(error.code).to eq("404")
          }
        )
      end
    end

    describe "#list_optouts" do
      let(:body) do
        {
          optouts: [
            {
              customer_id: "abc123",
              cio_id: "03000001",
              optouts: [{ channel: "sms", from: "+15551234567" }, { channel: "whatsapp", from: "+15559876543" }]
            }
          ],
          next: "MTox"
        }
      end

      it "sends a GET request to the optouts path with no query string and returns the parsed response" do
        stub = stub_request(:get, api_uri('/v1/optouts'))
          .with(headers: get_request_headers)
          .to_return(status: 200, body: body.to_json, headers: {})

        expect(client.list_optouts).to eq(JSON.parse(body.to_json))
        expect(client.list_optouts({})).to eq(JSON.parse(body.to_json))
        expect(stub).to have_been_requested.twice
      end

      it "sends no body, no Content-Type and no query string" do
        stub_request(:get, api_uri('/v1/optouts'))
          .to_return(status: 200, body: { optouts: [] }.to_json, headers: {})

        expect(client.list_optouts["optouts"]).to eq([])

        expect(
          a_request(:get, api_uri('/v1/optouts')).with { |request|
            request.body.nil? && !request.headers.key?("Content-Type") && request.uri.query.nil?
          }
        ).to have_been_made
      end

      it "sends from, start and limit as a query string, drops other keys and nil values" do
        stub = stub_request(:get, api_uri('/v1/optouts'))
          .with(headers: get_request_headers, query: { from: "+15551234567", start: "MTox", limit: "2" })
          .to_return(status: 200, body: body.to_json, headers: {})

        client.list_optouts(from: "+15551234567", start: "MTox", limit: 2, channel: "sms")
        client.list_optouts(from: "+15551234567", start: "MTox", limit: 2, id_type: nil)

        expect(stub).to have_been_requested.twice
      end

      it "escapes the sender in the query string" do
        stub_request(:get, /api.customer.io\/v1\/optouts/)
          .to_return(status: 200, body: { optouts: [] }.to_json, headers: {})

        client.list_optouts(from: "+15551234567")

        expect(
          a_request(:get, /api.customer.io\/v1\/optouts/).with { |request|
            request.uri.query == "from=%2B15551234567"
          }
        ).to have_been_made
      end

      it "does not send a nil from" do
        stub = stub_request(:get, api_uri('/v1/optouts'))
          .with(query: { limit: "10" })
          .to_return(status: 200, body: { optouts: [] }.to_json, headers: {})

        client.list_optouts(from: nil, limit: 10)

        expect(stub).to have_been_requested
      end

      it "raises an error when options is not a hash" do
        expect {
          client.list_optouts("+15551234567")
        }.to raise_error(ArgumentError, "options must be a hash")
      end

      it "handles bad requests (400)" do
        stub_request(:get, api_uri('/v1/optouts?start=bad'))
          .to_return(status: 400, body: { errors: [{ detail: "invalid cursor" }] }.to_json, headers: {})

        expect { client.list_optouts(start: "bad") }.to(
          raise_error(Customerio::InvalidResponse) { |error|
            expect(error.code).to eq("400")
          }
        )
      end

      it "handles failures (5xx)" do
        stub_request(:get, api_uri('/v1/optouts'))
          .to_return(status: 500, body: "Server unavailable", headers: {})

        expect { client.list_optouts }.to(
          raise_error(Customerio::InvalidResponse) { |error|
            expect(error.message).to eq("Server unavailable")
            expect(error.code).to eq("500")
          }
        )
      end
    end
  end

  context "segments" do
    def get_request_headers
      { 'Authorization': "Bearer #{app_key}", 'User-Agent': 'Customer.io Ruby Client/' + Customerio::VERSION }
    end

    let(:segment_body) do
      {
        segment: {
          id: 4,
          deduplicate_id: "4:1520467200",
          name: "Pro plan",
          description: "People on the pro plan",
          state: "finished",
          progress: nil,
          type: "dynamic",
          tags: [],
          created_at: 1520467200,
          updated_at: 1520467200,
        },
      }
    end

    describe "#list_segments" do
      it "sends a GET request to the segments path" do
        body = { segments: [segment_body[:segment]] }

        stub_request(:get, api_uri('/v1/segments'))
          .with(headers: get_request_headers)
          .to_return(status: 200, body: body.to_json, headers: {})

        expect(client.list_segments).to eq(JSON.parse(body.to_json))
      end

      it "sends no body and no Content-Type" do
        stub_request(:get, api_uri('/v1/segments'))
          .to_return(status: 200, body: { segments: [] }.to_json, headers: {})

        client.list_segments

        expect(
          a_request(:get, api_uri('/v1/segments')).with { |request|
            request.body.nil? && !request.headers.key?("Content-Type")
          }
        ).to have_been_made
      end

      it "handles other failures (5xx)" do
        stub_request(:get, api_uri('/v1/segments'))
          .to_return(status: 500, body: "Server unavailable", headers: {})

        expect { client.list_segments }.to(
          raise_error(Customerio::InvalidResponse) { |error|
            expect(error.message).to eq("Server unavailable")
            expect(error.code).to eq("500")
          }
        )
      end
    end

    describe "#get_segment" do
      it "sends a GET request to the segment path" do
        stub = stub_request(:get, api_uri('/v1/segments/4'))
          .with(headers: get_request_headers)
          .to_return(status: 200, body: segment_body.to_json, headers: {})

        expect(client.get_segment(4)).to eq(JSON.parse(segment_body.to_json))
        expect(client.get_segment("4")).to eq(JSON.parse(segment_body.to_json))
        expect(stub).to have_been_requested.twice
      end

      it "raises an error when the segment id is not a whole number" do
        [nil, "", "abc", "4/../1", "1.5", 1.5, -4, "4\n"].each do |segment_id|
          expect {
            client.get_segment(segment_id)
          }.to raise_error(ArgumentError, "segment_id must be a whole number")
        end
      end

      it "handles bad requests (400) with the meta shape" do
        stub_request(:get, api_uri('/v1/segments/4'))
          .to_return(status: 400, body: { meta: { error: "example error" } }.to_json, headers: {})

        expect { client.get_segment(4) }.to(
          raise_error(Customerio::InvalidResponse) { |error|
            expect(error.message).to eq("example error")
            expect(error.code).to eq("400")
          }
        )
      end

      it "handles failures (404)" do
        stub_request(:get, api_uri('/v1/segments/4'))
          .to_return(status: 404, body: "not found", headers: {})

        expect { client.get_segment(4) }.to(
          raise_error(Customerio::InvalidResponse) { |error|
            expect(error.message).to eq("not found")
            expect(error.code).to eq("404")
          }
        )
      end
    end

    describe "#get_segment_customer_count" do
      it "sends a GET request to the customer count path" do
        body = { segment_id: 4, count: 120 }

        stub = stub_request(:get, api_uri('/v1/segments/4/customer_count'))
          .with(headers: get_request_headers)
          .to_return(status: 200, body: body.to_json, headers: {})

        expect(client.get_segment_customer_count(4)).to eq(JSON.parse(body.to_json))
        expect(client.get_segment_customer_count("4")).to eq(JSON.parse(body.to_json))
        expect(stub).to have_been_requested.twice
      end

      it "raises an error when the segment id is not a whole number" do
        [nil, "", "abc", "4/../1", 1.5].each do |segment_id|
          expect {
            client.get_segment_customer_count(segment_id)
          }.to raise_error(ArgumentError, "segment_id must be a whole number")
        end
      end

      it "handles failures (404)" do
        stub_request(:get, api_uri('/v1/segments/4/customer_count'))
          .to_return(status: 404, body: "not found", headers: {})

        expect { client.get_segment_customer_count(4) }.to(
          raise_error(Customerio::InvalidResponse) { |error|
            expect(error.message).to eq("not found")
            expect(error.code).to eq("404")
          }
        )
      end
    end

    describe "#get_segment_membership" do
      let(:body) do
        {
          segment_id: 4,
          ids: ["5", ""],
          identifiers: [{ id: "5", email: "a@example.com", cio_id: "a1" }, { id: "", email: "b@example.com", cio_id: "b2" }],
          next: "MTIz",
        }
      end

      it "sends a GET request to the membership path" do
        stub = stub_request(:get, api_uri('/v1/segments/4/membership'))
          .with(headers: get_request_headers)
          .to_return(status: 200, body: body.to_json, headers: {})

        expect(client.get_segment_membership(4)).to eq(JSON.parse(body.to_json))
        expect(client.get_segment_membership("4")).to eq(JSON.parse(body.to_json))
        expect(stub).to have_been_requested.twice
      end

      it "sends start and limit as a query string, and no other keys" do
        stub = stub_request(:get, api_uri('/v1/segments/4/membership'))
          .with(headers: get_request_headers, query: { start: "MTIz", limit: "2" })
          .to_return(status: 200, body: body.to_json, headers: {})

        client.get_segment_membership(4, start: "MTIz", limit: 2, id_type: "email")

        expect(stub).to have_been_requested
      end

      it "leaves out options that are nil" do
        stub = stub_request(:get, api_uri('/v1/segments/4/membership?limit=10'))
          .to_return(status: 200, body: body.to_json, headers: {})

        client.get_segment_membership(4, start: nil, limit: 10)

        expect(stub).to have_been_requested
      end

      it "raises an error when an argument is invalid" do
        [nil, "", "abc", "4/../1", 1.5].each do |segment_id|
          expect {
            client.get_segment_membership(segment_id)
          }.to raise_error(ArgumentError, "segment_id must be a whole number")
        end

        expect {
          client.get_segment_membership(4, "limit=10")
        }.to raise_error(ArgumentError, "options must be a hash")
      end

      it "handles failures (404)" do
        stub_request(:get, api_uri('/v1/segments/4/membership'))
          .to_return(status: 404, body: "not found", headers: {})

        expect { client.get_segment_membership(4) }.to(
          raise_error(Customerio::InvalidResponse) { |error|
            expect(error.message).to eq("not found")
            expect(error.code).to eq("404")
          }
        )
      end
    end

    describe "#get_segment_used_by" do
      it "sends a GET request to the used_by path" do
        body = { used_by: { segment_id: 4, campaigns: [2], sent_newsletters: [], draft_newsletters: [7] } }

        stub = stub_request(:get, api_uri('/v1/segments/4/used_by'))
          .with(headers: get_request_headers)
          .to_return(status: 200, body: body.to_json, headers: {})

        expect(client.get_segment_used_by(4)).to eq(JSON.parse(body.to_json))
        expect(client.get_segment_used_by("4")).to eq(JSON.parse(body.to_json))
        expect(stub).to have_been_requested.twice
      end

      it "raises an error when the segment id is not a whole number" do
        [nil, "", "abc", "4/../1", 1.5].each do |segment_id|
          expect {
            client.get_segment_used_by(segment_id)
          }.to raise_error(ArgumentError, "segment_id must be a whole number")
        end
      end

      it "handles failures (404)" do
        stub_request(:get, api_uri('/v1/segments/4/used_by'))
          .to_return(status: 404, body: "not found", headers: {})

        expect { client.get_segment_used_by(4) }.to(
          raise_error(Customerio::InvalidResponse) { |error|
            expect(error.message).to eq("not found")
            expect(error.code).to eq("404")
          }
        )
      end
    end

    describe "#create_segment" do
      let(:created_body) do
        { segment: segment_body[:segment].merge(type: "manual", state: "finished") }
      end

      it "sends a POST request with the name and description" do
        stub = stub_request(:post, api_uri('/v1/segments'))
          .with(headers: request_headers, body: json(segment: { name: "VIPs", description: "Top buyers" }))
          .to_return(status: 200, body: created_body.to_json, headers: {})

        expect(client.create_segment("VIPs", "Top buyers")).to eq(JSON.parse(created_body.to_json))
        expect(stub).to have_been_requested
      end

      it "leaves out a nil description" do
        stub = stub_request(:post, api_uri('/v1/segments'))
          .with(headers: request_headers, body: json(segment: { name: "VIPs" }))
          .to_return(status: 200, body: created_body.to_json, headers: {})

        client.create_segment("VIPs")
        client.create_segment("VIPs", nil)

        expect(stub).to have_been_requested.twice
      end

      it "sends an empty description as given" do
        stub = stub_request(:post, api_uri('/v1/segments'))
          .with(body: json(segment: { name: "VIPs", description: "" }))
          .to_return(status: 200, body: created_body.to_json, headers: {})

        client.create_segment("VIPs", "")

        expect(stub).to have_been_requested
      end

      it "raises an error when the name is not a non-empty string" do
        [nil, "", 4, :vips].each do |name|
          expect {
            client.create_segment(name)
          }.to raise_error(ArgumentError, "name must be a non-empty string")
        end
      end

      it "handles bad requests (400) with the meta shape" do
        stub_request(:post, api_uri('/v1/segments'))
          .to_return(status: 400, body: { meta: { error: "example error" } }.to_json, headers: {})

        expect { client.create_segment("VIPs") }.to(
          raise_error(Customerio::InvalidResponse) { |error|
            expect(error.message).to eq("example error")
            expect(error.code).to eq("400")
          }
        )
      end
    end

    describe "#delete_segment" do
      it "sends a DELETE request to the segment path and returns nil on 204" do
        stub = stub_request(:delete, api_uri('/v1/segments/4'))
          .with(headers: get_request_headers)
          .to_return(status: 204, body: "", headers: {})

        expect(client.delete_segment(4)).to be_nil
        expect(client.delete_segment("4")).to be_nil
        expect(stub).to have_been_requested.twice
      end

      it "sends no body and no Content-Type" do
        stub_request(:delete, api_uri('/v1/segments/4'))
          .to_return(status: 204, body: "", headers: {})

        client.delete_segment(4)

        expect(
          a_request(:delete, api_uri('/v1/segments/4')).with { |request|
            request.body.nil? && !request.headers.key?("Content-Type")
          }
        ).to have_been_made
      end

      it "raises an error when the segment id is not a whole number" do
        [nil, "", "abc", "4/../1", 1.5, -4].each do |segment_id|
          expect {
            client.delete_segment(segment_id)
          }.to raise_error(ArgumentError, "segment_id must be a whole number")
        end
      end

      it "handles a refused delete (422)" do
        refusal = { detail: "segment is used by another segment", source: { pointer: "/data/attributes/segment" }, status: "422" }
        body = { errors: [refusal] }.to_json
        stub_request(:delete, api_uri('/v1/segments/4'))
          .to_return(status: 422, body: body, headers: {})

        expect { client.delete_segment(4) }.to(
          raise_error(Customerio::InvalidResponse) { |error|
            expect(error.message).to eq(body)
            expect(error.code).to eq("422")
          }
        )
      end
    end
  end

  context "exports" do
    def get_request_headers
      { 'Authorization': "Bearer #{app_key}", 'User-Agent': 'Customer.io Ruby Client/' + Customerio::VERSION }
    end

    let(:export_body) do
      {
        export: {
          id: 110,
          user_id: 2,
          user_email: "owner@example.com",
          total: 12,
          deduplicate_id: "110:1530296738",
          type: "deliveries",
          failed: false,
          status: "done",
          description: "Full deliveries export (created via the api)",
          downloads: 0,
          created_at: 1530296738,
          updated_at: 1530296738,
        },
      }
    end

    describe "#list_exports" do
      it "sends a GET request to the exports path" do
        body = { exports: [export_body[:export]] }

        stub = stub_request(:get, api_uri('/v1/exports'))
          .with(headers: get_request_headers)
          .to_return(status: 200, body: body.to_json, headers: {})

        expect(client.list_exports).to eq(JSON.parse(body.to_json))
        expect(stub).to have_been_requested
      end

      it "sends no body and no Content-Type" do
        stub_request(:get, api_uri('/v1/exports'))
          .to_return(status: 200, body: { exports: nil }.to_json, headers: {})

        expect(client.list_exports).to eq({ "exports" => nil })
        expect(
          a_request(:get, api_uri('/v1/exports')).with { |request|
            request.body.nil? && !request.headers.key?("Content-Type")
          }
        ).to have_been_made
      end

      it "handles other failures (5xx)" do
        stub_request(:get, api_uri('/v1/exports'))
          .to_return(status: 500, body: "Server unavailable", headers: {})

        expect { client.list_exports }.to(
          raise_error(Customerio::InvalidResponse) { |error|
            expect(error.message).to eq("Server unavailable")
            expect(error.code).to eq("500")
          }
        )
      end
    end

    describe "#get_export" do
      it "sends a GET request to the export path" do
        stub = stub_request(:get, api_uri('/v1/exports/110'))
          .with(headers: get_request_headers)
          .to_return(status: 200, body: export_body.to_json, headers: {})

        expect(client.get_export(110)).to eq(JSON.parse(export_body.to_json))
        expect(client.get_export("110")).to eq(JSON.parse(export_body.to_json))
        expect(stub).to have_been_requested.twice
      end

      it "raises an error when the export id is not a whole number" do
        [nil, "", "abc", "110/../1", "1.5", 1.5, -110, "110\n"].each do |export_id|
          expect {
            client.get_export(export_id)
          }.to raise_error(ArgumentError, "export_id must be a whole number")
        end
      end

      it "handles failures (404)" do
        stub_request(:get, api_uri('/v1/exports/110'))
          .to_return(status: 404, body: "not found", headers: {})

        expect { client.get_export(110) }.to(
          raise_error(Customerio::InvalidResponse) { |error|
            expect(error.message).to eq("not found")
            expect(error.code).to eq("404")
          }
        )
      end
    end

    describe "#download_export" do
      it "sends a GET request to the download path" do
        body = { url: "https://example.com/exports/110.csv" }

        stub = stub_request(:get, api_uri('/v1/exports/110/download'))
          .with(headers: get_request_headers)
          .to_return(status: 200, body: body.to_json, headers: {})

        expect(client.download_export(110)).to eq(JSON.parse(body.to_json))
        expect(client.download_export("110")).to eq(JSON.parse(body.to_json))
        expect(stub).to have_been_requested.twice
      end

      it "raises an error when the export id is not a whole number" do
        [nil, "", "abc", "110/../1", 1.5].each do |export_id|
          expect {
            client.download_export(export_id)
          }.to raise_error(ArgumentError, "export_id must be a whole number")
        end
      end

      it "handles an expired export (410)" do
        stub_request(:get, api_uri('/v1/exports/110/download'))
          .to_return(status: 410, body: "export expired", headers: {})

        expect { client.download_export(110) }.to(
          raise_error(Customerio::InvalidResponse) { |error|
            expect(error.message).to eq("export expired")
            expect(error.code).to eq("410")
          }
        )
      end
    end

    describe "#create_customers_export" do
      let(:filters) { { and: [{ segment: { id: 3 } }] } }

      it "sends a POST request with the filters" do
        stub = stub_request(:post, api_uri('/v1/exports/customers'))
          .with(headers: request_headers, body: json(filters: filters))
          .to_return(status: 200, body: export_body.to_json, headers: {})

        expect(client.create_customers_export(filters)).to eq(JSON.parse(export_body.to_json))
        client.create_customers_export(filters, nil)

        expect(stub).to have_been_requested.twice
      end

      it "sends the attributes when given" do
        stub = stub_request(:post, api_uri('/v1/exports/customers'))
          .with(headers: request_headers, body: json(filters: filters, attributes: ["email", "plan"]))
          .to_return(status: 200, body: export_body.to_json, headers: {})

        client.create_customers_export(filters, ["email", "plan"])

        expect(stub).to have_been_requested
      end

      it "raises an error when the filters are not a non-empty hash" do
        [nil, {}, [{ segment: { id: 3 } }], "segment=3"].each do |invalid|
          expect {
            client.create_customers_export(invalid)
          }.to raise_error(ArgumentError, "filters must be a non-empty hash")
        end
      end

      it "handles bad requests (400) with the meta shape" do
        stub_request(:post, api_uri('/v1/exports/customers'))
          .to_return(status: 400, body: { meta: { error: "example error" } }.to_json, headers: {})

        expect { client.create_customers_export(filters) }.to(
          raise_error(Customerio::InvalidResponse) { |error|
            expect(error.message).to eq("example error")
            expect(error.code).to eq("400")
          }
        )
      end
    end

    describe "#create_deliveries_export" do
      it "sends a POST request with one id" do
        stub = stub_request(:post, api_uri('/v1/exports/deliveries'))
          .with(headers: request_headers, body: json(campaign_id: 46))
          .to_return(status: 200, body: export_body.to_json, headers: {})

        expect(client.create_deliveries_export(campaign_id: 46)).to eq(JSON.parse(export_body.to_json))
        expect(stub).to have_been_requested
      end

      it "sends every field it knows, and no other keys" do
        fields = {
          newsletter_id: 999,
          campaign_id: 46,
          action_id: 77,
          template_id: 5,
          transactional_message_id: 22,
          start: 1517529600,
          end: 1517702400,
          attributes: ["email"],
          metric: "delivered",
          drafts: false,
        }
        stub = stub_request(:post, api_uri('/v1/exports/deliveries'))
          .with(headers: request_headers, body: json(fields))
          .to_return(status: 200, body: export_body.to_json, headers: {})

        client.create_deliveries_export(fields.merge(type: "email", trigger_id: 3))

        expect(stub).to have_been_requested
      end

      it "sends an empty body without options, and leaves out nil values" do
        stub = stub_request(:post, api_uri('/v1/exports/deliveries'))
          .with(headers: request_headers, body: "{}")
          .to_return(status: 200, body: export_body.to_json, headers: {})

        client.create_deliveries_export
        client.create_deliveries_export(newsletter_id: nil, drafts: nil)

        expect(stub).to have_been_requested.twice
      end

      it "raises an error when the options are not a hash" do
        [nil, 999, "campaign_id=46"].each do |invalid|
          expect {
            client.create_deliveries_export(invalid)
          }.to raise_error(ArgumentError, "options must be a hash")
        end
      end

      it "handles bad requests (400) with the meta shape" do
        stub_request(:post, api_uri('/v1/exports/deliveries'))
          .to_return(status: 400, body: { meta: { error: "maximum timespan is 1 year" } }.to_json, headers: {})

        expect { client.create_deliveries_export(start: 1, end: 1717200000) }.to(
          raise_error(Customerio::InvalidResponse) { |error|
            expect(error.message).to eq("maximum timespan is 1 year")
            expect(error.code).to eq("400")
          }
        )
      end
    end
  end

  context "objects" do
    def get_request_headers
      { 'Authorization': "Bearer #{app_key}", 'User-Agent': 'Customer.io Ruby Client/' + Customerio::VERSION }
    end

    describe "#list_object_types" do
      it "sends a GET request to the object types path" do
        body = {
          types: [
            {
              id: "1", name: "Companies", singular_name: "Company", slug: "companies",
              singular_slug: "company", enabled: true, icon: "building",
            },
          ],
        }

        stub = stub_request(:get, api_uri('/v1/object_types'))
          .with(headers: get_request_headers)
          .to_return(status: 200, body: body.to_json, headers: {})

        expect(client.list_object_types).to eq(JSON.parse(body.to_json))
        expect(stub).to have_been_requested
      end

      it "sends no body and no Content-Type" do
        stub_request(:get, api_uri('/v1/object_types'))
          .to_return(status: 200, body: { types: [] }.to_json, headers: {})

        client.list_object_types
        expect(
          a_request(:get, api_uri('/v1/object_types')).with { |request|
            request.body.nil? && !request.headers.key?("Content-Type")
          }
        ).to have_been_made
      end

      it "handles other failures (5xx)" do
        stub_request(:get, api_uri('/v1/object_types'))
          .to_return(status: 500, body: "Server unavailable", headers: {})

        expect { client.list_object_types }.to(
          raise_error(Customerio::InvalidResponse) { |error|
            expect(error.message).to eq("Server unavailable")
            expect(error.code).to eq("500")
          }
        )
      end
    end

    describe "#find_objects" do
      let(:filter) { { and: [{ object_attribute: { field: "plan", operator: "eq", value: "pro", type_id: "1" } }] } }
      let(:body) { { identifiers: [{ object_id: "acme", cio_object_id: "ob010101" }], ids: ["acme"], next: "MDox" } }

      it "sends a POST request with the object type id as a string" do
        stub = stub_request(:post, api_uri('/v1/objects'))
          .with(headers: request_headers, body: json(object_type_id: "1", filter: filter))
          .to_return(status: 200, body: body.to_json, headers: {})

        expect(client.find_objects(1, filter)).to eq(JSON.parse(body.to_json))
        expect(client.find_objects("1", filter)).to eq(JSON.parse(body.to_json))
        expect(stub).to have_been_requested.twice
      end

      it "sends start and limit as a query string" do
        stub = stub_request(:post, api_uri('/v1/objects'))
          .with(query: { start: "MDox", limit: "100" }, body: json(object_type_id: "2", filter: filter))
          .to_return(status: 200, body: body.to_json, headers: {})

        client.find_objects(2, filter, start: "MDox", limit: 100, id_type: "cio_object_id")

        expect(stub).to have_been_requested
      end

      it "raises an error when the object type id is not a whole number" do
        [nil, "", "abc", "1/../2", "1.5", 1.5, -1, "1\n"].each do |object_type_id|
          expect {
            client.find_objects(object_type_id, filter)
          }.to raise_error(ArgumentError, "object_type_id must be a whole number")
        end
      end

      it "raises an error when the filter is not a non-empty hash" do
        [nil, {}, [{ object_attribute: { field: "plan" } }], "plan=pro"].each do |invalid|
          expect {
            client.find_objects(1, invalid)
          }.to raise_error(ArgumentError, "filter must be a non-empty hash")
        end

        expect {
          client.find_objects(1, filter, "limit=1")
        }.to raise_error(ArgumentError, "options must be a hash")
      end

      it "handles bad requests (400) with the meta shape" do
        stub_request(:post, api_uri('/v1/objects'))
          .to_return(status: 400, body: { meta: { error: "filter is required" } }.to_json, headers: {})

        expect { client.find_objects(1, filter) }.to(
          raise_error(Customerio::InvalidResponse) { |error|
            expect(error.message).to eq("filter is required")
            expect(error.code).to eq("400")
          }
        )
      end
    end

    describe "#get_object_attributes" do
      let(:body) do
        {
          object: {
            object_type_id: "1",
            identifiers: { object_id: "acme", cio_object_id: "ob010101" },
            attributes: { name: "Acme" },
            timestamps: { name: 1700000000 },
          },
        }
      end

      it "sends a GET request to the attributes path" do
        stub = stub_request(:get, api_uri('/v1/objects/1/acme/attributes'))
          .with(headers: get_request_headers)
          .to_return(status: 200, body: body.to_json, headers: {})

        expect(client.get_object_attributes(1, "acme")).to eq(JSON.parse(body.to_json))
        expect(client.get_object_attributes("1", "acme")).to eq(JSON.parse(body.to_json))
        expect(stub).to have_been_requested.twice
      end

      it "escapes the object id and sends id_type" do
        stub = stub_request(:get, api_uri('/v1/objects/1/acme%2Finc%3F%2B/attributes'))
          .with(query: { id_type: "object_id" })
          .to_return(status: 200, body: body.to_json, headers: {})

        client.get_object_attributes(1, "acme/inc?+", id_type: "object_id", limit: 1)

        expect(stub).to have_been_requested
      end

      it "accepts an integer object id and a cio_object_id" do
        int_stub = stub_request(:get, api_uri('/v1/objects/1/42/attributes'))
          .to_return(status: 200, body: body.to_json, headers: {})
        cio_stub = stub_request(:get, api_uri('/v1/objects/1/ob010101/attributes'))
          .with(query: { id_type: "cio_object_id" })
          .to_return(status: 200, body: body.to_json, headers: {})

        client.get_object_attributes(1, 42)
        client.get_object_attributes(1, "ob010101", id_type: "cio_object_id")

        expect(int_stub).to have_been_requested
        expect(cio_stub).to have_been_requested
      end

      it "raises an error when an id is invalid" do
        [nil, "", "abc", "1/../2", 1.5, -1].each do |object_type_id|
          expect {
            client.get_object_attributes(object_type_id, "acme")
          }.to raise_error(ArgumentError, "object_type_id must be a whole number")
        end

        [nil, "", "  ", 1.5, :acme, ["acme"]].each do |object_id|
          expect {
            client.get_object_attributes(1, object_id)
          }.to raise_error(ArgumentError, "object_id must be a non-empty string or an integer")
        end

        expect {
          client.get_object_attributes(1, "acme", "id_type=object_id")
        }.to raise_error(ArgumentError, "options must be a hash")
      end

      it "handles failures (404)" do
        stub_request(:get, api_uri('/v1/objects/1/acme/attributes'))
          .to_return(status: 404, body: "not found", headers: {})

        expect { client.get_object_attributes(1, "acme") }.to(
          raise_error(Customerio::InvalidResponse) { |error|
            expect(error.message).to eq("not found")
            expect(error.code).to eq("404")
          }
        )
      end
    end

    describe "#get_object_relationships" do
      let(:body) do
        {
          cio_relationships: [{ object_type_id: "0", identifiers: { id: "5", cio_id: "a3000001" } }],
          next: "NTA=",
        }
      end

      it "sends a GET request to the relationships path" do
        stub = stub_request(:get, api_uri('/v1/objects/1/acme/relationships'))
          .with(headers: get_request_headers)
          .to_return(status: 200, body: body.to_json, headers: {})

        expect(client.get_object_relationships(1, "acme")).to eq(JSON.parse(body.to_json))
        expect(stub).to have_been_requested
      end

      it "sends id_type, start and limit as a query string" do
        stub = stub_request(:get, api_uri('/v1/objects/1/ob010101/relationships'))
          .with(query: { id_type: "cio_object_id", start: "NTA=", limit: "5" })
          .to_return(status: 200, body: body.to_json, headers: {})

        client.get_object_relationships("1", "ob010101", id_type: "cio_object_id", start: "NTA=", limit: 5, sort: "desc")

        expect(stub).to have_been_requested
      end

      it "raises an error when an id is invalid" do
        expect {
          client.get_object_relationships("abc", "acme")
        }.to raise_error(ArgumentError, "object_type_id must be a whole number")

        expect {
          client.get_object_relationships(1, " ")
        }.to raise_error(ArgumentError, "object_id must be a non-empty string or an integer")
      end

      it "handles bad requests (400) with the meta shape" do
        stub_request(:get, api_uri('/v1/objects/1/acme/relationships?id_type=email'))
          .to_return(status: 400, body: { meta: { error: "invalid value for id_type parameter" } }.to_json, headers: {})

        expect { client.get_object_relationships(1, "acme", id_type: "email") }.to(
          raise_error(Customerio::InvalidResponse) { |error|
            expect(error.message).to eq("invalid value for id_type parameter")
            expect(error.code).to eq("400")
          }
        )
      end
    end
  end

  context "activities" do
    def get_request_headers
      { 'Authorization': "Bearer #{app_key}", 'User-Agent': 'Customer.io Ruby Client/' + Customerio::VERSION }
    end

    describe "#list_activities" do
      let(:body) do
        {
          activities: [
            {
              id: "01AB", type: "event", name: "purchase", timestamp: 1520467200,
              customer_id: "5", customer_identifiers: { id: "5", cio_id: "a3000001" }, data: {},
            },
          ],
          next: "MTIz",
        }
      end

      it "sends a GET request to the activities path with no query string" do
        stub = stub_request(:get, api_uri('/v1/activities'))
          .with(headers: get_request_headers)
          .to_return(status: 200, body: body.to_json, headers: {})

        expect(client.list_activities).to eq(JSON.parse(body.to_json))
        expect(client.list_activities({})).to eq(JSON.parse(body.to_json))
        expect(stub).to have_been_requested.twice
      end

      it "sends no body and no Content-Type" do
        stub_request(:get, api_uri('/v1/activities'))
          .to_return(status: 200, body: { activities: [], next: "" }.to_json, headers: {})

        client.list_activities
        expect(
          a_request(:get, api_uri('/v1/activities')).with { |request|
            request.body.nil? && !request.headers.key?("Content-Type")
          }
        ).to have_been_made
      end

      it "sends every filter it knows as a query string" do
        stub = stub_request(:get, api_uri('/v1/activities'))
          .with(
            headers: get_request_headers,
            query: {
              start: "MTIz", limit: "2", type: "event", name: "purchase", deleted: "true",
              customer_id: "person+1@example.com", id_type: "email",
            },
          )
          .to_return(status: 200, body: body.to_json, headers: {})

        client.list_activities(
          start: "MTIz", limit: 2, type: "event", name: "purchase", deleted: true,
          customer_id: "person+1@example.com", id_type: "email",
        )

        expect(stub).to have_been_requested
      end

      it "escapes the customer id in the query string" do
        stub = stub_request(:get, api_uri('/v1/activities?customer_id=person%2B1%40example.com&id_type=email'))
          .to_return(status: 200, body: body.to_json, headers: {})

        client.list_activities(customer_id: "person+1@example.com", id_type: "email")

        expect(stub).to have_been_requested
      end

      it "sends deleted false as false, and an Integer customer id as given" do
        stub = stub_request(:get, api_uri('/v1/activities'))
          .with(query: { deleted: "false", customer_id: "5" })
          .to_return(status: 200, body: body.to_json, headers: {})

        client.list_activities(deleted: false, customer_id: 5)

        expect(stub).to have_been_requested
      end

      it "leaves out options that are nil and keys it doesn't know" do
        stub = stub_request(:get, api_uri('/v1/activities?limit=10'))
          .to_return(status: 200, body: body.to_json, headers: {})

        client.list_activities(start: nil, limit: 10, sort: "asc", object_type_id: 1, "type" => "event")

        expect(stub).to have_been_requested
      end

      it "raises an error when options is not a hash" do
        expect {
          client.list_activities("type=event")
        }.to raise_error(ArgumentError, "options must be a hash")
      end

      it "handles bad requests (400) with the meta shape" do
        stub_request(:get, api_uri('/v1/activities?name=purchase'))
          .to_return(status: 400, body: { meta: { error: "invalid name" } }.to_json, headers: {})

        expect { client.list_activities(name: "purchase") }.to(
          raise_error(Customerio::InvalidResponse) { |error|
            expect(error.message).to eq("invalid name")
            expect(error.code).to eq("400")
          }
        )
      end
    end
  end

  context "messages" do
    def get_request_headers
      { 'Authorization': "Bearer #{app_key}", 'User-Agent': 'Customer.io Ruby Client/' + Customerio::VERSION }
    end

    let(:message_id) { "ag1q6QWq6QUBAAF4_CGoeVX7mFkDbRFu7ek=" }
    let(:message) do
      {
        id: "ag1q6QWq6QUBAAF4_CGoeVX7mFkDbRFu7ek=", action_id: 215, campaign_id: 23, customer_id: "5",
        recipient: "person@example.com", subject: "Hello", metrics: { sent: 1619137768 }, created: 1619137767,
        type: "email", forgotten: false,
      }
    end

    describe "#list_messages" do
      let(:body) { { messages: [message], next: "djJmb28=" } }

      it "sends a GET request to the messages path with no query string" do
        stub = stub_request(:get, api_uri('/v1/messages'))
          .with(headers: get_request_headers)
          .to_return(status: 200, body: body.to_json, headers: {})

        expect(client.list_messages).to eq(JSON.parse(body.to_json))
        expect(client.list_messages({})).to eq(JSON.parse(body.to_json))
        expect(stub).to have_been_requested.twice
      end

      it "sends no body and no Content-Type" do
        stub_request(:get, api_uri('/v1/messages'))
          .to_return(status: 200, body: { messages: [], next: "" }.to_json, headers: {})

        client.list_messages
        expect(
          a_request(:get, api_uri('/v1/messages')).with { |request|
            request.body.nil? && !request.headers.key?("Content-Type")
          }
        ).to have_been_made
      end

      it "sends every filter it knows as a query string" do
        stub = stub_request(:get, api_uri('/v1/messages'))
          .with(
            headers: get_request_headers,
            query: {
              start: "djJmb28=", limit: "2", type: "email", metric: "delivered", drafts: "true",
              campaign_id: "23", newsletter_id: "7", action_id: "215", start_ts: "1717200000",
              end_ts: "1719800000", get_tracked_responses: "true",
            },
          )
          .to_return(status: 200, body: body.to_json, headers: {})

        client.list_messages(
          start: "djJmb28=", limit: 2, type: "email", metric: "delivered", drafts: true,
          campaign_id: 23, newsletter_id: 7, action_id: 215, start_ts: 1717200000,
          end_ts: 1719800000, get_tracked_responses: true,
        )

        expect(stub).to have_been_requested
      end

      it "escapes the start cursor in the query string" do
        stub = stub_request(:get, api_uri('/v1/messages?start=djJ%2Bmb28%3D'))
          .to_return(status: 200, body: body.to_json, headers: {})

        client.list_messages(start: "djJ+mb28=")

        expect(stub).to have_been_requested
      end

      it "sends drafts and get_tracked_responses false as false" do
        stub = stub_request(:get, api_uri('/v1/messages?drafts=false&get_tracked_responses=false'))
          .to_return(status: 200, body: body.to_json, headers: {})

        client.list_messages(drafts: false, get_tracked_responses: false)

        expect(stub).to have_been_requested
      end

      it "leaves out options that are nil and keys it doesn't know" do
        stub = stub_request(:get, api_uri('/v1/messages?limit=10'))
          .to_return(status: 200, body: body.to_json, headers: {})

        client.list_messages(
          start: nil, limit: 10, state: "sent", transactional_id: 3, associations: true, "type" => "email",
        )

        expect(stub).to have_been_requested
      end

      it "raises an error when options is not a hash" do
        expect {
          client.list_messages("type=email")
        }.to raise_error(ArgumentError, "options must be a hash")
      end

      it "handles bad requests (400) with the meta shape" do
        stub_request(:get, api_uri('/v1/messages?campaign_id=23&newsletter_id=7'))
          .to_return(status: 400, body: { meta: { error: "must only specify one" } }.to_json, headers: {})

        expect { client.list_messages(campaign_id: 23, newsletter_id: 7) }.to(
          raise_error(Customerio::InvalidResponse) { |error|
            expect(error.message).to eq("must only specify one")
            expect(error.code).to eq("400")
          }
        )
      end
    end

    describe "#get_message" do
      let(:body) { { message: message } }

      it "sends a GET request to the message path with the id escaped" do
        stub = stub_request(:get, api_uri('/v1/messages/ag1q6QWq6QUBAAF4_CGoeVX7mFkDbRFu7ek%3D'))
          .with(headers: get_request_headers)
          .to_return(status: 200, body: body.to_json, headers: {})

        expect(client.get_message(message_id)).to eq(JSON.parse(body.to_json))
        expect(client.get_message(message_id, {})).to eq(JSON.parse(body.to_json))
        expect(stub).to have_been_requested.twice
      end

      it "escapes slashes and plus signs in the id" do
        stub = stub_request(:get, api_uri('/v1/messages/ab%2Fcd%2Bef%3D'))
          .to_return(status: 200, body: body.to_json, headers: {})

        client.get_message("ab/cd+ef=")

        expect(stub).to have_been_requested
      end

      it "sends get_tracked_responses as true or false, and no other keys" do
        yes = stub_request(:get, api_uri('/v1/messages/ag1q6QWq6QUBAAF4_CGoeVX7mFkDbRFu7ek%3D?get_tracked_responses=true'))
          .to_return(status: 200, body: body.to_json, headers: {})
        no = stub_request(:get, api_uri('/v1/messages/ag1q6QWq6QUBAAF4_CGoeVX7mFkDbRFu7ek%3D?get_tracked_responses=false'))
          .to_return(status: 200, body: body.to_json, headers: {})

        client.get_message(message_id, get_tracked_responses: true, archived_message: true, associations: true)
        client.get_message(message_id, get_tracked_responses: false)

        expect(yes).to have_been_requested
        expect(no).to have_been_requested
      end

      it "raises an error when the message id is missing or not a string" do
        [nil, "", "  ", 123].each do |bad_id|
          expect {
            client.get_message(bad_id)
          }.to raise_error(ArgumentError, "message_id must be a non-empty string")
        end
      end

      it "raises an error when options is not a hash" do
        expect {
          client.get_message(message_id, "get_tracked_responses=true")
        }.to raise_error(ArgumentError, "options must be a hash")
      end

      it "handles a missing message (404)" do
        stub_request(:get, api_uri('/v1/messages/ag1q6QWq6QUBAAF4_CGoeVX7mFkDbRFu7ek%3D'))
          .to_return(status: 404, body: { meta: { error: "not found" } }.to_json, headers: {})

        expect { client.get_message(message_id) }.to(
          raise_error(Customerio::InvalidResponse) { |error| expect(error.code).to eq("404") }
        )
      end
    end

    describe "#get_archived_message" do
      let(:body) do
        { archived_message: { id: "ag1q6QWq6QUBAAF4_CGoeVX7mFkDbRFu7ek=", recipient: "person@example.com", subject: "Hello", body: "<p>Hi</p>" } }
      end

      it "sends a GET request to the archived message path with the id escaped" do
        stub = stub_request(:get, api_uri('/v1/messages/ag1q6QWq6QUBAAF4_CGoeVX7mFkDbRFu7ek%3D/archived_message'))
          .with(headers: get_request_headers)
          .to_return(status: 200, body: body.to_json, headers: {})

        expect(client.get_archived_message(message_id)).to eq(JSON.parse(body.to_json))
        expect(stub).to have_been_requested
      end

      it "escapes slashes in the id" do
        stub = stub_request(:get, api_uri('/v1/messages/ab%2Fcd/archived_message'))
          .to_return(status: 200, body: body.to_json, headers: {})

        client.get_archived_message("ab/cd")

        expect(stub).to have_been_requested
      end

      it "raises an error when the message id is missing or not a string" do
        [nil, "", 123].each do |bad_id|
          expect {
            client.get_archived_message(bad_id)
          }.to raise_error(ArgumentError, "message_id must be a non-empty string")
        end
      end

      it "handles the daily limit (429)" do
        stub_request(:get, api_uri('/v1/messages/ag1q6QWq6QUBAAF4_CGoeVX7mFkDbRFu7ek%3D/archived_message'))
          .to_return(status: 429, body: "rate limited", headers: {})

        expect { client.get_archived_message(message_id) }.to(
          raise_error(Customerio::InvalidResponse) { |error|
            expect(error.code).to eq("429")
            expect(error.message).to eq("rate limited")
          }
        )
      end
    end
  end

  context "snippets" do
    def get_request_headers
      { 'Authorization': "Bearer #{app_key}", 'User-Agent': 'Customer.io Ruby Client/' + Customerio::VERSION }
    end

    let(:snippet) { { name: "footer", value: "<p>{{ customer.first_name }}, thanks for reading</p>", updated_at: 1582500000 } }

    describe "#list_snippets" do
      it "sends a GET request to the snippets path" do
        body = { snippets: [snippet] }

        stub = stub_request(:get, api_uri('/v1/snippets'))
          .with(headers: get_request_headers)
          .to_return(status: 200, body: body.to_json, headers: {})

        expect(client.list_snippets).to eq(JSON.parse(body.to_json))
        expect(stub).to have_been_requested
      end

      it "sends no body and no Content-Type" do
        stub_request(:get, api_uri('/v1/snippets'))
          .to_return(status: 200, body: { snippets: [] }.to_json, headers: {})

        client.list_snippets

        expect(
          a_request(:get, api_uri('/v1/snippets')).with { |request|
            request.body.nil? && !request.headers.key?("Content-Type")
          }
        ).to have_been_made
      end

      it "handles other failures (5xx)" do
        stub_request(:get, api_uri('/v1/snippets'))
          .to_return(status: 500, body: "Server unavailable", headers: {})

        expect { client.list_snippets }.to(
          raise_error(Customerio::InvalidResponse) { |error|
            expect(error.message).to eq("Server unavailable")
            expect(error.code).to eq("500")
          }
        )
      end
    end

    describe "#create_snippet" do
      it "sends a POST request with the name and value at the top level" do
        stub = stub_request(:post, api_uri('/v1/snippets'))
          .with(headers: request_headers, body: json(name: snippet[:name], value: snippet[:value]))
          .to_return(status: 200, body: { snippet: snippet }.to_json, headers: {})

        expect(client.create_snippet(snippet[:name], snippet[:value])).to eq(JSON.parse({ snippet: snippet }.to_json))
        expect(stub).to have_been_requested
      end

      it "raises an error when the name or value is not a non-empty string" do
        [nil, "", "  ", 4, :footer].each do |bad|
          expect {
            client.create_snippet(bad, "value")
          }.to raise_error(ArgumentError, "name must be a non-empty string")

          expect {
            client.create_snippet("footer", bad)
          }.to raise_error(ArgumentError, "value must be a non-empty string")
        end
      end

      it "handles a refused create (422)" do
        refusal = { detail: "A snippet with that name already exists", source: { pointer: "/name" }, status: "422" }
        body = { errors: [refusal] }.to_json
        stub_request(:post, api_uri('/v1/snippets'))
          .to_return(status: 422, body: body, headers: {})

        expect { client.create_snippet("footer", "value") }.to(
          raise_error(Customerio::InvalidResponse) { |error|
            expect(error.message).to eq(body)
            expect(error.code).to eq("422")
          }
        )
      end
    end

    describe "#update_snippet" do
      it "sends a PUT request with the name and value at the top level" do
        stub = stub_request(:put, api_uri('/v1/snippets'))
          .with(headers: request_headers, body: json(name: snippet[:name], value: snippet[:value]))
          .to_return(status: 200, body: { snippet: snippet }.to_json, headers: {})

        expect(client.update_snippet(snippet[:name], snippet[:value])).to eq(JSON.parse({ snippet: snippet }.to_json))
        expect(stub).to have_been_requested
      end

      it "raises an error when the name or value is not a non-empty string" do
        [nil, "", "  ", 4, :footer].each do |bad|
          expect {
            client.update_snippet(bad, "value")
          }.to raise_error(ArgumentError, "name must be a non-empty string")

          expect {
            client.update_snippet("footer", bad)
          }.to raise_error(ArgumentError, "value must be a non-empty string")
        end
      end

      it "handles bad requests (400)" do
        stub_request(:put, api_uri('/v1/snippets'))
          .to_return(status: 400, body: "malformed request", headers: {})

        expect { client.update_snippet("footer", "value") }.to(
          raise_error(Customerio::InvalidResponse) { |error|
            expect(error.message).to eq("malformed request")
            expect(error.code).to eq("400")
          }
        )
      end
    end

    describe "#delete_snippet" do
      it "sends a DELETE request to the snippet path and returns nil on 204" do
        stub = stub_request(:delete, api_uri('/v1/snippets/footer'))
          .with(headers: get_request_headers)
          .to_return(status: 204, body: "", headers: {})

        expect(client.delete_snippet("footer")).to be_nil
        expect(stub).to have_been_requested
      end

      it "sends no body and no Content-Type" do
        stub_request(:delete, api_uri('/v1/snippets/footer'))
          .to_return(status: 204, body: "", headers: {})

        client.delete_snippet("footer")

        expect(
          a_request(:delete, api_uri('/v1/snippets/footer')).with { |request|
            request.body.nil? && !request.headers.key?("Content-Type")
          }
        ).to have_been_made
      end

      it "escapes the name in the path" do
        stub = stub_request(:delete, api_uri('/v1/snippets/order%20footer%2Fv2%3F'))
          .to_return(status: 204, body: "", headers: {})

        client.delete_snippet("order footer/v2?")

        expect(stub).to have_been_requested
      end

      it "raises an error when the name is not a non-empty string" do
        [nil, "", "  ", 4, :footer].each do |bad|
          expect {
            client.delete_snippet(bad)
          }.to raise_error(ArgumentError, "name must be a non-empty string")
        end
      end

      it "handles a snippet in use (400)" do
        body = { errors: [{ detail: "unable to delete snippet in use", status: "400" }] }.to_json
        stub_request(:delete, api_uri('/v1/snippets/footer'))
          .to_return(status: 400, body: body, headers: {})

        expect { client.delete_snippet("footer") }.to(
          raise_error(Customerio::InvalidResponse) { |error|
            expect(error.message).to eq("unable to delete snippet in use")
            expect(error.code).to eq("400")
          }
        )
      end

      it "handles a missing snippet (404)" do
        stub_request(:delete, api_uri('/v1/snippets/footer'))
          .to_return(status: 404, body: "Not Found", headers: {})

        expect { client.delete_snippet("footer") }.to(
          raise_error(Customerio::InvalidResponse) { |error|
            expect(error.code).to eq("404")
          }
        )
      end
    end
  end

  context "reporting webhooks" do
    def get_request_headers
      { 'Authorization': "Bearer #{app_key}", 'User-Agent': 'Customer.io Ruby Client/' + Customerio::VERSION }
    end

    let(:webhook_input) do
      { name: "Deliveries", endpoint: "https://example.com/webhook", events: ["email_delivered", "email_bounced"] }
    end

    let(:webhook) do
      {
        type: "webhook",
        id: 4,
        name: "Deliveries",
        endpoint: "https://example.com/webhook",
        events: ["email_bounced", "email_delivered"],
        disabled: false,
        full_resolution: false,
        with_content: false,
      }
    end

    describe "#list_reporting_webhooks" do
      it "sends a GET request to the reporting webhooks path" do
        body = { reporting_webhooks: [webhook] }

        stub = stub_request(:get, api_uri('/v1/reporting_webhooks'))
          .with(headers: get_request_headers)
          .to_return(status: 200, body: body.to_json, headers: {})

        expect(client.list_reporting_webhooks).to eq(JSON.parse(body.to_json))
        expect(stub).to have_been_requested
      end

      it "sends no body and no Content-Type" do
        stub_request(:get, api_uri('/v1/reporting_webhooks'))
          .to_return(status: 200, body: { reporting_webhooks: nil }.to_json, headers: {})

        expect(client.list_reporting_webhooks).to eq({ "reporting_webhooks" => nil })
        expect(
          a_request(:get, api_uri('/v1/reporting_webhooks')).with { |request|
            request.body.nil? && !request.headers.key?("Content-Type")
          }
        ).to have_been_made
      end

      it "handles other failures (5xx)" do
        stub_request(:get, api_uri('/v1/reporting_webhooks'))
          .to_return(status: 500, body: "Server unavailable", headers: {})

        expect { client.list_reporting_webhooks }.to(
          raise_error(Customerio::InvalidResponse) { |error|
            expect(error.message).to eq("Server unavailable")
            expect(error.code).to eq("500")
          }
        )
      end
    end

    describe "#create_reporting_webhook" do
      it "sends a POST request with the webhook at the top level" do
        stub = stub_request(:post, api_uri('/v1/reporting_webhooks'))
          .with(headers: request_headers, body: json(webhook_input))
          .to_return(status: 200, body: webhook.to_json, headers: {})

        expect(client.create_reporting_webhook(webhook_input)).to eq(JSON.parse(webhook.to_json))
        expect(stub).to have_been_requested
      end

      it "sends every field as given" do
        input = webhook_input.merge(disabled: true, full_resolution: true, with_content: true)
        stub = stub_request(:post, api_uri('/v1/reporting_webhooks'))
          .with(body: json(input))
          .to_return(status: 200, body: webhook.to_json, headers: {})

        client.create_reporting_webhook(input)

        expect(stub).to have_been_requested
      end

      it "accepts string keys" do
        input = JSON.parse(webhook_input.to_json)
        stub = stub_request(:post, api_uri('/v1/reporting_webhooks'))
          .with(body: json(webhook_input))
          .to_return(status: 200, body: webhook.to_json, headers: {})

        client.create_reporting_webhook(input)

        expect(stub).to have_been_requested
      end

      it "raises an error when the webhook is not a hash" do
        [nil, "webhook", [webhook_input]].each do |bad|
          expect {
            client.create_reporting_webhook(bad)
          }.to raise_error(ArgumentError, "webhook must be a hash")
        end
      end

      it "raises an error when the endpoint is not a non-empty string" do
        [nil, "", "  ", 4, :endpoint].each do |bad|
          expect {
            client.create_reporting_webhook(webhook_input.merge(endpoint: bad))
          }.to raise_error(ArgumentError, "endpoint must be a non-empty string")
        end

        expect {
          client.create_reporting_webhook(webhook_input.except(:endpoint))
        }.to raise_error(ArgumentError, "endpoint must be a non-empty string")
      end

      it "handles bad requests (400)" do
        body = { errors: [{ detail: "You cannot enable a webhook without selecting any events", status: "400" }] }
        stub_request(:post, api_uri('/v1/reporting_webhooks'))
          .to_return(status: 400, body: body.to_json, headers: {})

        expect { client.create_reporting_webhook(webhook_input.merge(events: [])) }.to(
          raise_error(Customerio::InvalidResponse) { |error|
            expect(error.message).to eq("You cannot enable a webhook without selecting any events")
            expect(error.code).to eq("400")
          }
        )
      end
    end

    describe "#get_reporting_webhook" do
      it "sends a GET request to the webhook path" do
        stub = stub_request(:get, api_uri('/v1/reporting_webhooks/4'))
          .with(headers: get_request_headers)
          .to_return(status: 200, body: webhook.to_json, headers: {})

        expect(client.get_reporting_webhook(4)).to eq(JSON.parse(webhook.to_json))
        expect(client.get_reporting_webhook("4")).to eq(JSON.parse(webhook.to_json))
        expect(stub).to have_been_requested.twice
      end

      it "raises an error when the webhook id is not a whole number" do
        [nil, "", "abc", "4/../1", "1.5", 1.5, -4, "4\n"].each do |webhook_id|
          expect {
            client.get_reporting_webhook(webhook_id)
          }.to raise_error(ArgumentError, "webhook_id must be a whole number")
        end
      end

      it "handles failures (404)" do
        stub_request(:get, api_uri('/v1/reporting_webhooks/4'))
          .to_return(status: 404, body: "not found", headers: {})

        expect { client.get_reporting_webhook(4) }.to(
          raise_error(Customerio::InvalidResponse) { |error|
            expect(error.message).to eq("not found")
            expect(error.code).to eq("404")
          }
        )
      end
    end

    describe "#update_reporting_webhook" do
      it "sends a PUT request with only the fields given" do
        stub = stub_request(:put, api_uri('/v1/reporting_webhooks/4'))
          .with(headers: request_headers, body: json(disabled: true))
          .to_return(status: 200, body: webhook.merge(disabled: true).to_json, headers: {})

        expect(client.update_reporting_webhook(4, { disabled: true })).to eq(JSON.parse(webhook.merge(disabled: true).to_json))
        expect(stub).to have_been_requested
      end

      it "raises an error when the webhook id is not a whole number" do
        [nil, "", "abc", "4/../1", "1.5", 1.5, -4, "4\n"].each do |webhook_id|
          expect {
            client.update_reporting_webhook(webhook_id, { disabled: true })
          }.to raise_error(ArgumentError, "webhook_id must be a whole number")
        end
      end

      it "raises an error when the updates are not a hash" do
        [nil, "disabled", [{ disabled: true }]].each do |bad|
          expect {
            client.update_reporting_webhook(4, bad)
          }.to raise_error(ArgumentError, "updates must be a hash")
        end
      end

      it "handles failures (404)" do
        stub_request(:put, api_uri('/v1/reporting_webhooks/4'))
          .to_return(status: 404, body: "not found", headers: {})

        expect { client.update_reporting_webhook(4, { disabled: true }) }.to(
          raise_error(Customerio::InvalidResponse) { |error|
            expect(error.message).to eq("not found")
            expect(error.code).to eq("404")
          }
        )
      end
    end

    describe "#delete_reporting_webhook" do
      it "sends a DELETE request to the webhook path and returns nil on 204" do
        stub = stub_request(:delete, api_uri('/v1/reporting_webhooks/4'))
          .with(headers: get_request_headers)
          .to_return(status: 204, body: "", headers: {})

        expect(client.delete_reporting_webhook(4)).to be_nil
        expect(client.delete_reporting_webhook("4")).to be_nil
        expect(stub).to have_been_requested.twice
      end

      it "sends no body and no Content-Type" do
        stub_request(:delete, api_uri('/v1/reporting_webhooks/4'))
          .to_return(status: 204, body: "", headers: {})

        client.delete_reporting_webhook(4)

        expect(
          a_request(:delete, api_uri('/v1/reporting_webhooks/4')).with { |request|
            request.body.nil? && !request.headers.key?("Content-Type")
          }
        ).to have_been_made
      end

      it "raises an error when the webhook id is not a whole number" do
        [nil, "", "abc", "4/../1", "1.5", 1.5, -4, "4\n"].each do |webhook_id|
          expect {
            client.delete_reporting_webhook(webhook_id)
          }.to raise_error(ArgumentError, "webhook_id must be a whole number")
        end
      end

      it "handles failures (404)" do
        stub_request(:delete, api_uri('/v1/reporting_webhooks/4'))
          .to_return(status: 404, body: "not found", headers: {})

        expect { client.delete_reporting_webhook(4) }.to(
          raise_error(Customerio::InvalidResponse) { |error|
            expect(error.code).to eq("404")
          }
        )
      end
    end
  end

  context "campaigns" do
    def get_request_headers
      { 'Authorization': "Bearer #{app_key}", 'User-Agent': 'Customer.io Ruby Client/' + Customerio::VERSION }
    end

    let(:campaign_body) do
      {
        campaign: {
          id: 3,
          deduplicate_id: "3:1520467200",
          name: "Onboarding",
          type: "segment",
          created: 1520467200,
          updated: 1520467200,
          active: true,
          state: "running",
          actions: [{ id: 7 }],
          tags: [],
        },
      }
    end

    let(:action_body) do
      {
        action: {
          id: 7,
          campaign_id: 3,
          name: "Welcome email",
          type: "email",
          language: "",
          subject: "Welcome",
          body: "<p>Hi</p>",
        },
      }
    end

    let(:metrics_body) { { metric: { series: { sent: [1, 2], delivered: [1, 2] } } } }
    let(:links_body) { { links: [{ link: { id: 1, href: "https://example.com" }, metric: { series: { clicked: [1] } } }] } }

    describe "#list_campaigns" do
      it "sends a GET request to the campaigns path" do
        body = { campaigns: [campaign_body[:campaign]] }

        stub_request(:get, api_uri('/v1/campaigns'))
          .with(headers: get_request_headers)
          .to_return(status: 200, body: body.to_json, headers: {})

        expect(client.list_campaigns).to eq(JSON.parse(body.to_json))
      end

      it "sends no body and no Content-Type" do
        stub_request(:get, api_uri('/v1/campaigns'))
          .to_return(status: 200, body: { campaigns: [] }.to_json, headers: {})

        client.list_campaigns

        expect(
          a_request(:get, api_uri('/v1/campaigns')).with { |request|
            request.body.nil? && !request.headers.key?("Content-Type")
          }
        ).to have_been_made
      end

      it "handles other failures (5xx)" do
        stub_request(:get, api_uri('/v1/campaigns'))
          .to_return(status: 500, body: "Server unavailable", headers: {})

        expect { client.list_campaigns }.to(
          raise_error(Customerio::InvalidResponse) { |error|
            expect(error.message).to eq("Server unavailable")
            expect(error.code).to eq("500")
          }
        )
      end
    end

    describe "#get_campaign" do
      it "sends a GET request to the campaign path" do
        stub = stub_request(:get, api_uri('/v1/campaigns/3'))
          .with(headers: get_request_headers)
          .to_return(status: 200, body: campaign_body.to_json, headers: {})

        expect(client.get_campaign(3)).to eq(JSON.parse(campaign_body.to_json))
        expect(client.get_campaign("3")).to eq(JSON.parse(campaign_body.to_json))
        expect(stub).to have_been_requested.twice
      end

      it "raises an error when the campaign id is not a whole number" do
        [nil, "", "abc", "3/../1", "1.5", 1.5, -3, "3\n"].each do |campaign_id|
          expect {
            client.get_campaign(campaign_id)
          }.to raise_error(ArgumentError, "campaign_id must be a whole number")
        end
      end

      it "handles bad requests (400) with the errors shape" do
        err_json = { errors: [{ detail: "example error", status: "400" }] }.to_json

        stub_request(:get, api_uri('/v1/campaigns/3'))
          .to_return(status: 400, body: err_json, headers: {})

        expect { client.get_campaign(3) }.to(
          raise_error(Customerio::InvalidResponse) { |error|
            expect(error.message).to eq("example error")
            expect(error.code).to eq("400")
          }
        )
      end

      it "handles failures (404)" do
        stub_request(:get, api_uri('/v1/campaigns/3'))
          .to_return(status: 404, body: "not found", headers: {})

        expect { client.get_campaign(3) }.to(
          raise_error(Customerio::InvalidResponse) { |error|
            expect(error.message).to eq("not found")
            expect(error.code).to eq("404")
          }
        )
      end
    end

    describe "#get_campaign_actions" do
      it "sends a GET request to the actions path" do
        body = { actions: [action_body[:action]] }

        stub = stub_request(:get, api_uri('/v1/campaigns/3/actions'))
          .with(headers: get_request_headers)
          .to_return(status: 200, body: body.to_json, headers: {})

        expect(client.get_campaign_actions(3)).to eq(JSON.parse(body.to_json))
        expect(client.get_campaign_actions("3", {})).to eq(JSON.parse(body.to_json))
        expect(stub).to have_been_requested.twice
      end

      it "sends start, limit and sort as a query string, drops other keys and returns next" do
        body = { actions: [action_body[:action]], next: "MTA=" }

        stub = stub_request(:get, api_uri('/v1/campaigns/3/actions'))
          .with(headers: get_request_headers, query: { start: "MTA=", limit: "1", sort: "desc" })
          .to_return(status: 200, body: body.to_json, headers: {})

        page = client.get_campaign_actions(3, start: "MTA=", limit: 1, sort: "desc", metric: "sent")

        expect(stub).to have_been_requested
        expect(page["next"]).to eq("MTA=")
      end

      it "does not send nil values" do
        stub = stub_request(:get, api_uri('/v1/campaigns/3/actions'))
          .with(headers: get_request_headers, query: { limit: "2" })
          .to_return(status: 200, body: { actions: [] }.to_json, headers: {})

        client.get_campaign_actions(3, start: nil, limit: 2, sort: nil)

        expect(stub).to have_been_requested
      end

      it "sends start alone when only start is given" do
        stub = stub_request(:get, api_uri('/v1/campaigns/3/actions'))
          .with(headers: get_request_headers, query: { start: "MTA=" })
          .to_return(status: 200, body: { actions: [] }.to_json, headers: {})

        client.get_campaign_actions(3, start: "MTA=")

        expect(stub).to have_been_requested
      end

      it "raises an error when an argument is invalid" do
        expect {
          client.get_campaign_actions("abc")
        }.to raise_error(ArgumentError, "campaign_id must be a whole number")

        expect {
          client.get_campaign_actions(3, "limit=1")
        }.to raise_error(ArgumentError, "options must be a hash")
      end
    end

    describe "#get_campaign_action" do
      it "sends a GET request to the action path" do
        stub = stub_request(:get, api_uri('/v1/campaigns/3/actions/7'))
          .with(headers: get_request_headers)
          .to_return(status: 200, body: action_body.to_json, headers: {})

        expect(client.get_campaign_action(3, 7)).to eq(JSON.parse(action_body.to_json))
        expect(client.get_campaign_action("3", "7")).to eq(JSON.parse(action_body.to_json))
        expect(stub).to have_been_requested.twice
      end

      it "raises an error when an id is not a whole number" do
        expect {
          client.get_campaign_action("abc", 7)
        }.to raise_error(ArgumentError, "campaign_id must be a whole number")

        [nil, "", "7/../1", 1.5, -7].each do |action_id|
          expect {
            client.get_campaign_action(3, action_id)
          }.to raise_error(ArgumentError, "action_id must be a whole number")
        end
      end

      it "handles failures (404)" do
        stub_request(:get, api_uri('/v1/campaigns/3/actions/7'))
          .to_return(status: 404, body: "not found", headers: {})

        expect { client.get_campaign_action(3, 7) }.to(
          raise_error(Customerio::InvalidResponse) { |error|
            expect(error.code).to eq("404")
          }
        )
      end
    end

    describe "#get_campaign_action_language" do
      it "sends a GET request to the language path" do
        stub_request(:get, api_uri('/v1/campaigns/3/actions/7/language/fr'))
          .with(headers: get_request_headers)
          .to_return(status: 200, body: action_body.to_json, headers: {})

        expect(client.get_campaign_action_language(3, 7, "fr")).to eq(JSON.parse(action_body.to_json))
      end

      it "escapes the language" do
        stub = stub_request(:get, api_uri('/v1/campaigns/3/actions/7/language/x%2F..%3Fa%20b'))
          .to_return(status: 200, body: action_body.to_json, headers: {})

        client.get_campaign_action_language(3, 7, "x/..?a b")

        expect(stub).to have_been_requested
      end

      it "asks for the default language when the language is empty" do
        stub = stub_request(:get, api_uri('/v1/campaigns/3/actions/7/language/'))
          .to_return(status: 200, body: action_body.to_json, headers: {})

        client.get_campaign_action_language(3, 7, "")

        expect(stub).to have_been_requested
      end

      it "raises an error when an argument is invalid" do
        expect {
          client.get_campaign_action_language("abc", 7, "fr")
        }.to raise_error(ArgumentError, "campaign_id must be a whole number")

        expect {
          client.get_campaign_action_language(3, "abc", "fr")
        }.to raise_error(ArgumentError, "action_id must be a whole number")

        [nil, :fr, 1].each do |language|
          expect {
            client.get_campaign_action_language(3, 7, language)
          }.to raise_error(ArgumentError, "language must be a string")
        end
      end
    end

    describe "#get_campaign_action_metrics" do
      it "sends a GET request to the action metrics path with no query string" do
        stub = stub_request(:get, api_uri('/v1/campaigns/3/actions/7/metrics'))
          .with(headers: get_request_headers)
          .to_return(status: 200, body: metrics_body.to_json, headers: {})

        expect(client.get_campaign_action_metrics(3, 7)).to eq(JSON.parse(metrics_body.to_json))

        expect(stub).to have_been_requested
      end

      it "sends version, start, end, res and tz as a query string" do
        stub = stub_request(:get, api_uri('/v1/campaigns/3/actions/7/metrics'))
          .with(query: {
            version: "2", start: "1735718400", end: "1735804800", res: "hours", tz: "America/New_York",
          })
          .to_return(status: 200, body: metrics_body.to_json, headers: {})

        client.get_campaign_action_metrics(
          3, 7,
          version: "2", start: 1735718400, end: 1735804800, res: "hours", tz: "America/New_York",
          type: "email", period: "days", steps: 7, unique: true,
        )

        expect(stub).to have_been_requested
      end

      it "raises an error when an argument is invalid" do
        expect {
          client.get_campaign_action_metrics(3, "abc")
        }.to raise_error(ArgumentError, "action_id must be a whole number")

        expect {
          client.get_campaign_action_metrics(3, 7, "version=2")
        }.to raise_error(ArgumentError, "options must be a hash")
      end
    end

    describe "#get_campaign_action_metrics_links" do
      it "sends a GET request to the action link metrics path" do
        stub_request(:get, api_uri('/v1/campaigns/3/actions/7/metrics/links'))
          .with(headers: get_request_headers)
          .to_return(status: 200, body: links_body.to_json, headers: {})

        expect(client.get_campaign_action_metrics_links(3, 7)).to eq(JSON.parse(links_body.to_json))
      end

      it "sends period, steps and unique as a query string" do
        stub = stub_request(:get, api_uri('/v1/campaigns/3/actions/7/metrics/links'))
          .with(query: { period: "days", steps: "7", unique: "true" })
          .to_return(status: 200, body: links_body.to_json, headers: {})

        client.get_campaign_action_metrics_links(3, 7, period: "days", steps: 7, type: "email", unique: true)

        expect(stub).to have_been_requested
      end

      it "raises an error when the campaign id is not a whole number" do
        expect {
          client.get_campaign_action_metrics_links("abc", 7)
        }.to raise_error(ArgumentError, "campaign_id must be a whole number")
      end
    end

    describe "#get_campaign_metrics" do
      it "sends a GET request to the metrics path" do
        stub_request(:get, api_uri('/v1/campaigns/3/metrics'))
          .with(headers: get_request_headers)
          .to_return(status: 200, body: metrics_body.to_json, headers: {})

        expect(client.get_campaign_metrics(3)).to eq(JSON.parse(metrics_body.to_json))
      end

      it "sends version, start, end, res, tz and type as a query string" do
        stub = stub_request(:get, api_uri('/v1/campaigns/3/metrics'))
          .with(query: {
            version: "2", start: "1735718400", end: "1735804800", res: "days", tz: "Europe/Paris", type: "push",
          })
          .to_return(status: 200, body: metrics_body.to_json, headers: {})

        client.get_campaign_metrics(
          3,
          version: 2, start: 1735718400, end: 1735804800, res: "days", tz: "Europe/Paris", type: "push",
          period: "months", steps: 3, unique: true,
        )

        expect(stub).to have_been_requested
      end

      it "raises an error when the campaign id is not a whole number" do
        expect {
          client.get_campaign_metrics("abc")
        }.to raise_error(ArgumentError, "campaign_id must be a whole number")
      end
    end

    describe "#get_campaign_metrics_links" do
      it "sends a GET request to the link metrics path" do
        stub_request(:get, api_uri('/v1/campaigns/3/metrics/links'))
          .with(headers: get_request_headers)
          .to_return(status: 200, body: links_body.to_json, headers: {})

        expect(client.get_campaign_metrics_links(3)).to eq(JSON.parse(links_body.to_json))
      end

      it "sends period, steps and unique as a query string" do
        stub = stub_request(:get, api_uri('/v1/campaigns/3/metrics/links'))
          .with(query: { period: "weeks", steps: "4", unique: "false" })
          .to_return(status: 200, body: links_body.to_json, headers: {})

        client.get_campaign_metrics_links(3, period: "weeks", steps: 4, unique: false, type: "email")

        expect(stub).to have_been_requested
      end
    end

    describe "#get_campaign_journey_metrics" do
      let(:window) { { start: 1735718400, end: 1736323200, resolution: "days" } }
      let(:journey_body) { { journey_metric: { started: [3, 1], messaged: [2, 1], converted: [1, 0] } } }

      it "sends a GET request with start, end and resolution as a query string" do
        stub = stub_request(:get, api_uri('/v1/campaigns/3/journey_metrics'))
          .with(headers: get_request_headers, query: { start: "1735718400", end: "1736323200", resolution: "days" })
          .to_return(status: 200, body: journey_body.to_json, headers: {})

        expect(client.get_campaign_journey_metrics(3, window)).to eq(JSON.parse(journey_body.to_json))
        expect(client.get_campaign_journey_metrics("3", window.merge(start: "1735718400", res: "x"))).to(
          eq(JSON.parse(journey_body.to_json))
        )
        expect(stub).to have_been_requested.twice
      end

      it "raises an error when start, end or resolution is missing or invalid" do
        [nil, "", "abc", 1.5, -1].each do |value|
          expect {
            client.get_campaign_journey_metrics(3, window.merge(start: value))
          }.to raise_error(ArgumentError, "start must be a whole number")

          expect {
            client.get_campaign_journey_metrics(3, window.merge(end: value))
          }.to raise_error(ArgumentError, "end must be a whole number")
        end

        [nil, "", "  ", :days].each do |resolution|
          expect {
            client.get_campaign_journey_metrics(3, window.merge(resolution: resolution))
          }.to raise_error(ArgumentError, "resolution must be a non-empty string")
        end

        expect {
          client.get_campaign_journey_metrics(3, window.except(:end))
        }.to raise_error(ArgumentError, "end must be a whole number")
      end

      it "raises an error when an argument is not the right kind" do
        expect {
          client.get_campaign_journey_metrics("abc", window)
        }.to raise_error(ArgumentError, "campaign_id must be a whole number")

        expect {
          client.get_campaign_journey_metrics(3, nil)
        }.to raise_error(ArgumentError, "options must be a hash")

        expect {
          client.get_campaign_journey_metrics(3, "start=1&end=2&resolution=days")
        }.to raise_error(ArgumentError, "options must be a hash")
      end

      it "handles bad requests (400) with the errors shape" do
        stub_request(:get, api_uri('/v1/campaigns/3/journey_metrics'))
          .with(query: hash_including({}))
          .to_return(status: 400, body: { errors: [{ detail: "invalid resolution value" }] }.to_json, headers: {})

        expect { client.get_campaign_journey_metrics(3, window.merge(resolution: "minutes")) }.to(
          raise_error(Customerio::InvalidResponse) { |error|
            expect(error.message).to eq("invalid resolution value")
            expect(error.code).to eq("400")
          }
        )
      end
    end

    describe "#get_campaign_messages" do
      let(:messages_body) { { messages: [{ id: "abc", type: "email", campaign_id: 3 }], next: "def" } }

      it "sends a GET request to the messages path" do
        stub = stub_request(:get, api_uri('/v1/campaigns/3/messages'))
          .with(headers: get_request_headers)
          .to_return(status: 200, body: messages_body.to_json, headers: {})

        expect(client.get_campaign_messages(3)).to eq(JSON.parse(messages_body.to_json))
        expect(client.get_campaign_messages("3", {})).to eq(JSON.parse(messages_body.to_json))
        expect(stub).to have_been_requested.twice
      end

      it "sends the filters it knows as a query string" do
        stub = stub_request(:get, api_uri('/v1/campaigns/3/messages'))
          .with(query: {
            start: "abc", limit: "10", type: "email", metric: "delivered", drafts: "true",
            start_ts: "1700000000", end_ts: "1700086400", get_tracked_responses: "true",
          })
          .to_return(status: 200, body: messages_body.to_json, headers: {})

        client.get_campaign_messages(
          3,
          start: "abc", limit: 10, type: "email", metric: "delivered", drafts: true, state: "sent",
          start_ts: 1700000000, end_ts: 1700086400, get_tracked_responses: true,
          campaign_id: 4, action_id: 7,
        )

        expect(stub).to have_been_requested
      end

      it "sends drafts and get_tracked_responses false as false, and leaves out nil options" do
        stub = stub_request(:get, api_uri('/v1/campaigns/3/messages?drafts=false&get_tracked_responses=false'))
          .to_return(status: 200, body: messages_body.to_json, headers: {})

        client.get_campaign_messages(3, drafts: false, get_tracked_responses: false, start: nil)

        expect(stub).to have_been_requested
      end

      it "raises an error when an argument is invalid" do
        expect {
          client.get_campaign_messages("abc")
        }.to raise_error(ArgumentError, "campaign_id must be a whole number")

        expect {
          client.get_campaign_messages(3, "limit=10")
        }.to raise_error(ArgumentError, "options must be a hash")
      end
    end

    describe "#update_campaign_action" do
      let(:data) { { subject: "Welcome aboard", body: "<p>Hello</p>" } }

      it "sends a PUT request with the data to the action path" do
        stub = stub_request(:put, api_uri('/v1/campaigns/3/actions/7'))
          .with(headers: request_headers, body: data)
          .to_return(status: 200, body: action_body.to_json, headers: {})

        expect(client.update_campaign_action(3, 7, data)).to eq(JSON.parse(action_body.to_json))
        expect(client.update_campaign_action("3", "7", data)).to eq(JSON.parse(action_body.to_json))
        expect(stub).to have_been_requested.twice
      end

      it "sends only the fields given" do
        stub = stub_request(:put, api_uri('/v1/campaigns/3/actions/7'))
          .with(body: { sending_state: "draft" })
          .to_return(status: 200, body: action_body.to_json, headers: {})

        client.update_campaign_action(3, 7, sending_state: "draft")

        expect(stub).to have_been_requested
      end

      it "raises an error when an argument is invalid" do
        [nil, "", "abc", "3/../1", 1.5, -3].each do |campaign_id|
          expect {
            client.update_campaign_action(campaign_id, 7, data)
          }.to raise_error(ArgumentError, "campaign_id must be a whole number")
        end

        expect {
          client.update_campaign_action(3, "7/..", data)
        }.to raise_error(ArgumentError, "action_id must be a whole number")

        [nil, "body", []].each do |bad|
          expect {
            client.update_campaign_action(3, 7, bad)
          }.to raise_error(ArgumentError, "data must be a hash")
        end
      end

      it "handles bad requests (400) with the errors shape" do
        err_json = { errors: [{ detail: "example error", status: "400" }] }.to_json

        stub_request(:put, api_uri('/v1/campaigns/3/actions/7'))
          .with(body: data)
          .to_return(status: 400, body: err_json, headers: {})

        expect { client.update_campaign_action(3, 7, data) }.to(
          raise_error(Customerio::InvalidResponse) { |error|
            expect(error.message).to eq("example error")
            expect(error.code).to eq("400")
          }
        )
      end

      it "handles conflicts (409)" do
        stub_request(:put, api_uri('/v1/campaigns/3/actions/7'))
          .with(body: data)
          .to_return(status: 409, body: "conflict", headers: {})

        expect { client.update_campaign_action(3, 7, data) }.to(
          raise_error(Customerio::InvalidResponse) { |error|
            expect(error.code).to eq("409")
          }
        )
      end
    end

    describe "#update_campaign_action_language" do
      let(:data) { { subject: "Bienvenue", body: "<p>Bonjour</p>" } }

      it "sends a PUT request with the data to the language path" do
        stub_request(:put, api_uri('/v1/campaigns/3/actions/7/language/fr'))
          .with(headers: request_headers, body: data)
          .to_return(status: 200, body: action_body.to_json, headers: {})

        expect(client.update_campaign_action_language(3, 7, "fr", data)).to eq(JSON.parse(action_body.to_json))
      end

      it "escapes the language" do
        stub = stub_request(:put, api_uri('/v1/campaigns/3/actions/7/language/x%2F..%3Fa%20b'))
          .with(body: data)
          .to_return(status: 200, body: action_body.to_json, headers: {})

        client.update_campaign_action_language(3, 7, "x/..?a b", data)

        expect(stub).to have_been_requested
      end

      it "updates the default language when the language is empty" do
        stub = stub_request(:put, api_uri('/v1/campaigns/3/actions/7/language/'))
          .with(body: data)
          .to_return(status: 200, body: action_body.to_json, headers: {})

        client.update_campaign_action_language(3, 7, "", data)

        expect(stub).to have_been_requested
      end

      it "raises an error when an argument is invalid" do
        expect {
          client.update_campaign_action_language("abc", 7, "fr", data)
        }.to raise_error(ArgumentError, "campaign_id must be a whole number")

        expect {
          client.update_campaign_action_language(3, nil, "fr", data)
        }.to raise_error(ArgumentError, "action_id must be a whole number")

        [nil, :fr, 1].each do |language|
          expect {
            client.update_campaign_action_language(3, 7, language, data)
          }.to raise_error(ArgumentError, "language must be a string")
        end

        expect {
          client.update_campaign_action_language(3, 7, "fr", nil)
        }.to raise_error(ArgumentError, "data must be a hash")
      end
    end
  end

  context "newsletters" do
    def get_request_headers
      { 'Authorization': "Bearer #{app_key}", 'User-Agent': 'Customer.io Ruby Client/' + Customerio::VERSION }
    end

    let(:newsletter_body) do
      {
        newsletter: {
          id: 5,
          deduplicate_id: "5:1520467200",
          name: "Weekly update",
          type: "email",
          content_ids: [11, 12],
          send_state: "sent",
          sent_at: 1520467200,
          scheduled_at: nil,
          created: 1520467200,
          updated: 1520467200,
          tags: [],
        },
      }
    end

    let(:content_body) do
      {
        content: {
          id: 11,
          newsletter_id: 5,
          name: "Variant A",
          type: "email",
          language: "",
          subject: "This week",
          body: "<p>Hi</p>",
        },
      }
    end

    let(:metrics_body) { { metric: { series: { sent: [1, 2], delivered: [1, 2] } } } }
    let(:links_body) { { links: [{ link: { id: 1, href: "https://example.com" }, metric: { series: { clicked: [1] } } }] } }

    describe "#list_newsletters" do
      it "sends a GET request to the newsletters path with no query string" do
        body = { newsletters: [newsletter_body[:newsletter]], next: "NQ==" }

        stub = stub_request(:get, api_uri('/v1/newsletters'))
          .with(headers: get_request_headers)
          .to_return(status: 200, body: body.to_json, headers: {})

        expect(client.list_newsletters).to eq(JSON.parse(body.to_json))
        expect(client.list_newsletters({})).to eq(JSON.parse(body.to_json))
        expect(stub).to have_been_requested.twice
      end

      it "sends no body and no Content-Type" do
        stub_request(:get, api_uri('/v1/newsletters'))
          .to_return(status: 200, body: { newsletters: [] }.to_json, headers: {})

        client.list_newsletters

        expect(
          a_request(:get, api_uri('/v1/newsletters')).with { |request|
            request.body.nil? && !request.headers.key?("Content-Type")
          }
        ).to have_been_made
      end

      it "sends start, limit and sort as a query string, drops other keys and nil values" do
        stub = stub_request(:get, api_uri('/v1/newsletters'))
          .with(headers: get_request_headers, query: { start: "NQ==", limit: "2", sort: "desc" })
          .to_return(status: 200, body: { newsletters: [], next: "" }.to_json, headers: {})

        client.list_newsletters(start: "NQ==", limit: 2, sort: "desc", type: "email", metric: "sent")
        client.list_newsletters(start: "NQ==", limit: 2, sort: "desc", state: nil)

        expect(stub).to have_been_requested.twice
      end

      it "raises an error when options is not a hash" do
        expect {
          client.list_newsletters("limit=2")
        }.to raise_error(ArgumentError, "options must be a hash")
      end

      it "handles other failures (5xx)" do
        stub_request(:get, api_uri('/v1/newsletters'))
          .to_return(status: 500, body: "Server unavailable", headers: {})

        expect { client.list_newsletters }.to(
          raise_error(Customerio::InvalidResponse) { |error|
            expect(error.message).to eq("Server unavailable")
            expect(error.code).to eq("500")
          }
        )
      end
    end

    describe "#get_newsletter" do
      it "sends a GET request to the newsletter path" do
        stub = stub_request(:get, api_uri('/v1/newsletters/5'))
          .with(headers: get_request_headers)
          .to_return(status: 200, body: newsletter_body.to_json, headers: {})

        expect(client.get_newsletter(5)).to eq(JSON.parse(newsletter_body.to_json))
        expect(client.get_newsletter("5")).to eq(JSON.parse(newsletter_body.to_json))
        expect(stub).to have_been_requested.twice
      end

      it "raises an error when the newsletter id is not a whole number" do
        [nil, "", "abc", "5/../1", "1.5", 1.5, -5, "5\n"].each do |newsletter_id|
          expect {
            client.get_newsletter(newsletter_id)
          }.to raise_error(ArgumentError, "newsletter_id must be a whole number")
        end
      end

      it "handles failures (404)" do
        stub_request(:get, api_uri('/v1/newsletters/5'))
          .to_return(status: 404, body: "not found", headers: {})

        expect { client.get_newsletter(5) }.to(
          raise_error(Customerio::InvalidResponse) { |error|
            expect(error.message).to eq("not found")
            expect(error.code).to eq("404")
          }
        )
      end
    end

    describe "#get_newsletter_contents" do
      it "sends a GET request to the contents path" do
        body = { contents: [content_body[:content]] }

        stub = stub_request(:get, api_uri('/v1/newsletters/5/contents'))
          .with(headers: get_request_headers)
          .to_return(status: 200, body: body.to_json, headers: {})

        expect(client.get_newsletter_contents(5)).to eq(JSON.parse(body.to_json))
        expect(client.get_newsletter_contents("5")).to eq(JSON.parse(body.to_json))
        expect(stub).to have_been_requested.twice
      end

      it "raises an error when the newsletter id is not a whole number" do
        expect {
          client.get_newsletter_contents("abc")
        }.to raise_error(ArgumentError, "newsletter_id must be a whole number")
      end
    end

    describe "#get_newsletter_content" do
      it "sends a GET request to the content path" do
        stub = stub_request(:get, api_uri('/v1/newsletters/5/contents/11'))
          .with(headers: get_request_headers)
          .to_return(status: 200, body: content_body.to_json, headers: {})

        expect(client.get_newsletter_content(5, 11)).to eq(JSON.parse(content_body.to_json))
        expect(client.get_newsletter_content("5", "11")).to eq(JSON.parse(content_body.to_json))
        expect(stub).to have_been_requested.twice
      end

      it "raises an error when an id is not a whole number" do
        expect {
          client.get_newsletter_content("abc", 11)
        }.to raise_error(ArgumentError, "newsletter_id must be a whole number")

        [nil, "", "11/../1", 1.5, -11].each do |content_id|
          expect {
            client.get_newsletter_content(5, content_id)
          }.to raise_error(ArgumentError, "content_id must be a whole number")
        end
      end

      it "handles failures (404)" do
        stub_request(:get, api_uri('/v1/newsletters/5/contents/11'))
          .to_return(status: 404, body: "not found", headers: {})

        expect { client.get_newsletter_content(5, 11) }.to(
          raise_error(Customerio::InvalidResponse) { |error|
            expect(error.code).to eq("404")
          }
        )
      end
    end

    describe "#get_newsletter_language" do
      it "sends a GET request to the language path" do
        stub_request(:get, api_uri('/v1/newsletters/5/language/fr'))
          .with(headers: get_request_headers)
          .to_return(status: 200, body: content_body.to_json, headers: {})

        expect(client.get_newsletter_language(5, "fr")).to eq(JSON.parse(content_body.to_json))
      end

      it "escapes the language" do
        stub = stub_request(:get, api_uri('/v1/newsletters/5/language/x%2F..%3Fa%20b'))
          .to_return(status: 200, body: content_body.to_json, headers: {})

        client.get_newsletter_language(5, "x/..?a b")

        expect(stub).to have_been_requested
      end

      it "asks for the default language when the language is empty" do
        stub = stub_request(:get, api_uri('/v1/newsletters/5/language/'))
          .to_return(status: 200, body: content_body.to_json, headers: {})

        client.get_newsletter_language(5, "")

        expect(stub).to have_been_requested
      end

      it "raises an error when an argument is invalid" do
        expect {
          client.get_newsletter_language("abc", "fr")
        }.to raise_error(ArgumentError, "newsletter_id must be a whole number")

        [nil, :fr, 1].each do |language|
          expect {
            client.get_newsletter_language(5, language)
          }.to raise_error(ArgumentError, "language must be a string")
        end
      end

      it "handles bad requests (400) with the errors shape" do
        err_json = { errors: [{ detail: "newsletter 5 does not have de language variant", status: "400" }] }.to_json

        stub_request(:get, api_uri('/v1/newsletters/5/language/de'))
          .to_return(status: 400, body: err_json, headers: {})

        expect { client.get_newsletter_language(5, "de") }.to(
          raise_error(Customerio::InvalidResponse) { |error|
            expect(error.message).to eq("newsletter 5 does not have de language variant")
            expect(error.code).to eq("400")
          }
        )
      end
    end

    describe "#get_newsletter_metrics" do
      it "sends a GET request to the metrics path with no query string" do
        stub = stub_request(:get, api_uri('/v1/newsletters/5/metrics'))
          .with(headers: get_request_headers)
          .to_return(status: 200, body: metrics_body.to_json, headers: {})

        expect(client.get_newsletter_metrics(5)).to eq(JSON.parse(metrics_body.to_json))

        expect(stub).to have_been_requested
      end

      it "sends period and steps as a query string" do
        stub = stub_request(:get, api_uri('/v1/newsletters/5/metrics'))
          .with(query: { period: "days", steps: "7" })
          .to_return(status: 200, body: metrics_body.to_json, headers: {})

        client.get_newsletter_metrics(5, period: "days", steps: 7, type: "email", unique: true)

        expect(stub).to have_been_requested
      end

      it "raises an error when an argument is invalid" do
        expect {
          client.get_newsletter_metrics("abc")
        }.to raise_error(ArgumentError, "newsletter_id must be a whole number")

        expect {
          client.get_newsletter_metrics(5, "period=days")
        }.to raise_error(ArgumentError, "options must be a hash")
      end
    end

    describe "#get_newsletter_metrics_links" do
      it "sends a GET request to the link metrics path" do
        stub_request(:get, api_uri('/v1/newsletters/5/metrics/links'))
          .with(headers: get_request_headers)
          .to_return(status: 200, body: links_body.to_json, headers: {})

        expect(client.get_newsletter_metrics_links(5)).to eq(JSON.parse(links_body.to_json))
      end

      it "sends period, steps and unique as a query string" do
        stub = stub_request(:get, api_uri('/v1/newsletters/5/metrics/links'))
          .with(query: { period: "weeks", steps: "4", unique: "false" })
          .to_return(status: 200, body: links_body.to_json, headers: {})

        client.get_newsletter_metrics_links(5, period: "weeks", steps: 4, unique: false, type: "email")

        expect(stub).to have_been_requested
      end

      it "raises an error when the newsletter id is not a whole number" do
        expect {
          client.get_newsletter_metrics_links("abc")
        }.to raise_error(ArgumentError, "newsletter_id must be a whole number")
      end
    end

    describe "#get_newsletter_content_metrics" do
      it "sends a GET request to the content metrics path" do
        stub = stub_request(:get, api_uri('/v1/newsletters/5/contents/11/metrics'))
          .with(headers: get_request_headers)
          .to_return(status: 200, body: metrics_body.to_json, headers: {})

        expect(client.get_newsletter_content_metrics(5, 11)).to eq(JSON.parse(metrics_body.to_json))
        expect(client.get_newsletter_content_metrics("5", "11", {})).to eq(JSON.parse(metrics_body.to_json))
        expect(stub).to have_been_requested.twice
      end

      it "sends period and steps as a query string" do
        stub = stub_request(:get, api_uri('/v1/newsletters/5/contents/11/metrics'))
          .with(query: { period: "hours", steps: "12" })
          .to_return(status: 200, body: metrics_body.to_json, headers: {})

        client.get_newsletter_content_metrics(5, 11, period: "hours", steps: 12, type: "push")

        expect(stub).to have_been_requested
      end

      it "raises an error when an argument is invalid" do
        expect {
          client.get_newsletter_content_metrics("abc", 11)
        }.to raise_error(ArgumentError, "newsletter_id must be a whole number")

        expect {
          client.get_newsletter_content_metrics(5, "abc")
        }.to raise_error(ArgumentError, "content_id must be a whole number")

        expect {
          client.get_newsletter_content_metrics(5, 11, "period=days")
        }.to raise_error(ArgumentError, "options must be a hash")
      end
    end

    describe "#get_newsletter_content_metrics_links" do
      it "sends a GET request to the content link metrics path" do
        stub_request(:get, api_uri('/v1/newsletters/5/contents/11/metrics/links'))
          .with(headers: get_request_headers)
          .to_return(status: 200, body: links_body.to_json, headers: {})

        expect(client.get_newsletter_content_metrics_links(5, 11)).to eq(JSON.parse(links_body.to_json))
      end

      it "sends period, steps and unique as a query string, drops other keys" do
        stub = stub_request(:get, api_uri('/v1/newsletters/5/contents/11/metrics/links'))
          .with(query: { period: "months", steps: "3", unique: "true" })
          .to_return(status: 200, body: links_body.to_json, headers: {})

        client.get_newsletter_content_metrics_links(5, 11, period: "months", steps: 3, type: "email", unique: true)

        expect(stub).to have_been_requested
      end

      it "sends unique false as false" do
        stub = stub_request(:get, api_uri('/v1/newsletters/5/contents/11/metrics/links'))
          .with(query: { unique: "false" })
          .to_return(status: 200, body: links_body.to_json, headers: {})

        client.get_newsletter_content_metrics_links(5, 11, unique: false)

        expect(stub).to have_been_requested
      end

      it "does not send nil values" do
        stub = stub_request(:get, api_uri('/v1/newsletters/5/contents/11/metrics/links'))
          .with(query: { steps: "12" })
          .to_return(status: 200, body: links_body.to_json, headers: {})

        client.get_newsletter_content_metrics_links(5, 11, period: nil, steps: 12, unique: nil)

        expect(stub).to have_been_requested
      end

      it "raises an error when an id is not a whole number" do
        expect {
          client.get_newsletter_content_metrics_links("abc", 11)
        }.to raise_error(ArgumentError, "newsletter_id must be a whole number")

        expect {
          client.get_newsletter_content_metrics_links(5, nil)
        }.to raise_error(ArgumentError, "content_id must be a whole number")
      end
    end

    describe "#get_newsletter_messages" do
      let(:messages_body) { { messages: [{ id: "abc", type: "email", newsletter_id: 5 }], next: "def" } }

      it "sends a GET request to the messages path" do
        stub = stub_request(:get, api_uri('/v1/newsletters/5/messages'))
          .with(headers: get_request_headers)
          .to_return(status: 200, body: messages_body.to_json, headers: {})

        expect(client.get_newsletter_messages(5)).to eq(JSON.parse(messages_body.to_json))
        expect(client.get_newsletter_messages("5", {})).to eq(JSON.parse(messages_body.to_json))
        expect(stub).to have_been_requested.twice
      end

      it "sends the filters it knows as a query string" do
        stub = stub_request(:get, api_uri('/v1/newsletters/5/messages'))
          .with(query: {
            start: "abc", limit: "10", metric: "delivered",
            start_ts: "1700000000", end_ts: "1700086400", get_tracked_responses: "true",
          })
          .to_return(status: 200, body: messages_body.to_json, headers: {})

        client.get_newsletter_messages(
          5,
          start: "abc", limit: 10, metric: "delivered", type: "email", drafts: true, state: "sent",
          start_ts: 1700000000, end_ts: 1700086400, get_tracked_responses: true, newsletter_id: 6,
        )

        expect(stub).to have_been_requested
      end

      it "sends get_tracked_responses false as false, and leaves out nil options" do
        stub = stub_request(:get, api_uri('/v1/newsletters/5/messages?get_tracked_responses=false'))
          .to_return(status: 200, body: messages_body.to_json, headers: {})

        client.get_newsletter_messages(5, get_tracked_responses: false, start: nil)

        expect(stub).to have_been_requested
      end

      it "raises an error when an argument is invalid" do
        expect {
          client.get_newsletter_messages("abc")
        }.to raise_error(ArgumentError, "newsletter_id must be a whole number")

        expect {
          client.get_newsletter_messages(5, "limit=10")
        }.to raise_error(ArgumentError, "options must be a hash")
      end
    end

    describe "#get_newsletter_test_groups" do
      let(:test_groups_body) do
        { test_groups: [{ id: 1, name: "A", label: "Variant A", winner: false, content_ids: [11, 12] }] }
      end

      it "sends a GET request to the test groups path" do
        stub = stub_request(:get, api_uri('/v1/newsletters/5/test_groups'))
          .with(headers: get_request_headers)
          .to_return(status: 200, body: test_groups_body.to_json, headers: {})

        expect(client.get_newsletter_test_groups(5)).to eq(JSON.parse(test_groups_body.to_json))
        expect(client.get_newsletter_test_groups("5")).to eq(JSON.parse(test_groups_body.to_json))
        expect(stub).to have_been_requested.twice
      end

      it "raises an error when the newsletter id is not a whole number" do
        [nil, "", "abc", "5/../1", 1.5, -5].each do |newsletter_id|
          expect {
            client.get_newsletter_test_groups(newsletter_id)
          }.to raise_error(ArgumentError, "newsletter_id must be a whole number")
        end
      end

      it "handles not found (404)" do
        stub_request(:get, api_uri('/v1/newsletters/5/test_groups'))
          .to_return(status: 404, body: "not found", headers: {})

        expect { client.get_newsletter_test_groups(5) }.to(
          raise_error(Customerio::InvalidResponse) { |error|
            expect(error.code).to eq("404")
          }
        )
      end
    end

    describe "#get_newsletter_test_group_language" do
      it "sends a GET request to the test group language path" do
        stub = stub_request(:get, api_uri('/v1/newsletters/5/test_group/1/language/fr'))
          .with(headers: get_request_headers)
          .to_return(status: 200, body: content_body.to_json, headers: {})

        expect(client.get_newsletter_test_group_language(5, 1, "fr")).to eq(JSON.parse(content_body.to_json))
        expect(client.get_newsletter_test_group_language("5", "1", "fr")).to eq(JSON.parse(content_body.to_json))
        expect(stub).to have_been_requested.twice
      end

      it "accepts test group 0" do
        stub = stub_request(:get, api_uri('/v1/newsletters/5/test_group/0/language/fr'))
          .to_return(status: 200, body: content_body.to_json, headers: {})

        client.get_newsletter_test_group_language(5, 0, "fr")

        expect(stub).to have_been_requested
      end

      it "escapes the language" do
        stub = stub_request(:get, api_uri('/v1/newsletters/5/test_group/1/language/x%2F..%3Fa%20b'))
          .to_return(status: 200, body: content_body.to_json, headers: {})

        client.get_newsletter_test_group_language(5, 1, "x/..?a b")

        expect(stub).to have_been_requested
      end

      it "asks for the default language when the language is empty" do
        stub = stub_request(:get, api_uri('/v1/newsletters/5/test_group/1/language/'))
          .to_return(status: 200, body: content_body.to_json, headers: {})

        client.get_newsletter_test_group_language(5, 1, "")

        expect(stub).to have_been_requested
      end

      it "raises an error when an argument is invalid" do
        expect {
          client.get_newsletter_test_group_language("abc", 1, "fr")
        }.to raise_error(ArgumentError, "newsletter_id must be a whole number")

        [nil, "", "abc", "1/../2", 1.5, -1].each do |test_group_id|
          expect {
            client.get_newsletter_test_group_language(5, test_group_id, "fr")
          }.to raise_error(ArgumentError, "test_group_id must be a whole number")
        end

        [nil, :fr, 1].each do |language|
          expect {
            client.get_newsletter_test_group_language(5, 1, language)
          }.to raise_error(ArgumentError, "language must be a string")
        end
      end

      it "handles bad requests (400) with the errors shape" do
        err_json = { errors: [{ detail: "newsletter 5 test group 1 does not have de language variant", status: "400" }] }.to_json

        stub_request(:get, api_uri('/v1/newsletters/5/test_group/1/language/de'))
          .to_return(status: 400, body: err_json, headers: {})

        expect { client.get_newsletter_test_group_language(5, 1, "de") }.to(
          raise_error(Customerio::InvalidResponse) { |error|
            expect(error.message).to eq("newsletter 5 test group 1 does not have de language variant")
            expect(error.code).to eq("400")
          }
        )
      end
    end

    describe "#update_newsletter_content" do
      let(:data) { { subject: "This week", body: "<p>Hello</p>" } }

      it "sends a PUT request with the data to the content path" do
        stub = stub_request(:put, api_uri('/v1/newsletters/5/contents/11'))
          .with(headers: request_headers, body: data)
          .to_return(status: 200, body: content_body.to_json, headers: {})

        expect(client.update_newsletter_content(5, 11, data)).to eq(JSON.parse(content_body.to_json))
        expect(client.update_newsletter_content("5", "11", data)).to eq(JSON.parse(content_body.to_json))
        expect(stub).to have_been_requested.twice
      end

      it "sends only the fields given" do
        stub = stub_request(:put, api_uri('/v1/newsletters/5/contents/11'))
          .with(body: { subject: "New subject" })
          .to_return(status: 200, body: content_body.to_json, headers: {})

        client.update_newsletter_content(5, 11, subject: "New subject")

        expect(stub).to have_been_requested
      end

      it "raises an error when an argument is invalid" do
        [nil, "", "abc", "5/../1", 1.5, -5].each do |newsletter_id|
          expect {
            client.update_newsletter_content(newsletter_id, 11, data)
          }.to raise_error(ArgumentError, "newsletter_id must be a whole number")
        end

        expect {
          client.update_newsletter_content(5, "11/..", data)
        }.to raise_error(ArgumentError, "content_id must be a whole number")

        [nil, "body", []].each do |bad|
          expect {
            client.update_newsletter_content(5, 11, bad)
          }.to raise_error(ArgumentError, "data must be a hash")
        end
      end

      it "handles bad requests (400) with the errors shape" do
        err_json = { errors: [{ detail: "cannot edit content of a sent newsletter", status: "400" }] }.to_json

        stub_request(:put, api_uri('/v1/newsletters/5/contents/11'))
          .with(body: data)
          .to_return(status: 400, body: err_json, headers: {})

        expect { client.update_newsletter_content(5, 11, data) }.to(
          raise_error(Customerio::InvalidResponse) { |error|
            expect(error.message).to eq("cannot edit content of a sent newsletter")
            expect(error.code).to eq("400")
          }
        )
      end
    end

    describe "#create_newsletter_language" do
      let(:data) { { language: "fr", subject: "Cette semaine", body: "<p>Bonjour</p>" } }

      it "sends a POST request with the data to the language path" do
        stub = stub_request(:post, api_uri('/v1/newsletters/5/language'))
          .with(headers: request_headers, body: data)
          .to_return(status: 200, body: newsletter_body.to_json, headers: {})

        expect(client.create_newsletter_language(5, data)).to eq(JSON.parse(newsletter_body.to_json))
        expect(client.create_newsletter_language("5", data)).to eq(JSON.parse(newsletter_body.to_json))
        expect(stub).to have_been_requested.twice
      end

      it "sends the data as given" do
        stub = stub_request(:post, api_uri('/v1/newsletters/5/language'))
          .with(body: { language: "de" })
          .to_return(status: 200, body: newsletter_body.to_json, headers: {})

        client.create_newsletter_language(5, language: "de")

        expect(stub).to have_been_requested
      end

      it "raises an error when an argument is invalid" do
        [nil, "", "abc", "5/../1", 1.5, -5].each do |newsletter_id|
          expect {
            client.create_newsletter_language(newsletter_id, data)
          }.to raise_error(ArgumentError, "newsletter_id must be a whole number")
        end

        [nil, "fr", []].each do |bad|
          expect {
            client.create_newsletter_language(5, bad)
          }.to raise_error(ArgumentError, "data must be a hash")
        end
      end

      it "handles validation errors (422)" do
        err_json = { errors: [{ detail: "language is required", status: "422" }] }.to_json

        stub_request(:post, api_uri('/v1/newsletters/5/language'))
          .to_return(status: 422, body: err_json, headers: {})

        expect { client.create_newsletter_language(5, subject: "Hi") }.to(
          raise_error(Customerio::InvalidResponse) { |error|
            expect(error.code).to eq("422")
          }
        )
      end
    end

    describe "#update_newsletter_language" do
      let(:data) { { subject: "Cette semaine", body: "<p>Bonjour</p>" } }

      it "sends a PUT request with the data to the language path" do
        stub = stub_request(:put, api_uri('/v1/newsletters/5/language/fr'))
          .with(headers: request_headers, body: data)
          .to_return(status: 200, body: content_body.to_json, headers: {})

        expect(client.update_newsletter_language(5, "fr", data)).to eq(JSON.parse(content_body.to_json))
        expect(client.update_newsletter_language("5", "fr", data)).to eq(JSON.parse(content_body.to_json))
        expect(stub).to have_been_requested.twice
      end

      it "escapes the language" do
        stub = stub_request(:put, api_uri('/v1/newsletters/5/language/x%2F..%3Fa%20b'))
          .with(body: data)
          .to_return(status: 200, body: content_body.to_json, headers: {})

        client.update_newsletter_language(5, "x/..?a b", data)

        expect(stub).to have_been_requested
      end

      it "updates the default language when the language is empty" do
        stub = stub_request(:put, api_uri('/v1/newsletters/5/language/'))
          .with(body: data)
          .to_return(status: 200, body: content_body.to_json, headers: {})

        client.update_newsletter_language(5, "", data)

        expect(stub).to have_been_requested
      end

      it "raises an error when an argument is invalid" do
        expect {
          client.update_newsletter_language("abc", "fr", data)
        }.to raise_error(ArgumentError, "newsletter_id must be a whole number")

        [nil, :fr, 1].each do |language|
          expect {
            client.update_newsletter_language(5, language, data)
          }.to raise_error(ArgumentError, "language must be a string")
        end

        expect {
          client.update_newsletter_language(5, "fr", nil)
        }.to raise_error(ArgumentError, "data must be a hash")
      end

      it "handles bad requests (400) with the errors shape" do
        err_json = { errors: [{ detail: "newsletter 5 does not have de language variant", status: "400" }] }.to_json

        stub_request(:put, api_uri('/v1/newsletters/5/language/de'))
          .to_return(status: 400, body: err_json, headers: {})

        expect { client.update_newsletter_language(5, "de", data) }.to(
          raise_error(Customerio::InvalidResponse) { |error|
            expect(error.message).to eq("newsletter 5 does not have de language variant")
            expect(error.code).to eq("400")
          }
        )
      end
    end

    describe "#delete_newsletter_language" do
      it "sends a DELETE request to the language path and returns nil on 204" do
        stub = stub_request(:delete, api_uri('/v1/newsletters/5/language/fr'))
          .with(headers: get_request_headers)
          .to_return(status: 204, body: "", headers: {})

        expect(client.delete_newsletter_language(5, "fr")).to be_nil
        expect(client.delete_newsletter_language("5", "fr")).to be_nil
        expect(stub).to have_been_requested.twice
      end

      it "sends no body and no Content-Type" do
        stub_request(:delete, api_uri('/v1/newsletters/5/language/fr'))
          .to_return(status: 204, body: "", headers: {})

        client.delete_newsletter_language(5, "fr")

        expect(
          a_request(:delete, api_uri('/v1/newsletters/5/language/fr')).with { |request|
            request.body.nil? && !request.headers.key?("Content-Type")
          }
        ).to have_been_made
      end

      it "escapes the language" do
        stub = stub_request(:delete, api_uri('/v1/newsletters/5/language/x%2F..%3Fa%20b'))
          .to_return(status: 204, body: "", headers: {})

        client.delete_newsletter_language(5, "x/..?a b")

        expect(stub).to have_been_requested
      end

      it "raises an error when an argument is invalid" do
        expect {
          client.delete_newsletter_language("abc", "fr")
        }.to raise_error(ArgumentError, "newsletter_id must be a whole number")

        [nil, "", "  ", :fr, 1].each do |language|
          expect {
            client.delete_newsletter_language(5, language)
          }.to raise_error(ArgumentError, "language must be a non-empty string")
        end
      end

      it "handles not found (404)" do
        stub_request(:delete, api_uri('/v1/newsletters/5/language/de'))
          .to_return(status: 404, body: "not found", headers: {})

        expect { client.delete_newsletter_language(5, "de") }.to(
          raise_error(Customerio::InvalidResponse) { |error|
            expect(error.code).to eq("404")
          }
        )
      end
    end

    describe "#create_newsletter_test_group" do
      it "sends a POST request with no body to the test groups path" do
        stub = stub_request(:post, api_uri('/v1/newsletters/5/test_groups'))
          .with(headers: get_request_headers)
          .to_return(status: 200, body: newsletter_body.to_json, headers: {})

        expect(client.create_newsletter_test_group(5)).to eq(JSON.parse(newsletter_body.to_json))
        expect(client.create_newsletter_test_group("5")).to eq(JSON.parse(newsletter_body.to_json))
        expect(stub).to have_been_requested.twice
        expect(
          a_request(:post, api_uri('/v1/newsletters/5/test_groups')).with { |request|
            request.body.to_s.empty? && request.headers["Content-Type"] != "application/json"
          }
        ).to have_been_made.twice
      end

      it "raises an error when the newsletter id is not a whole number" do
        [nil, "", "abc", "5/../1", 1.5, -5].each do |newsletter_id|
          expect {
            client.create_newsletter_test_group(newsletter_id)
          }.to raise_error(ArgumentError, "newsletter_id must be a whole number")
        end
      end

      it "handles bad requests (400) with the errors shape" do
        err_json = { errors: [{ detail: "cannot add test groups to a sent newsletter", status: "400" }] }.to_json

        stub_request(:post, api_uri('/v1/newsletters/5/test_groups'))
          .to_return(status: 400, body: err_json, headers: {})

        expect { client.create_newsletter_test_group(5) }.to(
          raise_error(Customerio::InvalidResponse) { |error|
            expect(error.message).to eq("cannot add test groups to a sent newsletter")
            expect(error.code).to eq("400")
          }
        )
      end
    end

    describe "#create_newsletter_test_group_language" do
      let(:data) { { language: "fr", subject: "Cette semaine", body: "<p>Bonjour</p>" } }

      it "sends a POST request with the data to the test group language path" do
        stub = stub_request(:post, api_uri('/v1/newsletters/5/test_group/1/language'))
          .with(headers: request_headers, body: data)
          .to_return(status: 200, body: newsletter_body.to_json, headers: {})

        expect(client.create_newsletter_test_group_language(5, 1, data)).to eq(JSON.parse(newsletter_body.to_json))
        expect(client.create_newsletter_test_group_language("5", "1", data)).to eq(JSON.parse(newsletter_body.to_json))
        expect(stub).to have_been_requested.twice
      end

      it "raises an error when an argument is invalid" do
        expect {
          client.create_newsletter_test_group_language("abc", 1, data)
        }.to raise_error(ArgumentError, "newsletter_id must be a whole number")

        [nil, "", "abc", "1/../2", 1.5, -1].each do |test_group_id|
          expect {
            client.create_newsletter_test_group_language(5, test_group_id, data)
          }.to raise_error(ArgumentError, "test_group_id must be a whole number")
        end

        [nil, "fr", []].each do |bad|
          expect {
            client.create_newsletter_test_group_language(5, 1, bad)
          }.to raise_error(ArgumentError, "data must be a hash")
        end
      end

      it "handles bad requests (400) with the errors shape" do
        err_json = { errors: [{ detail: "newsletter 5 does not have test group 9", status: "400" }] }.to_json

        stub_request(:post, api_uri('/v1/newsletters/5/test_group/9/language'))
          .to_return(status: 400, body: err_json, headers: {})

        expect { client.create_newsletter_test_group_language(5, 9, data) }.to(
          raise_error(Customerio::InvalidResponse) { |error|
            expect(error.message).to eq("newsletter 5 does not have test group 9")
            expect(error.code).to eq("400")
          }
        )
      end
    end

    describe "#update_newsletter_test_group_language" do
      let(:data) { { subject: "Cette semaine" } }

      it "sends a PUT request with the data to the test group language path" do
        stub = stub_request(:put, api_uri('/v1/newsletters/5/test_group/1/language/fr'))
          .with(headers: request_headers, body: data)
          .to_return(status: 200, body: content_body.to_json, headers: {})

        expect(client.update_newsletter_test_group_language(5, 1, "fr", data)).to eq(JSON.parse(content_body.to_json))
        expect(client.update_newsletter_test_group_language("5", "1", "fr", data))
          .to eq(JSON.parse(content_body.to_json))
        expect(stub).to have_been_requested.twice
      end

      it "escapes the language" do
        stub = stub_request(:put, api_uri('/v1/newsletters/5/test_group/1/language/x%2F..%3Fa%20b'))
          .with(body: data)
          .to_return(status: 200, body: content_body.to_json, headers: {})

        client.update_newsletter_test_group_language(5, 1, "x/..?a b", data)

        expect(stub).to have_been_requested
      end

      it "updates the default language when the language is empty" do
        stub = stub_request(:put, api_uri('/v1/newsletters/5/test_group/1/language/'))
          .with(body: data)
          .to_return(status: 200, body: content_body.to_json, headers: {})

        client.update_newsletter_test_group_language(5, 1, "", data)

        expect(stub).to have_been_requested
      end

      it "raises an error when an argument is invalid" do
        expect {
          client.update_newsletter_test_group_language("abc", 1, "fr", data)
        }.to raise_error(ArgumentError, "newsletter_id must be a whole number")

        expect {
          client.update_newsletter_test_group_language(5, "1/..", "fr", data)
        }.to raise_error(ArgumentError, "test_group_id must be a whole number")

        [nil, :fr, 1].each do |language|
          expect {
            client.update_newsletter_test_group_language(5, 1, language, data)
          }.to raise_error(ArgumentError, "language must be a string")
        end

        expect {
          client.update_newsletter_test_group_language(5, 1, "fr", "subject")
        }.to raise_error(ArgumentError, "data must be a hash")
      end
    end

    describe "#delete_newsletter_test_group_language" do
      it "sends a DELETE request to the test group language path and returns nil on 204" do
        stub = stub_request(:delete, api_uri('/v1/newsletters/5/test_group/1/language/fr'))
          .with(headers: get_request_headers)
          .to_return(status: 204, body: "", headers: {})

        expect(client.delete_newsletter_test_group_language(5, 1, "fr")).to be_nil
        expect(client.delete_newsletter_test_group_language("5", "1", "fr")).to be_nil
        expect(stub).to have_been_requested.twice
        expect(
          a_request(:delete, api_uri('/v1/newsletters/5/test_group/1/language/fr')).with { |request|
            request.body.nil? && !request.headers.key?("Content-Type")
          }
        ).to have_been_made.twice
      end

      it "escapes the language" do
        stub = stub_request(:delete, api_uri('/v1/newsletters/5/test_group/1/language/x%2F..%3Fa%20b'))
          .to_return(status: 204, body: "", headers: {})

        client.delete_newsletter_test_group_language(5, 1, "x/..?a b")

        expect(stub).to have_been_requested
      end

      it "raises an error when an argument is invalid" do
        expect {
          client.delete_newsletter_test_group_language("abc", 1, "fr")
        }.to raise_error(ArgumentError, "newsletter_id must be a whole number")

        expect {
          client.delete_newsletter_test_group_language(5, nil, "fr")
        }.to raise_error(ArgumentError, "test_group_id must be a whole number")

        [nil, "", "  ", :fr, 1].each do |language|
          expect {
            client.delete_newsletter_test_group_language(5, 1, language)
          }.to raise_error(ArgumentError, "language must be a non-empty string")
        end
      end

      it "handles bad requests (400) with the errors shape" do
        err_json = { errors: [{ detail: "newsletter 5 does not have test group 9", status: "400" }] }.to_json

        stub_request(:delete, api_uri('/v1/newsletters/5/test_group/9/language/fr'))
          .to_return(status: 400, body: err_json, headers: {})

        expect { client.delete_newsletter_test_group_language(5, 9, "fr") }.to(
          raise_error(Customerio::InvalidResponse) { |error|
            expect(error.message).to eq("newsletter 5 does not have test group 9")
            expect(error.code).to eq("400")
          }
        )
      end
    end

    describe "#create_newsletter" do
      let(:data) do
        {
          name: "Weekly update",
          type: "email",
          recipients: { and: [{ or: [{ segment: { id: 7 } }] }] },
          subject: "This week",
          body: "<p>Hi</p>",
        }
      end

      it "sends a POST request with the data to the newsletters path" do
        stub = stub_request(:post, api_uri('/v1/newsletters'))
          .with(headers: request_headers, body: json(data))
          .to_return(status: 200, body: newsletter_body.to_json, headers: {})

        expect(client.create_newsletter(data)).to eq(JSON.parse(newsletter_body.to_json))
        expect(stub).to have_been_requested
      end

      it "sends every field as given" do
        input = data.merge(send_now: true, subscription_topic_id: 2, rate_limit_email_rate: 500, rate_limit_time_period: 60)
        stub = stub_request(:post, api_uri('/v1/newsletters'))
          .with(body: json(input))
          .to_return(status: 200, body: newsletter_body.to_json, headers: {})

        client.create_newsletter(input)

        expect(stub).to have_been_requested
      end

      it "accepts string keys" do
        input = JSON.parse(data.to_json)
        stub = stub_request(:post, api_uri('/v1/newsletters'))
          .with(body: json(data))
          .to_return(status: 200, body: newsletter_body.to_json, headers: {})

        client.create_newsletter(input)

        expect(stub).to have_been_requested
      end

      it "sends trigger_mode as given and returns the repeatable send's trigger fields" do
        created = newsletter_body.merge(newsletter: newsletter_body[:newsletter].merge(trigger_mode: "api", trigger_activated_at: nil))

        ["api", "none", "bogus"].each do |trigger_mode|
          input = data.merge(trigger_mode: trigger_mode)
          stub = stub_request(:post, api_uri('/v1/newsletters'))
            .with(headers: request_headers, body: json(input))
            .to_return(status: 200, body: created.to_json, headers: {})

          response = client.create_newsletter(input)

          expect(stub).to have_been_requested
          expect(response["newsletter"]["trigger_mode"]).to eq("api")
          expect(response["newsletter"]).to include("trigger_activated_at" => nil)
        end
      end

      it "raises an error when the data is not a hash" do
        [nil, "data", [data]].each do |bad|
          expect {
            client.create_newsletter(bad)
          }.to raise_error(ArgumentError, "data must be a hash")
        end
      end

      it "raises an error when the name is not a non-empty string" do
        [nil, "", 4, :weekly].each do |bad|
          expect {
            client.create_newsletter(data.merge(name: bad))
          }.to raise_error(ArgumentError, "name must be a non-empty string")
        end

        expect {
          client.create_newsletter(data.except(:name))
        }.to raise_error(ArgumentError, "name must be a non-empty string")
      end

      it "handles validation errors (422)" do
        err_json = { errors: [{ detail: "one of \"recipients\" or \"recipient_file_url\" is required", status: "422" }] }.to_json

        stub_request(:post, api_uri('/v1/newsletters'))
          .to_return(status: 422, body: err_json, headers: {})

        expect { client.create_newsletter(data.except(:recipients)) }.to(
          raise_error(Customerio::InvalidResponse) { |error|
            expect(error.message).to eq(err_json)
            expect(error.code).to eq("422")
          }
        )
      end
    end

    describe "#delete_newsletter" do
      it "sends a DELETE request to the newsletter path and returns nil on 204" do
        stub = stub_request(:delete, api_uri('/v1/newsletters/5'))
          .with(headers: get_request_headers)
          .to_return(status: 204, body: "", headers: {})

        expect(client.delete_newsletter(5)).to be_nil
        expect(client.delete_newsletter("5")).to be_nil
        expect(stub).to have_been_requested.twice
        expect(
          a_request(:delete, api_uri('/v1/newsletters/5')).with { |request|
            request.body.nil? && !request.headers.key?("Content-Type")
          }
        ).to have_been_made.twice
      end

      it "raises an error when the newsletter id is not a whole number" do
        [nil, "", "abc", "5/../1", 1.5, -5].each do |newsletter_id|
          expect {
            client.delete_newsletter(newsletter_id)
          }.to raise_error(ArgumentError, "newsletter_id must be a whole number")
        end
      end

      it "handles not found (404)" do
        stub_request(:delete, api_uri('/v1/newsletters/9'))
          .to_return(status: 404, body: "not found", headers: {})

        expect { client.delete_newsletter(9) }.to(
          raise_error(Customerio::InvalidResponse) { |error|
            expect(error.code).to eq("404")
          }
        )
      end
    end

    describe "#send_newsletter" do
      it "sends a POST request with an empty object to the send path" do
        stub = stub_request(:post, api_uri('/v1/newsletters/5/send'))
          .with(headers: request_headers, body: "{}")
          .to_return(status: 200, body: newsletter_body.to_json, headers: {})

        expect(client.send_newsletter(5)).to eq(JSON.parse(newsletter_body.to_json))
        expect(client.send_newsletter("5", {})).to eq(JSON.parse(newsletter_body.to_json))
        expect(stub).to have_been_requested.twice
      end

      it "sends the data as given" do
        data = { rate_limit_email_rate: 1000, rate_limit_time_period: 3600, rate_limit_spread: true, expires_after: 21600 }
        stub = stub_request(:post, api_uri('/v1/newsletters/5/send'))
          .with(headers: request_headers, body: json(data))
          .to_return(status: 200, body: newsletter_body.to_json, headers: {})

        client.send_newsletter(5, data)

        expect(stub).to have_been_requested
      end

      it "raises an error when an argument is invalid" do
        [nil, "", "abc", "5/../1", 1.5, -5].each do |newsletter_id|
          expect {
            client.send_newsletter(newsletter_id)
          }.to raise_error(ArgumentError, "newsletter_id must be a whole number")
        end

        [nil, "now", []].each do |bad|
          expect {
            client.send_newsletter(5, bad)
          }.to raise_error(ArgumentError, "data must be a hash")
        end
      end

      it "handles bad requests (400) with the errors shape" do
        err_json = { errors: [{ detail: "newsletter has already been sent", status: "400" }] }.to_json

        stub_request(:post, api_uri('/v1/newsletters/5/send'))
          .to_return(status: 400, body: err_json, headers: {})

        expect { client.send_newsletter(5) }.to(
          raise_error(Customerio::InvalidResponse) { |error|
            expect(error.message).to eq("newsletter has already been sent")
            expect(error.code).to eq("400")
          }
        )
      end
    end

    describe "#schedule_newsletter" do
      let(:data) { { scheduled_at: 1719849600, timezone: "America/New_York" } }

      it "sends a POST request with the data to the schedule path" do
        stub = stub_request(:post, api_uri('/v1/newsletters/5/schedule'))
          .with(headers: request_headers, body: json(data))
          .to_return(status: 200, body: newsletter_body.to_json, headers: {})

        expect(client.schedule_newsletter(5, data)).to eq(JSON.parse(newsletter_body.to_json))
        expect(client.schedule_newsletter("5", data)).to eq(JSON.parse(newsletter_body.to_json))
        expect(stub).to have_been_requested.twice
      end

      it "sends the data as given" do
        input = data.merge(tz_match_enabled: true, rate_limit_email_rate: 500, rate_limit_time_period: 60)
        stub = stub_request(:post, api_uri('/v1/newsletters/5/schedule'))
          .with(body: json(input))
          .to_return(status: 200, body: newsletter_body.to_json, headers: {})

        client.schedule_newsletter(5, input)

        expect(stub).to have_been_requested
      end

      it "sends a deschedule (scheduled_at 0) with string keys" do
        stub = stub_request(:post, api_uri('/v1/newsletters/5/schedule'))
          .with(body: json(scheduled_at: 0))
          .to_return(status: 200, body: newsletter_body.to_json, headers: {})

        client.schedule_newsletter(5, "scheduled_at" => 0)

        expect(stub).to have_been_requested
      end

      it "raises an error when an argument is invalid" do
        [nil, "", "abc", "5/../1", 1.5, -5].each do |newsletter_id|
          expect {
            client.schedule_newsletter(newsletter_id, data)
          }.to raise_error(ArgumentError, "newsletter_id must be a whole number")
        end

        [nil, "tomorrow", []].each do |bad|
          expect {
            client.schedule_newsletter(5, bad)
          }.to raise_error(ArgumentError, "data must be a hash")
        end

        [nil, "1719849600", 1.5, Time.at(1719849600)].each do |bad|
          expect {
            client.schedule_newsletter(5, data.merge(scheduled_at: bad))
          }.to raise_error(ArgumentError, "scheduled_at must be an integer")
        end

        expect {
          client.schedule_newsletter(5, timezone: "America/New_York")
        }.to raise_error(ArgumentError, "scheduled_at must be an integer")
      end

      it "handles validation errors (422)" do
        err_json = { errors: [{ detail: "timezone is required", status: "422" }] }.to_json

        stub_request(:post, api_uri('/v1/newsletters/5/schedule'))
          .to_return(status: 422, body: err_json, headers: {})

        expect { client.schedule_newsletter(5, scheduled_at: 1719849600) }.to(
          raise_error(Customerio::InvalidResponse) { |error|
            expect(error.message).to eq(err_json)
            expect(error.code).to eq("422")
          }
        )
      end
    end

    describe "#trigger_newsletter" do
      let(:trigger_response) { { id: 3 } }

      it "sends a POST request with the message to the triggers path" do
        req = Customerio::TriggerNewsletterRequest.new(
          newsletter_id: 5,
          ids: ["id1", "id4"],
          id_ignore_missing: true,
          data: { headline: "Roadrunner spotted" },
        )

        stub = stub_request(:post, api_uri('/v1/newsletters/5/triggers'))
          .with(headers: request_headers, body: json(ids: ["id1", "id4"], id_ignore_missing: true, data: { headline: "Roadrunner spotted" }))
          .to_return(status: 200, body: trigger_response.to_json, headers: {})

        expect(client.trigger_newsletter(req)).to eq({ "id" => 3 })
        expect(stub).to have_been_requested
      end

      it "sends {} for the repeatable send's own audience" do
        req = Customerio::TriggerNewsletterRequest.new(newsletter_id: 5)

        stub = stub_request(:post, api_uri('/v1/newsletters/5/triggers'))
          .with(headers: request_headers, body: "{}")
          .to_return(status: 200, body: trigger_response.to_json, headers: {})

        client.trigger_newsletter(req)

        expect(req.message).to eq({})
        expect(stub).to have_been_requested
      end

      it "sends every field at the top level, as given" do
        opts = {
          recipients: { and: [{ segment: { id: 3 } }] },
          filter: { device_attribute: { field: "id", operator: "exists" } },
          data: { date: 1511315635 },
          scheduled_at: 1796128200,
          expires_after: 3600,
          rate_limit: { rate: 1000, period: "hour", spread: false },
          id_ignore_missing: false,
          email_ignore_missing: true,
          email_add_duplicates: false,
          phone_ignore_missing: true,
          phone_add_duplicates: true,
        }
        req = Customerio::TriggerNewsletterRequest.new(opts.merge(newsletter_id: 5))

        stub = stub_request(:post, api_uri('/v1/newsletters/5/triggers'))
          .with(body: json(opts))
          .to_return(status: 200, body: trigger_response.to_json, headers: {})

        client.trigger_newsletter(req)

        expect(req.message).to eq(opts)
        expect(stub).to have_been_requested
      end

      it "accepts each audience field on its own" do
        audiences = {
          recipients: { segment: { id: 3 } },
          ids: ["id1"],
          emails: ["recipient1@example.com"],
          phones: ["+12065550101"],
          per_user_data: [{ id: "id1", data: { voucher_code: "FESwYm" } }],
          data_file_url: "https://myFile.example.com",
        }

        audiences.each do |field, value|
          req = Customerio::TriggerNewsletterRequest.new(newsletter_id: 5, field => value)
          expect(req.message).to eq({ field => value })
        end
      end

      it "raises an error when more than one audience field is given" do
        expect {
          Customerio::TriggerNewsletterRequest.new(newsletter_id: 5, ids: ["id1"], phones: ["+12065550101"])
        }.to raise_error(ArgumentError, "only one of recipients, ids, emails, phones, per_user_data, data_file_url can be present")
      end

      it "raises an error for a field it doesn't send, rather than dropping it" do
        [{ send_to_everyone: true }, { id: ["id1"] }, { "ids" => ["id1"] }].each do |extra|
          expect {
            Customerio::TriggerNewsletterRequest.new({ newsletter_id: 5 }.merge(extra))
          }.to raise_error(ArgumentError, "unknown field #{extra.keys.first.inspect} for TriggerNewsletterRequest")
        end
      end

      it "raises an error when newsletter_id is missing or not an integer" do
        expect {
          Customerio::TriggerNewsletterRequest.new(ids: ["id1"])
        }.to raise_error(ArgumentError, "newsletter_id is required")

        [nil, "5", 5.0].each do |newsletter_id|
          expect {
            Customerio::TriggerNewsletterRequest.new(newsletter_id: newsletter_id)
          }.to raise_error(ArgumentError, "newsletter_id must be an integer")
        end
      end

      it "raises an error when request is not a TriggerNewsletterRequest" do
        [nil, { newsletter_id: 5 }, Customerio::TriggerBroadcastRequest.new(broadcast_id: 5)].each do |req|
          expect {
            client.trigger_newsletter(req)
          }.to raise_error(ArgumentError, "request must be an instance of Customerio::TriggerNewsletterRequest")
        end
      end

      it "raises the API's reason for a 400" do
        err_json = { errors: [{ detail: "newsletter is not an active API-triggered newsletter", status: "400" }] }.to_json

        stub_request(:post, api_uri('/v1/newsletters/5/triggers'))
          .to_return(status: 400, body: err_json, headers: {})

        expect { client.trigger_newsletter(Customerio::TriggerNewsletterRequest.new(newsletter_id: 5)) }.to(
          raise_error(Customerio::InvalidResponse) { |error|
            expect(error.message).to eq("newsletter is not an active API-triggered newsletter")
            expect(error.code).to eq("400")
          }
        )
      end

      it "handles rate limiting (429)" do
        err_json = { errors: [{ detail: "rate limited to 1 requests per 10s", status: "429" }] }.to_json

        stub_request(:post, api_uri('/v1/newsletters/5/triggers'))
          .to_return(status: 429, body: err_json, headers: { "Retry-After" => "10" })

        expect { client.trigger_newsletter(Customerio::TriggerNewsletterRequest.new(newsletter_id: 5)) }.to(
          raise_error(Customerio::InvalidResponse) { |error|
            expect(error.message).to eq(err_json)
            expect(error.code).to eq("429")
          }
        )
      end
    end

    describe "#activate_newsletter" do
      let(:activated_body) do
        newsletter_body.merge(newsletter: newsletter_body[:newsletter].merge(trigger_mode: "api", trigger_activated_at: 1796041200))
      end

      it "sends a POST request with no body to the activate path" do
        stub = stub_request(:post, api_uri('/v1/newsletters/5/activate'))
          .with(headers: get_request_headers)
          .to_return(status: 200, body: activated_body.to_json, headers: {})

        expect(client.activate_newsletter(5)).to eq(JSON.parse(activated_body.to_json))
        expect(client.activate_newsletter("5")["newsletter"]["trigger_activated_at"]).to eq(1796041200)
        expect(stub).to have_been_requested.twice
        expect(
          a_request(:post, api_uri('/v1/newsletters/5/activate')).with { |request|
            request.body.to_s.empty? && request.headers["Content-Type"] != "application/json"
          }
        ).to have_been_made.twice
      end

      it "raises an error when the newsletter id is not a whole number" do
        [nil, "", "abc", "5/../1", 1.5, -5].each do |newsletter_id|
          expect {
            client.activate_newsletter(newsletter_id)
          }.to raise_error(ArgumentError, "newsletter_id must be a whole number")
        end
      end

      it "handles bad requests (400) with the errors shape" do
        err_json = { errors: [{ detail: "This newsletter is already activated", status: "400" }] }.to_json

        stub_request(:post, api_uri('/v1/newsletters/5/activate'))
          .to_return(status: 400, body: err_json, headers: {})

        expect { client.activate_newsletter(5) }.to(
          raise_error(Customerio::InvalidResponse) { |error|
            expect(error.message).to eq("This newsletter is already activated")
            expect(error.code).to eq("400")
          }
        )
      end

      it "handles a Flex wallet refusal (402) and an unknown newsletter (404)" do
        err_json = { errors: [{ detail: "The Flex wallet cannot pay for this send. Buy credits and try again.", code: "insufficient_funds", status: "402" }] }.to_json

        { 402 => err_json, 404 => "not found" }.each do |status, body|
          stub_request(:post, api_uri('/v1/newsletters/9/activate'))
            .to_return(status: status, body: body, headers: {})

          expect { client.activate_newsletter(9) }.to(
            raise_error(Customerio::InvalidResponse) { |error|
              expect(error.message).to eq(body)
              expect(error.code).to eq(status.to_s)
            }
          )
        end
      end
    end

    describe "#cancel_newsletter_trigger" do
      let(:cancel_body) { { id: 12, cancelled_at: 1796041200 } }

      it "sends a POST request with no body to the cancel path" do
        stub = stub_request(:post, api_uri('/v1/newsletters/3/triggers/12/cancel'))
          .with(headers: get_request_headers)
          .to_return(status: 200, body: cancel_body.to_json, headers: {})

        expect(client.cancel_newsletter_trigger(3, 12)).to eq({ "id" => 12, "cancelled_at" => 1796041200 })
        expect(client.cancel_newsletter_trigger("3", "12")).to eq({ "id" => 12, "cancelled_at" => 1796041200 })
        expect(stub).to have_been_requested.twice
        expect(
          a_request(:post, api_uri('/v1/newsletters/3/triggers/12/cancel')).with { |request|
            request.body.to_s.empty? && request.headers["Content-Type"] != "application/json"
          }
        ).to have_been_made.twice
      end

      it "raises an error when an id is not a whole number" do
        [nil, "", "abc", "3/../1", 1.5, -3].each do |newsletter_id|
          expect {
            client.cancel_newsletter_trigger(newsletter_id, 12)
          }.to raise_error(ArgumentError, "newsletter_id must be a whole number")
        end

        [nil, "", "abc", "12/../1", 1.5, -12].each do |trigger_id|
          expect {
            client.cancel_newsletter_trigger(3, trigger_id)
          }.to raise_error(ArgumentError, "trigger_id must be a whole number")
        end
      end

      it "handles an unknown trigger (404) and a finished one (409)" do
        { 404 => "not found", 409 => "conflict" }.each do |status, body|
          stub_request(:post, api_uri('/v1/newsletters/3/triggers/12/cancel'))
            .to_return(status: status, body: body, headers: {})

          expect { client.cancel_newsletter_trigger(3, 12) }.to(
            raise_error(Customerio::InvalidResponse) { |error|
              expect(error.message).to eq(body)
              expect(error.code).to eq(status.to_s)
            }
          )
        end
      end
    end
  end

  context "collections" do
    def get_request_headers
      { 'Authorization': "Bearer #{app_key}", 'User-Agent': 'Customer.io Ruby Client/' + Customerio::VERSION }
    end

    # The path and query the client asks for, before WebMock normalizes the
    # query (which keeps only the last of repeated keys).
    def expect_request_path(path)
      expect(client.instance_variable_get(:@client)).to receive(:request).with(:get, path, nil).and_call_original
    end

    let(:collection) do
      {
        id: 3, name: "products", schema: ["sku", "price"], rows: 2, bytes: 52,
        created_at: 1520467200, updated_at: 1520467200,
      }
    end

    describe "#list_collections" do
      it "sends a GET request to the collections path" do
        body = { collections: [collection] }
        stub = stub_request(:get, api_uri('/v1/collections'))
          .with(headers: get_request_headers)
          .to_return(status: 200, body: body.to_json, headers: {})

        expect(client.list_collections).to eq(JSON.parse(body.to_json))
        expect(stub).to have_been_requested
        expect(
          a_request(:get, api_uri('/v1/collections')).with { |request|
            request.body.nil? && !request.headers.key?("Content-Type")
          }
        ).to have_been_made
      end

      it "returns nil collections when there are none" do
        stub_request(:get, api_uri('/v1/collections'))
          .to_return(status: 200, body: { collections: nil }.to_json, headers: {})

        expect(client.list_collections).to eq("collections" => nil)
      end
    end

    describe "#get_collection" do
      it "sends a GET request to the collection path" do
        body = { collection: collection }
        stub = stub_request(:get, api_uri('/v1/collections/3'))
          .with(headers: get_request_headers)
          .to_return(status: 200, body: body.to_json, headers: {})

        expect(client.get_collection(3)).to eq(JSON.parse(body.to_json))
        expect(client.get_collection("3")).to eq(JSON.parse(body.to_json))
        expect(stub).to have_been_requested.twice
      end

      it "raises an error when the collection id is not a whole number" do
        [nil, "", "abc", "3/../1", "1.5", 1.5, -3, "3\n"].each do |collection_id|
          expect {
            client.get_collection(collection_id)
          }.to raise_error(ArgumentError, "collection_id must be a whole number")
        end
      end

      it "handles failures (404)" do
        stub_request(:get, api_uri('/v1/collections/9'))
          .to_return(status: 404, body: "not found", headers: {})

        expect { client.get_collection(9) }.to(
          raise_error(Customerio::InvalidResponse) { |error|
            expect(error.message).to eq("not found")
            expect(error.code).to eq("404")
          }
        )
      end
    end

    describe "#get_collection_content" do
      let(:rows) { [{ sku: "A-100", price: 19 }, { sku: "A-101", price: 24 }] }
      let(:page) { { rows: rows, next_cursor: "MS40NTg3" } }

      it "reads the whole collection and returns the JSON Lines rows as an Array" do
        body = rows.map(&:to_json).join("\n") + "\n"
        stub = stub_request(:get, api_uri('/v1/collections/3/content'))
          .with(headers: get_request_headers)
          .to_return(status: 200, body: body, headers: { "Content-Type" => "application/json" })

        expect(client.get_collection_content(3)).to eq(JSON.parse(rows.to_json))
        expect(client.get_collection_content("3", {})).to eq(JSON.parse(rows.to_json))
        expect(stub).to have_been_requested.twice
        expect(
          a_request(:get, api_uri('/v1/collections/3/content')).with { |request|
            request.body.nil? && !request.headers.key?("Content-Type")
          }
        ).to have_been_made.twice
      end

      it "returns one row, without a trailing newline, as an Array" do
        stub_request(:get, api_uri('/v1/collections/3/content'))
          .to_return(status: 200, body: rows.first.to_json, headers: {})

        expect(client.get_collection_content(3)).to eq([JSON.parse(rows.first.to_json)])
      end

      it "returns an empty Array for a collection with no rows" do
        ["null", "", "\n"].each do |body|
          stub_request(:get, api_uri('/v1/collections/3/content'))
            .to_return(status: 200, body: body, headers: {})

          expect(client.get_collection_content(3)).to eq([])
        end
      end

      it "reads the whole collection when every option is nil or unknown" do
        stub = stub_request(:get, api_uri('/v1/collections/3/content'))
          .to_return(status: 200, body: rows.map(&:to_json).join("\n"), headers: {})

        expect(client.get_collection_content(3, keys: nil, cursor: nil, limit: nil, start: "x")).to eq(JSON.parse(rows.to_json))
        expect(stub).to have_been_requested
      end

      it "reads a page with cursor and limit and returns the parsed response" do
        stub = stub_request(:get, api_uri('/v1/collections/3/content'))
          .with(headers: get_request_headers, query: { cursor: "MS40NTg3", limit: "2" })
          .to_return(status: 200, body: page.to_json, headers: {})

        expect(client.get_collection_content(3, cursor: "MS40NTg3", limit: 2)).to eq(JSON.parse(page.to_json))
        expect(stub).to have_been_requested
      end

      it "reads the first page with limit alone" do
        stub = stub_request(:get, api_uri('/v1/collections/3/content?limit=1'))
          .to_return(status: 200, body: page.to_json, headers: {})

        expect(client.get_collection_content(3, limit: 1)).to eq(JSON.parse(page.to_json))
        expect(stub).to have_been_requested
      end

      it "sends each key as its own keys parameter, in order, escaped" do
        expect_request_path("/v1/collections/3/content?keys=B-200&keys=A-100&keys=a%2Cb+c")
        stub = stub_request(:get, %r{\A#{Regexp.escape(api_uri('/v1/collections/3/content'))}\?})
          .with(headers: get_request_headers)
          .to_return(status: 200, body: { rows: rows }.to_json, headers: {})

        expect(client.get_collection_content(3, keys: ["B-200", "A-100", "a,b c"])).to eq(JSON.parse({ rows: rows }.to_json))
        expect(stub).to have_been_requested
      end

      it "sends one key, with cursor and limit, and drops other keys" do
        expect_request_path("/v1/collections/3/content?keys=A-100&cursor=MS40NTg3&limit=5")
        stub_request(:get, %r{\A#{Regexp.escape(api_uri('/v1/collections/3/content'))}\?})
          .to_return(status: 200, body: { rows: rows.first(1) }.to_json, headers: {})

        client.get_collection_content(3, keys: ["A-100"], cursor: "MS40NTg3", limit: 5, start: "x")
      end

      it "raises an error when an argument is invalid" do
        [nil, "", "abc", "3/../1", 1.5, -3].each do |collection_id|
          expect {
            client.get_collection_content(collection_id)
          }.to raise_error(ArgumentError, "collection_id must be a whole number")
        end

        expect {
          client.get_collection_content(3, "limit=2")
        }.to raise_error(ArgumentError, "options must be a hash")

        [[], [""], ["A-100", nil], [100], "A-100", { sku: "A-100" }].each do |keys|
          expect {
            client.get_collection_content(3, keys: keys)
          }.to raise_error(ArgumentError, "keys must be a non-empty array of non-empty strings")
        end
      end

      it "handles a collection too large to read whole (400)" do
        err_json = { errors: [{ detail: "collection is too large to read whole", status: "400" }] }.to_json
        stub_request(:get, api_uri('/v1/collections/3/content'))
          .to_return(status: 400, body: err_json, headers: {})

        expect { client.get_collection_content(3) }.to(
          raise_error(Customerio::InvalidResponse) { |error|
            expect(error.message).to eq("collection is too large to read whole")
            expect(error.code).to eq("400")
          }
        )
      end

      it "handles an expired cursor (409) and a collection without a key field (422)" do
        stub_request(:get, api_uri('/v1/collections/3/content?cursor=old'))
          .to_return(status: 409, body: "cursor-expired", headers: {})
        stub_request(:get, api_uri('/v1/collections/3/content?keys=A-100'))
          .to_return(status: 422, body: "no-key-field", headers: {})

        expect { client.get_collection_content(3, cursor: "old") }.to(
          raise_error(Customerio::InvalidResponse) { |error| expect(error.code).to eq("409") }
        )
        expect { client.get_collection_content(3, keys: ["A-100"]) }.to(
          raise_error(Customerio::InvalidResponse) { |error| expect(error.code).to eq("422") }
        )
      end
    end

    describe "#get_collection_write" do
      let(:body) { { write: { id: "01JD8X4Q6R2W7N3K5M9P1T0VZC", state: "applied" } } }

      it "sends a GET request to the write path" do
        stub = stub_request(:get, api_uri('/v1/collections/3/writes/01JD8X4Q6R2W7N3K5M9P1T0VZC'))
          .with(headers: get_request_headers)
          .to_return(status: 200, body: body.to_json, headers: {})

        expect(client.get_collection_write(3, "01JD8X4Q6R2W7N3K5M9P1T0VZC")).to eq(JSON.parse(body.to_json))
        expect(client.get_collection_write("3", "01JD8X4Q6R2W7N3K5M9P1T0VZC")).to eq(JSON.parse(body.to_json))
        expect(stub).to have_been_requested.twice
      end

      it "escapes the write id" do
        stub = stub_request(:get, api_uri('/v1/collections/3/writes/ab%2Fcd'))
          .to_return(status: 200, body: body.to_json, headers: {})

        client.get_collection_write(3, "ab/cd")

        expect(stub).to have_been_requested
      end

      it "raises an error when an id is invalid" do
        expect {
          client.get_collection_write("abc", "01JD")
        }.to raise_error(ArgumentError, "collection_id must be a whole number")

        [nil, "", "  ", 123].each do |write_id|
          expect {
            client.get_collection_write(3, write_id)
          }.to raise_error(ArgumentError, "write_id must be a non-empty string")
        end
      end

      it "handles an unknown or expired write (404)" do
        stub_request(:get, api_uri('/v1/collections/3/writes/01JD'))
          .to_return(status: 404, body: "not found", headers: {})

        expect { client.get_collection_write(3, "01JD") }.to(
          raise_error(Customerio::InvalidResponse) { |error| expect(error.code).to eq("404") }
        )
      end
    end

    describe "#get_collection_sync" do
      it "sends a GET request to the sync path" do
        body = { sync: { collection_id: 3, source_id: "src_1", prefix: "products/", poll_hours: 24, state: "active" } }
        stub = stub_request(:get, api_uri('/v1/collections/3/sync'))
          .with(headers: get_request_headers)
          .to_return(status: 200, body: body.to_json, headers: {})

        expect(client.get_collection_sync(3)).to eq(JSON.parse(body.to_json))
        expect(client.get_collection_sync("3")).to eq(JSON.parse(body.to_json))
        expect(stub).to have_been_requested.twice
      end

      it "raises an error when the collection id is not a whole number" do
        [nil, "", "abc", 1.5].each do |collection_id|
          expect {
            client.get_collection_sync(collection_id)
          }.to raise_error(ArgumentError, "collection_id must be a whole number")
        end
      end

      it "handles a collection without a sync (404)" do
        stub_request(:get, api_uri('/v1/collections/3/sync'))
          .to_return(status: 404, body: "not found", headers: {})

        expect { client.get_collection_sync(3) }.to(
          raise_error(Customerio::InvalidResponse) { |error| expect(error.code).to eq("404") }
        )
      end
    end

    describe "#get_collection_sync_rejects" do
      let(:body) do
        { rejects: [{ file: "products/1.csv", row: 2, key: "A-100", code: "duplicate-key", created_at: 1520467200 }], next_cursor: "Mg==" }
      end

      it "sends a GET request to the rejects path with no query string" do
        stub = stub_request(:get, api_uri('/v1/collections/3/sync/rejects'))
          .with(headers: get_request_headers)
          .to_return(status: 200, body: body.to_json, headers: {})

        expect(client.get_collection_sync_rejects(3)).to eq(JSON.parse(body.to_json))
        expect(client.get_collection_sync_rejects("3", {})).to eq(JSON.parse(body.to_json))
        expect(stub).to have_been_requested.twice
      end

      it "sends cursor and limit as a query string, drops other keys and nil values" do
        stub = stub_request(:get, api_uri('/v1/collections/3/sync/rejects'))
          .with(query: { cursor: "Mg==", limit: "50" })
          .to_return(status: 200, body: { rejects: [] }.to_json, headers: {})

        client.get_collection_sync_rejects(3, cursor: "Mg==", limit: 50, start: "x")
        client.get_collection_sync_rejects(3, cursor: "Mg==", limit: 50, keys: nil)

        expect(stub).to have_been_requested.twice
      end

      it "raises an error when an argument is invalid" do
        expect {
          client.get_collection_sync_rejects("abc")
        }.to raise_error(ArgumentError, "collection_id must be a whole number")

        expect {
          client.get_collection_sync_rejects(3, "limit=50")
        }.to raise_error(ArgumentError, "options must be a hash")
      end

      it "handles a collection without a sync (404)" do
        stub_request(:get, api_uri('/v1/collections/3/sync/rejects'))
          .to_return(status: 404, body: "not found", headers: {})

        expect { client.get_collection_sync_rejects(3) }.to(
          raise_error(Customerio::InvalidResponse) { |error| expect(error.code).to eq("404") }
        )
      end
    end

    describe "#list_collection_sources" do
      it "sends a GET request to the sources path" do
        body = { sources: [{ id: "src_1", name: "Catalog", provider: "s3", bucket: "catalog", region: "us-east-1" }] }
        stub = stub_request(:get, api_uri('/v1/collections/sources'))
          .with(headers: get_request_headers)
          .to_return(status: 200, body: body.to_json, headers: {})

        expect(client.list_collection_sources).to eq(JSON.parse(body.to_json))
        expect(stub).to have_been_requested
      end
    end

    describe "#get_collection_source" do
      let(:body) { { source: { id: "src_1", name: "Catalog", provider: "gcs", bucket: "catalog" } } }

      it "sends a GET request to the source path with the id escaped" do
        stub = stub_request(:get, api_uri('/v1/collections/sources/src_1'))
          .with(headers: get_request_headers)
          .to_return(status: 200, body: body.to_json, headers: {})
        escaped = stub_request(:get, api_uri('/v1/collections/sources/a%2Fb'))
          .to_return(status: 200, body: body.to_json, headers: {})

        expect(client.get_collection_source("src_1")).to eq(JSON.parse(body.to_json))
        client.get_collection_source("a/b")

        expect(stub).to have_been_requested
        expect(escaped).to have_been_requested
      end

      it "raises an error when the source id is missing or not a string" do
        [nil, "", "  ", 1].each do |source_id|
          expect {
            client.get_collection_source(source_id)
          }.to raise_error(ArgumentError, "source_id must be a non-empty string")
        end
      end

      it "handles an unknown source (404)" do
        stub_request(:get, api_uri('/v1/collections/sources/nope'))
          .to_return(status: 404, body: "not found", headers: {})

        expect { client.get_collection_source("nope") }.to(
          raise_error(Customerio::InvalidResponse) { |error| expect(error.code).to eq("404") }
        )
      end
    end

    describe "#create_collection" do
      let(:input) { { name: "products", data: [{ sku: "A-100", price: 19 }], key_field: "sku", delete_field: "deleted" } }

      it "sends a POST request with the collection to the collections path" do
        body = { collection: collection }
        stub = stub_request(:post, api_uri('/v1/collections'))
          .with(headers: request_headers, body: json(input))
          .to_return(status: 200, body: body.to_json, headers: {})

        expect(client.create_collection(input)).to eq(JSON.parse(body.to_json))
        expect(stub).to have_been_requested
      end

      it "sends a url collection as given, with string keys" do
        input = { "name" => "products", "url" => "https://example.com/products.csv" }
        stub = stub_request(:post, api_uri('/v1/collections'))
          .with(body: json(input))
          .to_return(status: 200, body: { collection: collection }.to_json, headers: {})

        client.create_collection(input)

        expect(stub).to have_been_requested
      end

      it "raises an error when an argument is invalid" do
        [nil, "products", [input]].each do |bad|
          expect {
            client.create_collection(bad)
          }.to raise_error(ArgumentError, "collection must be a hash")
        end

        [nil, "", "  ", 4, :products].each do |bad|
          expect {
            client.create_collection(input.merge(name: bad))
          }.to raise_error(ArgumentError, "name must be a non-empty string")
        end

        expect {
          client.create_collection(input.except(:name))
        }.to raise_error(ArgumentError, "name must be a non-empty string")
      end

      it "handles validation errors (422)" do
        err_json = { errors: [{ detail: "both data and url cannot be set", status: "422" }] }.to_json
        stub_request(:post, api_uri('/v1/collections'))
          .to_return(status: 422, body: err_json, headers: {})

        expect { client.create_collection(input.merge(url: "https://example.com/products.csv")) }.to(
          raise_error(Customerio::InvalidResponse) { |error|
            expect(error.message).to eq(err_json)
            expect(error.code).to eq("422")
          }
        )
      end
    end

    describe "#update_collection" do
      it "sends a PUT request with the updates to the collection path" do
        updates = { name: "catalog", data: [{ sku: "A-100", price: 21 }] }
        body = { collection: collection.merge(name: "catalog") }
        stub = stub_request(:put, api_uri('/v1/collections/3'))
          .with(headers: request_headers, body: json(updates))
          .to_return(status: 200, body: body.to_json, headers: {})

        expect(client.update_collection(3, updates)).to eq(JSON.parse(body.to_json))
        expect(client.update_collection("3", updates)).to eq(JSON.parse(body.to_json))
        expect(stub).to have_been_requested.twice
      end

      it "returns the queued write when the key field changes (202)" do
        body = { collection: collection, write: { id: "01JD8X4Q6R2W7N3K5M9P1T0VZC", state: "queued" } }
        stub = stub_request(:put, api_uri('/v1/collections/3'))
          .with(body: json(key_field: "sku", delete_field: ""))
          .to_return(status: 202, body: body.to_json, headers: {})

        expect(client.update_collection(3, key_field: "sku", delete_field: "")).to eq(JSON.parse(body.to_json))
        expect(stub).to have_been_requested
      end

      it "raises an error when an argument is invalid" do
        [nil, "", "abc", "3/../1", 1.5, -3].each do |collection_id|
          expect {
            client.update_collection(collection_id, name: "catalog")
          }.to raise_error(ArgumentError, "collection_id must be a whole number")
        end

        [nil, "catalog", []].each do |bad|
          expect {
            client.update_collection(3, bad)
          }.to raise_error(ArgumentError, "updates must be a hash")
        end
      end

      it "handles conflicts (409)" do
        stub_request(:put, api_uri('/v1/collections/3'))
          .to_return(status: 409, body: "replace-unfinished", headers: {})

        expect { client.update_collection(3, key_field: "sku") }.to(
          raise_error(Customerio::InvalidResponse) { |error|
            expect(error.message).to eq("replace-unfinished")
            expect(error.code).to eq("409")
          }
        )
      end
    end

    describe "#delete_collection" do
      it "sends a DELETE request to the collection path and returns nil on 204" do
        stub = stub_request(:delete, api_uri('/v1/collections/3'))
          .with(headers: get_request_headers)
          .to_return(status: 204, body: "", headers: {})

        expect(client.delete_collection(3)).to be_nil
        expect(client.delete_collection("3")).to be_nil
        expect(stub).to have_been_requested.twice
        expect(
          a_request(:delete, api_uri('/v1/collections/3')).with { |request|
            request.body.nil? && !request.headers.key?("Content-Type")
          }
        ).to have_been_made.twice
      end

      it "raises an error when the collection id is not a whole number" do
        [nil, "", "abc", "3/../1", 1.5, -3].each do |collection_id|
          expect {
            client.delete_collection(collection_id)
          }.to raise_error(ArgumentError, "collection_id must be a whole number")
        end
      end

      it "handles a collection still in use (422)" do
        err_json = { errors: [{ detail: "collection id: used by campaign 7", status: "422" }] }.to_json
        stub_request(:delete, api_uri('/v1/collections/3'))
          .to_return(status: 422, body: err_json, headers: {})

        expect { client.delete_collection(3) }.to(
          raise_error(Customerio::InvalidResponse) { |error| expect(error.code).to eq("422") }
        )
      end
    end

    describe "#update_collection_content" do
      let(:rows) { [{ sku: "A-100", price: 19 }, { sku: "A-101", price: 24 }] }

      it "sends a PUT request with the rows as a JSON array to the content path" do
        body = { collection: collection }
        stub = stub_request(:put, api_uri('/v1/collections/3/content'))
          .with(headers: request_headers, body: json(rows))
          .to_return(status: 200, body: body.to_json, headers: {})

        expect(client.update_collection_content(3, rows)).to eq(JSON.parse(body.to_json))
        expect(client.update_collection_content("3", rows)).to eq(JSON.parse(body.to_json))
        expect(stub).to have_been_requested.twice
      end

      it "returns the queued write when the replace doesn't finish in time (202)" do
        body = { collection: collection, write: { id: "01JD8X4Q6R2W7N3K5M9P1T0VZC", state: "queued" } }
        stub = stub_request(:put, api_uri('/v1/collections/3/content'))
          .with(body: json(rows))
          .to_return(status: 202, body: body.to_json, headers: {})

        expect(client.update_collection_content(3, rows)).to eq(JSON.parse(body.to_json))
        expect(stub).to have_been_requested
      end

      it "sends an empty array as given" do
        stub = stub_request(:put, api_uri('/v1/collections/3/content'))
          .with(body: "[]")
          .to_return(status: 200, body: { collection: collection.merge(rows: 0) }.to_json, headers: {})

        client.update_collection_content(3, [])

        expect(stub).to have_been_requested
      end

      it "raises an error when an argument is invalid" do
        [nil, "", "abc", 1.5].each do |collection_id|
          expect {
            client.update_collection_content(collection_id, rows)
          }.to raise_error(ArgumentError, "collection_id must be a whole number")
        end

        [nil, "sku,price", rows.first, { data: rows }].each do |bad|
          expect {
            client.update_collection_content(3, bad)
          }.to raise_error(ArgumentError, "content must be an array")
        end
      end
    end

    describe "#submit_collection_write" do
      let(:queued) { { write: { id: "01JD8X4Q6R2W7N3K5M9P1T0VZC", state: "queued" } } }

      it "sends a POST request with the rows to the writes path and returns the queued write (202)" do
        write = { data: [{ sku: "A-100", price: 21 }, { sku: "A-101", deleted: true }] }
        stub = stub_request(:post, api_uri('/v1/collections/3/writes'))
          .with(headers: request_headers, body: json(write))
          .to_return(status: 202, body: queued.to_json, headers: {})

        expect(client.submit_collection_write(3, write)).to eq(JSON.parse(queued.to_json))
        expect(client.submit_collection_write("3", write)).to eq(JSON.parse(queued.to_json))
        expect(stub).to have_been_requested.twice
      end

      it "sends a url or a source file as given" do
        [{ url: "https://example.com/products.csv" }, { "source_id" => "src_1", "path" => "daily/products.csv" }].each do |write|
          stub = stub_request(:post, api_uri('/v1/collections/3/writes'))
            .with(body: json(write))
            .to_return(status: 202, body: queued.to_json, headers: {})

          client.submit_collection_write(3, write)

          expect(stub).to have_been_requested
        end
      end

      it "raises an error when an argument is invalid" do
        [nil, "", "abc", "3/../1", 1.5, -3].each do |collection_id|
          expect {
            client.submit_collection_write(collection_id, data: [])
          }.to raise_error(ArgumentError, "collection_id must be a whole number")
        end

        [nil, [{ sku: "A-100" }], "data"].each do |bad|
          expect {
            client.submit_collection_write(3, bad)
          }.to raise_error(ArgumentError, "write must be a hash")
        end
      end

      it "handles a write the API can't queue (422)" do
        err_json = { errors: [{ detail: "the collection has no key field", status: "422" }] }.to_json
        stub_request(:post, api_uri('/v1/collections/3/writes'))
          .to_return(status: 422, body: err_json, headers: {})

        expect { client.submit_collection_write(3, data: [{ sku: "A-100" }]) }.to(
          raise_error(Customerio::InvalidResponse) { |error|
            expect(error.message).to eq(err_json)
            expect(error.code).to eq("422")
          }
        )
      end
    end

    describe "#set_collection_sync" do
      let(:sync) { { source_id: "src_1", prefix: "daily/", poll_hours: 6 } }
      let(:body) { { sync: { collection_id: 3, source_id: "src_1", prefix: "daily/", poll_hours: 6, state: "active" } } }

      it "sends a PUT request with the sync to the sync path" do
        stub = stub_request(:put, api_uri('/v1/collections/3/sync'))
          .with(headers: request_headers, body: json(sync))
          .to_return(status: 200, body: body.to_json, headers: {})

        expect(client.set_collection_sync(3, sync)).to eq(JSON.parse(body.to_json))
        expect(client.set_collection_sync("3", sync)).to eq(JSON.parse(body.to_json))
        expect(stub).to have_been_requested.twice
      end

      it "sends a sync with only a source id, with string keys" do
        stub = stub_request(:put, api_uri('/v1/collections/3/sync'))
          .with(body: json(source_id: "src_1"))
          .to_return(status: 200, body: body.to_json, headers: {})

        client.set_collection_sync(3, "source_id" => "src_1")

        expect(stub).to have_been_requested
      end

      it "raises an error when an argument is invalid" do
        [nil, "", "abc", 1.5].each do |collection_id|
          expect {
            client.set_collection_sync(collection_id, sync)
          }.to raise_error(ArgumentError, "collection_id must be a whole number")
        end

        [nil, "src_1", []].each do |bad|
          expect {
            client.set_collection_sync(3, bad)
          }.to raise_error(ArgumentError, "sync must be a hash")
        end

        [nil, "", "  ", 1].each do |source_id|
          expect {
            client.set_collection_sync(3, sync.merge(source_id: source_id))
          }.to raise_error(ArgumentError, "source_id must be a non-empty string")
        end

        expect {
          client.set_collection_sync(3, prefix: "daily/")
        }.to raise_error(ArgumentError, "source_id must be a non-empty string")
      end

      it "handles a sync the API can't accept (422)" do
        stub_request(:put, api_uri('/v1/collections/3/sync'))
          .to_return(status: 422, body: "no-key-field", headers: {})

        expect { client.set_collection_sync(3, sync) }.to(
          raise_error(Customerio::InvalidResponse) { |error| expect(error.code).to eq("422") }
        )
      end
    end

    describe "#poll_collection_sync" do
      it "sends a POST request with no body to the poll path (202)" do
        stub = stub_request(:post, api_uri('/v1/collections/3/sync/poll'))
          .with(headers: get_request_headers)
          .to_return(status: 202, body: "{}", headers: {})

        expect(client.poll_collection_sync(3)).to eq({})
        expect(client.poll_collection_sync("3")).to eq({})
        expect(stub).to have_been_requested.twice
        expect(
          a_request(:post, api_uri('/v1/collections/3/sync/poll')).with { |request|
            request.body.to_s.empty? && request.headers["Content-Type"] != "application/json"
          }
        ).to have_been_made.twice
      end

      it "raises an error when the collection id is not a whole number" do
        [nil, "", "abc", "3/../1", 1.5, -3].each do |collection_id|
          expect {
            client.poll_collection_sync(collection_id)
          }.to raise_error(ArgumentError, "collection_id must be a whole number")
        end
      end

      it "handles a collection without a sync (404)" do
        stub_request(:post, api_uri('/v1/collections/3/sync/poll'))
          .to_return(status: 404, body: "not found", headers: {})

        expect { client.poll_collection_sync(3) }.to(
          raise_error(Customerio::InvalidResponse) { |error| expect(error.code).to eq("404") }
        )
      end
    end

    describe "#delete_collection_sync" do
      it "sends a DELETE request to the sync path and returns nil on 204" do
        stub = stub_request(:delete, api_uri('/v1/collections/3/sync'))
          .with(headers: get_request_headers)
          .to_return(status: 204, body: "", headers: {})

        expect(client.delete_collection_sync(3)).to be_nil
        expect(client.delete_collection_sync("3")).to be_nil
        expect(stub).to have_been_requested.twice
      end

      it "raises an error when the collection id is not a whole number" do
        [nil, "", "abc", 1.5, -3].each do |collection_id|
          expect {
            client.delete_collection_sync(collection_id)
          }.to raise_error(ArgumentError, "collection_id must be a whole number")
        end
      end

      it "handles a collection without a sync (404)" do
        stub_request(:delete, api_uri('/v1/collections/3/sync'))
          .to_return(status: 404, body: "not found", headers: {})

        expect { client.delete_collection_sync(3) }.to(
          raise_error(Customerio::InvalidResponse) { |error| expect(error.code).to eq("404") }
        )
      end
    end

    describe "#create_collection_source" do
      let(:source) do
        {
          name: "exports", provider: "s3", bucket: "acme-exports", prefix: "imports", region: "us-east-1",
          credentials: { access_key_id: "AKIDEXAMPLE", secret_access_key: "secret" },
        }
      end
      let(:body) { { source: { id: "src_1", name: "exports", provider: "s3", bucket: "acme-exports", prefix: "imports", region: "us-east-1" } } }

      it "sends a POST request with the source to the sources path" do
        stub = stub_request(:post, api_uri('/v1/collections/sources'))
          .with(headers: request_headers, body: json(source))
          .to_return(status: 200, body: body.to_json, headers: {})

        expect(client.create_collection_source(source)).to eq(JSON.parse(body.to_json))
        expect(stub).to have_been_requested
      end

      it "sends an azure source as given, with string keys" do
        input = { "name" => "exports", "provider" => "azure", "credentials" => { "sas_url" => "https://acme.blob.core.windows.net/exports?sp=rl" } }
        stub = stub_request(:post, api_uri('/v1/collections/sources'))
          .with(body: json(input))
          .to_return(status: 200, body: body.to_json, headers: {})

        client.create_collection_source(input)

        expect(stub).to have_been_requested
      end

      it "raises an error when an argument is invalid" do
        [nil, "exports", [source]].each do |bad|
          expect {
            client.create_collection_source(bad)
          }.to raise_error(ArgumentError, "source must be a hash")
        end

        [nil, "", "  ", 1].each do |name|
          expect {
            client.create_collection_source(source.merge(name: name))
          }.to raise_error(ArgumentError, "name must be a non-empty string")
        end

        expect {
          client.create_collection_source(source.except(:name))
        }.to raise_error(ArgumentError, "name must be a non-empty string")
      end

      it "raises the API's error without sending when the provider is missing" do
        [source.except(:provider), source.merge(provider: nil), source.merge(provider: ""), source.merge(provider: "  ")].each do |bad|
          expect {
            client.create_collection_source(bad)
          }.to raise_error(ArgumentError, "provider must be s3, gcs or azure")
        end

        expect(a_request(:any, api_uri('/v1/collections/sources'))).not_to have_been_made
      end

      it "raises the API's error without sending when the credentials are missing or empty" do
        {
          "s3" => "an s3 source needs access_key_id and secret_access_key",
          "S3" => "an s3 source needs access_key_id and secret_access_key",
          "gcs" => "a gcs source needs service_account_key",
          "azure" => "sas_url must be an https URL on blob.core.windows.net",
        }.each do |provider, message|
          [source.except(:credentials), source.merge(credentials: nil), source.merge(credentials: {})].each do |bad|
            expect {
              client.create_collection_source(bad.merge(provider: provider))
            }.to raise_error(ArgumentError, message)
          end
        end

        input = { "name" => "exports", "provider" => "gcs", "bucket" => "acme-exports" }
        expect {
          client.create_collection_source(input)
        }.to raise_error(ArgumentError, "a gcs source needs service_account_key")

        expect(a_request(:any, api_uri('/v1/collections/sources'))).not_to have_been_made
      end

      it "sends a source with a provider and credentials exactly as before" do
        body = '{"name":"exports","provider":"s3","bucket":"acme-exports","prefix":"imports","region":"us-east-1",' \
               '"credentials":{"access_key_id":"AKIDEXAMPLE","secret_access_key":"secret"}}'
        stub = stub_request(:post, api_uri('/v1/collections/sources'))
          .with(headers: request_headers, body: body)
          .to_return(status: 200, body: { source: { id: "src_1" } }.to_json, headers: {})

        client.create_collection_source(source)

        expect(stub).to have_been_requested
      end

      it "handles a bucket the API can't read (422)" do
        err_json = { errors: [{ detail: "can't read the bucket with these credentials", status: "422" }] }.to_json
        stub_request(:post, api_uri('/v1/collections/sources'))
          .to_return(status: 422, body: err_json, headers: {})

        expect { client.create_collection_source(source) }.to(
          raise_error(Customerio::InvalidResponse) { |error|
            expect(error.message).to eq(err_json)
            expect(error.code).to eq("422")
          }
        )
      end
    end

    describe "#check_collection_source" do
      it "sends a POST request with no body to the check path, with the id escaped" do
        body = { readable: true }
        stub = stub_request(:post, api_uri('/v1/collections/sources/src_1/check'))
          .with(headers: get_request_headers)
          .to_return(status: 200, body: body.to_json, headers: {})
        escaped = stub_request(:post, api_uri('/v1/collections/sources/a%2Fb/check'))
          .to_return(status: 200, body: body.to_json, headers: {})

        expect(client.check_collection_source("src_1")).to eq("readable" => true)
        client.check_collection_source("a/b")

        expect(stub).to have_been_requested
        expect(escaped).to have_been_requested
        expect(
          a_request(:post, api_uri('/v1/collections/sources/src_1/check')).with { |request|
            request.body.to_s.empty? && request.headers["Content-Type"] != "application/json"
          }
        ).to have_been_made
      end

      it "raises an error when the source id is missing or not a string" do
        [nil, "", "  ", 1].each do |source_id|
          expect {
            client.check_collection_source(source_id)
          }.to raise_error(ArgumentError, "source_id must be a non-empty string")
        end
      end

      it "handles a bucket the API can no longer read (422)" do
        stub_request(:post, api_uri('/v1/collections/sources/src_1/check'))
          .to_return(status: 422, body: "unreadable", headers: {})

        expect { client.check_collection_source("src_1") }.to(
          raise_error(Customerio::InvalidResponse) { |error| expect(error.code).to eq("422") }
        )
      end
    end

    describe "#delete_collection_source" do
      it "sends a DELETE request to the source path, with the id escaped, and returns nil on 204" do
        stub = stub_request(:delete, api_uri('/v1/collections/sources/src_1'))
          .with(headers: get_request_headers)
          .to_return(status: 204, body: "", headers: {})
        escaped = stub_request(:delete, api_uri('/v1/collections/sources/a%2Fb'))
          .to_return(status: 204, body: "", headers: {})

        expect(client.delete_collection_source("src_1")).to be_nil
        expect(client.delete_collection_source("a/b")).to be_nil

        expect(stub).to have_been_requested
        expect(escaped).to have_been_requested
      end

      it "raises an error when the source id is missing or not a string" do
        [nil, "", "  ", 1].each do |source_id|
          expect {
            client.delete_collection_source(source_id)
          }.to raise_error(ArgumentError, "source_id must be a non-empty string")
        end
      end

      it "handles an unknown source (404)" do
        stub_request(:delete, api_uri('/v1/collections/sources/nope'))
          .to_return(status: 404, body: "not found", headers: {})

        expect { client.delete_collection_source("nope") }.to(
          raise_error(Customerio::InvalidResponse) { |error| expect(error.code).to eq("404") }
        )
      end
    end
  end

  context "assets" do
    def get_request_headers
      { 'Authorization': "Bearer #{app_key}", 'User-Agent': 'Customer.io Ruby Client/' + Customerio::VERSION }
    end

    # Splits a multipart/form-data request body into
    # { name => { headers: "...", value: "..." } }, checking its boundary.
    def multipart_parts(request)
      boundary = request.headers["Content-Type"][/\Amultipart\/form-data; boundary=(\S+)\z/, 1]
      expect(boundary).not_to be_nil
      body = request.body.b
      expect(body).to end_with("--#{boundary}--\r\n")

      body.split("--#{boundary}")[1...-1].to_h do |part|
        headers, value = part.delete_prefix("\r\n").delete_suffix("\r\n").split("\r\n\r\n", 2)
        [headers[/name="([^"]*)"/, 1], { headers: headers, value: value }]
      end
    end

    let(:asset) do
      {
        id: 41, name: "logo.png", parent_folder_id: 12, path: "https://example.com/images/logo.png",
        size: 68, created: 1773856017, updated: 1773856017,
      }
    end

    let(:folder) do
      { id: 12, name: "Banners", parent_folder_id: nil, created: 1773856017, updated: 1773856017 }
    end

    let(:png) { "\x89PNG\r\n\x1A\n\x00\x00\x00\rIHDR".b }

    describe "#list_assets" do
      it "sends a GET request to the assets path" do
        body = { assets: [asset], meta: { pagination: { page: 1, limit: 1000, total: 1 }, filters: { parent_folder_id: nil, direct_descendants_only: false } } }
        stub = stub_request(:get, api_uri('/v1/assets'))
          .with(headers: get_request_headers)
          .to_return(status: 200, body: body.to_json, headers: {})

        expect(client.list_assets).to eq(JSON.parse(body.to_json))
        expect(stub).to have_been_requested
        expect(
          a_request(:get, api_uri('/v1/assets')).with { |request|
            request.body.nil? && !request.headers.key?("Content-Type")
          }
        ).to have_been_made
      end

      it "sends the folder filter and paging options, and drops nil values and unknown keys" do
        stub = stub_request(:get, api_uri('/v1/assets?parent_folder_id=12&direct_descendants_only=true&page=2&limit=50'))
          .to_return(status: 200, body: { assets: [], meta: {} }.to_json, headers: {})
        falsey = stub_request(:get, api_uri('/v1/assets?parent_folder_id=0&direct_descendants_only=false'))
          .to_return(status: 200, body: { assets: [], meta: {} }.to_json, headers: {})

        client.list_assets(parent_folder_id: 12, direct_descendants_only: true, page: 2, limit: 50, sort: "asc", name: nil)
        client.list_assets(parent_folder_id: 0, direct_descendants_only: false, page: nil)

        expect(stub).to have_been_requested
        expect(falsey).to have_been_requested
      end

      it "raises an error when options is not a hash" do
        expect { client.list_assets("page=2") }.to raise_error(ArgumentError, "options must be a hash")
      end

      it "handles a bad option (400)" do
        stub_request(:get, api_uri('/v1/assets?limit=0'))
          .to_return(status: 400, body: { meta: { error: "limit must be an integer between 1 and 10000" } }.to_json, headers: {})

        expect { client.list_assets(limit: 0) }.to(
          raise_error(Customerio::InvalidResponse) { |error|
            expect(error.code).to eq("400")
            expect(error.message).to eq("limit must be an integer between 1 and 10000")
          }
        )
      end
    end

    describe "#get_asset" do
      it "sends a GET request to the asset path" do
        body = { asset: asset }
        stub = stub_request(:get, api_uri('/v1/assets/files/41'))
          .with(headers: get_request_headers)
          .to_return(status: 200, body: body.to_json, headers: {})

        expect(client.get_asset(41)).to eq(JSON.parse(body.to_json))
        expect(client.get_asset("41")).to eq(JSON.parse(body.to_json))
        expect(stub).to have_been_requested.twice
      end

      it "raises an error when the asset id is not a whole number" do
        [nil, "", "abc", "41/../1", "1.5", 1.5, -41].each do |asset_id|
          expect {
            client.get_asset(asset_id)
          }.to raise_error(ArgumentError, "asset_id must be a whole number")
        end
      end

      it "handles an unknown asset (404)" do
        stub_request(:get, api_uri('/v1/assets/files/40'))
          .to_return(status: 404, body: "asset not found", headers: {})

        expect { client.get_asset(40) }.to(
          raise_error(Customerio::InvalidResponse) { |error| expect(error.code).to eq("404") }
        )
      end
    end

    describe "#create_asset" do
      it "uploads the file as multipart/form-data to the files path" do
        body = { asset: asset }
        stub = stub_request(:post, api_uri('/v1/assets/files'))
          .with(headers: get_request_headers)
          .to_return(status: 200, body: body.to_json, headers: {})

        expect(client.create_asset(data: png, filename: "logo.png", name: "Logo", parent_folder_id: 12)).to eq(JSON.parse(body.to_json))
        expect(stub).to have_been_requested
        expect(
          a_request(:post, api_uri('/v1/assets/files')).with { |request|
            parts = multipart_parts(request)
            expect(parts.keys).to eq(["file", "name", "parent_folder_id"])
            expect(parts["file"][:headers]).to eq(
              "Content-Disposition: form-data; name=\"file\"; filename=\"logo.png\"\r\nContent-Type: image/png"
            )
            expect(parts["file"][:value]).to eq(png)
            expect(parts["name"]).to eq(headers: "Content-Disposition: form-data; name=\"name\"", value: "Logo")
            expect(parts["parent_folder_id"][:value]).to eq("12")
            true
          }
        ).to have_been_made
      end

      it "sends only the file when no name or folder is given, and takes string keys" do
        stub_request(:post, api_uri('/v1/assets/files'))
          .to_return(status: 200, body: { asset: asset }.to_json, headers: {})

        client.create_asset("data" => png, "filename" => "logo.png")

        expect(
          a_request(:post, api_uri('/v1/assets/files')).with { |request|
            multipart_parts(request).keys == ["file"]
          }
        ).to have_been_made
      end

      it "takes the content type from the filename extension, or the one given" do
        stub_request(:post, api_uri('/v1/assets/files'))
          .to_return(status: 200, body: { asset: asset }.to_json, headers: {})

        types = []
        allow(client.instance_variable_get(:@client)).to receive(:request_multipart).and_wrap_original do |original, *args|
          types << args[2].first[2][:content_type]
          original.call(*args)
        end

        %w[a.bmp a.GIF a.jpeg a.JPG a.pdf a.png a.svg noextension].each do |filename|
          client.create_asset(data: png, filename: filename)
        end
        client.create_asset(data: png, filename: "logo.png", content_type: "image/gif")
        client.create_asset(data: png, filename: "logo.png", content_type: "")

        expect(types).to eq(
          ["image/bmp", "image/gif", "image/jpeg", "image/jpeg", "application/pdf", "image/png", nil, nil, "image/gif", "image/png"]
        )
      end

      it "sends a file part without a content type when none is known" do
        stub_request(:post, api_uri('/v1/assets/files'))
          .to_return(status: 200, body: { asset: asset }.to_json, headers: {})

        client.create_asset(data: "x", filename: "notes")

        expect(
          a_request(:post, api_uri('/v1/assets/files')).with { |request|
            multipart_parts(request)["file"][:headers] == "Content-Disposition: form-data; name=\"file\"; filename=\"notes\""
          }
        ).to have_been_made
      end

      it "reads the data from an IO" do
        stub_request(:post, api_uri('/v1/assets/files'))
          .to_return(status: 200, body: { asset: asset }.to_json, headers: {})

        client.create_asset(data: StringIO.new(png), filename: "logo.png")

        expect(
          a_request(:post, api_uri('/v1/assets/files')).with { |request|
            multipart_parts(request)["file"][:value] == png
          }
        ).to have_been_made
      end

      it "reads an IO in binary mode, so a transcoding encoding doesn't change the bytes" do
        stub_request(:post, api_uri('/v1/assets/files'))
          .to_return(status: 200, body: { asset: asset }.to_json, headers: {})

        bytes = (0x80..0xFF).to_a.pack("C*")
        file = Tempfile.new(["asset", ".png"])
        file.binmode
        file.write(bytes)
        file.close

        sent = nil
        allow(client.instance_variable_get(:@client)).to receive(:request_multipart).and_wrap_original do |original, *args|
          sent = args[2].first[1]
          original.call(*args)
        end

        File.open(file.path, "r:ISO-8859-1:UTF-8") do |io|
          client.create_asset(data: io, filename: "logo.png")
        end

        expect(sent.encoding).to eq(Encoding::BINARY)
        expect(sent.bytesize).to eq(128)
        expect(sent).to eq(bytes)
        expect(
          a_request(:post, api_uri('/v1/assets/files')).with { |request|
            multipart_parts(request)["file"][:value] == bytes
          }
        ).to have_been_made
      ensure
        file&.unlink
      end

      it "reads an IO from its current position" do
        stub_request(:post, api_uri('/v1/assets/files'))
          .to_return(status: 200, body: { asset: asset }.to_json, headers: {})

        io = StringIO.new("skip" + png)
        io.read(4)
        client.create_asset(data: io, filename: "logo.png")

        expect(
          a_request(:post, api_uri('/v1/assets/files')).with { |request|
            multipart_parts(request)["file"][:value] == png
          }
        ).to have_been_made
      end

      it "doesn't switch the caller's IO to binary mode" do
        stub_request(:post, api_uri('/v1/assets/files'))
          .to_return(status: 200, body: { asset: asset }.to_json, headers: {})

        file = Tempfile.new(["asset", ".png"])
        file.binmode
        file.write(png)
        file.close

        File.open(file.path, "r:ISO-8859-1:UTF-8") do |io|
          client.create_asset(data: io, filename: "logo.png")

          expect(io.binmode?).to eq(false)
          expect(io.external_encoding).to eq(Encoding::ISO_8859_1)
          expect(io.internal_encoding).to eq(Encoding::UTF_8)
        end
      ensure
        file&.unlink
      end

      it "leaves a StringIO's string as it was" do
        stub_request(:post, api_uri('/v1/assets/files'))
          .to_return(status: 200, body: { asset: asset }.to_json, headers: {})

        buffer = +"caf\u00e9"
        io = StringIO.new(buffer)
        client.create_asset(data: io, filename: "notes.pdf")

        expect(buffer.encoding).to eq(Encoding::UTF_8)
        expect(buffer + "\u00e9").to eq("caf\u00e9\u00e9")
        expect(
          a_request(:post, api_uri('/v1/assets/files')).with { |request|
            multipart_parts(request)["file"][:value] == "caf\u00e9".b
          }
        ).to have_been_made
      end

      it "uploads from a StringIO whose string was frozen after it was made" do
        stub_request(:post, api_uri('/v1/assets/files'))
          .to_return(status: 200, body: { asset: asset }.to_json, headers: {})

        buffer = +"%PDF-1.4"
        io = StringIO.new(buffer)
        buffer.freeze
        client.create_asset(data: io, filename: "notes.pdf")

        expect(
          a_request(:post, api_uri('/v1/assets/files')).with { |request|
            multipart_parts(request)["file"][:value] == "%PDF-1.4"
          }
        ).to have_been_made
      end

      it "reads an IO larger than one read" do
        stub_request(:post, api_uri('/v1/assets/files'))
          .to_return(status: 200, body: { asset: asset }.to_json, headers: {})

        bytes = Random.new(42).bytes(200 * 1024)
        client.create_asset(data: StringIO.new(bytes), filename: "big.png")

        expect(
          a_request(:post, api_uri('/v1/assets/files')).with { |request|
            multipart_parts(request)["file"][:value] == bytes
          }
        ).to have_been_made
      end

      it "escapes quotes and line breaks in the filename" do
        stub_request(:post, api_uri('/v1/assets/files'))
          .to_return(status: 200, body: { asset: asset }.to_json, headers: {})

        client.create_asset(data: png, filename: "a\"b\r\nc.png", name: "caf\u00e9")

        expect(
          a_request(:post, api_uri('/v1/assets/files')).with { |request|
            parts = multipart_parts(request)
            parts["file"][:headers].include?("filename=\"a%22b%0D%0Ac.png\"") &&
              parts["name"][:value] == "caf\u00e9".b
          }
        ).to have_been_made
      end

      it "raises an error when an argument is invalid" do
        [nil, "logo.png", []].each do |bad|
          expect { client.create_asset(bad) }.to raise_error(ArgumentError, "file must be a hash")
        end

        [nil, 1, ["x"]].each do |data|
          expect {
            client.create_asset(data: data, filename: "logo.png")
          }.to raise_error(ArgumentError, "data must be a string or an IO")
        end

        [nil, "", "  ", 1].each do |filename|
          expect {
            client.create_asset(data: png, filename: filename)
          }.to raise_error(ArgumentError, "filename must be a non-empty string")
        end

        ["", "abc", 1.5, -1].each do |parent_folder_id|
          expect {
            client.create_asset(data: png, filename: "logo.png", parent_folder_id: parent_folder_id)
          }.to raise_error(ArgumentError, "parent_folder_id must be a whole number")
        end

        expect(a_request(:post, api_uri('/v1/assets/files'))).not_to have_been_made
      end

      it "handles a refused file (400) and a taken name (409)" do
        stub_request(:post, api_uri('/v1/assets/files'))
          .to_return(status: 400, body: { meta: { error: "File is larger than 2 MB" } }.to_json, headers: {})
          .then.to_return(status: 409, body: "exists", headers: {})

        expect { client.create_asset(data: png, filename: "logo.png") }.to(
          raise_error(Customerio::InvalidResponse) { |error|
            expect(error.code).to eq("400")
            expect(error.message).to eq("File is larger than 2 MB")
          }
        )
        expect { client.create_asset(data: png, filename: "logo.png") }.to(
          raise_error(Customerio::InvalidResponse) { |error| expect(error.code).to eq("409") }
        )
      end
    end

    describe "#update_asset" do
      it "sends a PUT request with the updates to the asset path and returns nil on 204" do
        stub = stub_request(:put, api_uri('/v1/assets/files/41'))
          .with(headers: request_headers, body: json(name: "logo-2.png", parent_folder_id: nil))
          .to_return(status: 204, body: "", headers: {})

        expect(client.update_asset(41, name: "logo-2.png", parent_folder_id: nil)).to be_nil
        expect(client.update_asset("41", name: "logo-2.png", parent_folder_id: nil)).to be_nil
        expect(stub).to have_been_requested.twice
      end

      it "raises an error when an argument is invalid" do
        [nil, "", "abc", 1.5, -41].each do |asset_id|
          expect {
            client.update_asset(asset_id, name: "logo.png")
          }.to raise_error(ArgumentError, "asset_id must be a whole number")
        end

        [nil, "logo.png", []].each do |bad|
          expect {
            client.update_asset(41, bad)
          }.to raise_error(ArgumentError, "updates must be a hash")
        end
      end

      it "handles a taken name (409)" do
        stub_request(:put, api_uri('/v1/assets/files/41'))
          .to_return(status: 409, body: "exists", headers: {})

        expect { client.update_asset(41, name: "taken.png") }.to(
          raise_error(Customerio::InvalidResponse) { |error| expect(error.code).to eq("409") }
        )
      end
    end

    describe "#delete_asset" do
      it "sends a DELETE request to the asset path and returns nil on 204" do
        stub = stub_request(:delete, api_uri('/v1/assets/files/41'))
          .with(headers: get_request_headers)
          .to_return(status: 204, body: "", headers: {})

        expect(client.delete_asset(41)).to be_nil
        expect(client.delete_asset("41")).to be_nil
        expect(stub).to have_been_requested.twice
      end

      it "raises an error when the asset id is not a whole number" do
        [nil, "", "abc", 1.5, -41].each do |asset_id|
          expect {
            client.delete_asset(asset_id)
          }.to raise_error(ArgumentError, "asset_id must be a whole number")
        end
      end

      it "handles an asset in use (400)" do
        stub_request(:delete, api_uri('/v1/assets/files/41'))
          .to_return(status: 400, body: { meta: { error: "asset is in use" } }.to_json, headers: {})

        expect { client.delete_asset(41) }.to(
          raise_error(Customerio::InvalidResponse) { |error| expect(error.code).to eq("400") }
        )
      end
    end

    describe "#list_asset_folders" do
      it "sends a GET request to the folders path" do
        body = { folders: [folder], meta: { pagination: { page: 1, limit: 1000, total: 1 }, filters: { parent_folder_id: nil, direct_descendants_only: false } } }
        stub = stub_request(:get, api_uri('/v1/assets/folders'))
          .with(headers: get_request_headers)
          .to_return(status: 200, body: body.to_json, headers: {})

        expect(client.list_asset_folders).to eq(JSON.parse(body.to_json))
        expect(stub).to have_been_requested
      end

      it "sends the folder filter and paging options, and drops nil values and unknown keys" do
        stub = stub_request(:get, api_uri('/v1/assets/folders?parent_folder_id=12&direct_descendants_only=false&page=3&limit=10'))
          .to_return(status: 200, body: { folders: [], meta: {} }.to_json, headers: {})

        client.list_asset_folders(parent_folder_id: 12, direct_descendants_only: false, page: 3, limit: 10, name: "x", sort: nil)

        expect(stub).to have_been_requested
      end

      it "raises an error when options is not a hash" do
        expect { client.list_asset_folders(nil) }.to raise_error(ArgumentError, "options must be a hash")
      end
    end

    describe "#get_asset_folder" do
      it "sends a GET request to the folder path" do
        body = { folder: folder }
        stub = stub_request(:get, api_uri('/v1/assets/folders/12'))
          .with(headers: get_request_headers)
          .to_return(status: 200, body: body.to_json, headers: {})

        expect(client.get_asset_folder(12)).to eq(JSON.parse(body.to_json))
        expect(client.get_asset_folder("12")).to eq(JSON.parse(body.to_json))
        expect(stub).to have_been_requested.twice
      end

      it "raises an error when the folder id is not a whole number" do
        [nil, "", "abc", "12/../1", 1.5, -12].each do |folder_id|
          expect {
            client.get_asset_folder(folder_id)
          }.to raise_error(ArgumentError, "folder_id must be a whole number")
        end
      end

      it "handles an unknown folder (404)" do
        stub_request(:get, api_uri('/v1/assets/folders/11'))
          .to_return(status: 404, body: "folder not found", headers: {})

        expect { client.get_asset_folder(11) }.to(
          raise_error(Customerio::InvalidResponse) { |error| expect(error.code).to eq("404") }
        )
      end
    end

    describe "#create_asset_folder" do
      it "sends a POST request with the folder to the folders path" do
        new_folder = { name: "Banners", parent_folder_id: 3 }
        body = { folder: folder.merge(parent_folder_id: 3) }
        stub = stub_request(:post, api_uri('/v1/assets/folders'))
          .with(headers: request_headers, body: json(new_folder))
          .to_return(status: 200, body: body.to_json, headers: {})

        expect(client.create_asset_folder(new_folder)).to eq(JSON.parse(body.to_json))
        expect(stub).to have_been_requested
      end

      it "takes a string name key" do
        stub = stub_request(:post, api_uri('/v1/assets/folders'))
          .with(body: json("name" => "Banners"))
          .to_return(status: 200, body: { folder: folder }.to_json, headers: {})

        client.create_asset_folder("name" => "Banners")

        expect(stub).to have_been_requested
      end

      it "raises an error when an argument is invalid" do
        [nil, "Banners", []].each do |bad|
          expect { client.create_asset_folder(bad) }.to raise_error(ArgumentError, "folder must be a hash")
        end

        [{}, { name: nil }, { name: "" }, { name: "  " }, { name: 1 }].each do |bad|
          expect { client.create_asset_folder(bad) }.to raise_error(ArgumentError, "name must be a non-empty string")
        end
      end

      it "handles a taken name (409)" do
        stub_request(:post, api_uri('/v1/assets/folders'))
          .to_return(status: 409, body: "exists", headers: {})

        expect { client.create_asset_folder(name: "Banners") }.to(
          raise_error(Customerio::InvalidResponse) { |error| expect(error.code).to eq("409") }
        )
      end
    end

    describe "#update_asset_folder" do
      it "sends a PUT request with the updates to the folder path and returns nil on 204" do
        stub = stub_request(:put, api_uri('/v1/assets/folders/12'))
          .with(headers: request_headers, body: json(name: "Headers"))
          .to_return(status: 204, body: "", headers: {})

        expect(client.update_asset_folder(12, name: "Headers")).to be_nil
        expect(client.update_asset_folder("12", name: "Headers")).to be_nil
        expect(stub).to have_been_requested.twice
      end

      it "raises an error when an argument is invalid" do
        [nil, "", "abc", 1.5, -12].each do |folder_id|
          expect {
            client.update_asset_folder(folder_id, name: "Headers")
          }.to raise_error(ArgumentError, "folder_id must be a whole number")
        end

        [nil, "Headers", []].each do |bad|
          expect {
            client.update_asset_folder(12, bad)
          }.to raise_error(ArgumentError, "updates must be a hash")
        end
      end

      it "handles a move into its own subfolder (400)" do
        stub_request(:put, api_uri('/v1/assets/folders/12'))
          .to_return(status: 400, body: { meta: { error: "cycle" } }.to_json, headers: {})

        expect { client.update_asset_folder(12, parent_folder_id: 13) }.to(
          raise_error(Customerio::InvalidResponse) { |error| expect(error.code).to eq("400") }
        )
      end
    end

    describe "#delete_asset_folder" do
      it "sends a DELETE request to the folder path and returns nil" do
        stub = stub_request(:delete, api_uri('/v1/assets/folders/12'))
          .with(headers: get_request_headers)
          .to_return(status: 204, body: "", headers: {})
          .then.to_return(status: 200, body: "null", headers: {})

        expect(client.delete_asset_folder(12)).to be_nil
        expect(client.delete_asset_folder("12")).to be_nil
        expect(stub).to have_been_requested.twice
      end

      it "raises an error when the folder id is not a whole number" do
        [nil, "", "abc", 1.5, -12].each do |folder_id|
          expect {
            client.delete_asset_folder(folder_id)
          }.to raise_error(ArgumentError, "folder_id must be a whole number")
        end
      end

      it "handles a folder that isn't empty (400)" do
        stub_request(:delete, api_uri('/v1/assets/folders/12'))
          .to_return(status: 400, body: { meta: { error: "folder is not empty" } }.to_json, headers: {})

        expect { client.delete_asset_folder(12) }.to(
          raise_error(Customerio::InvalidResponse) { |error| expect(error.code).to eq("400") }
        )
      end
    end
  end

  context "sender identities" do
    def get_request_headers
      { 'Authorization': "Bearer #{app_key}", 'User-Agent': 'Customer.io Ruby Client/' + Customerio::VERSION }
    end

    let(:sender_identity) do
      {
        id: 4534,
        deduplicate_id: "4534:1478035647",
        name: "Cher Ami",
        email: "test@example.com",
        phone: "",
        address: "Cher Ami <test@example.com>",
        template_type: "email",
        auto_generated: false,
        hidden: false,
      }
    end

    describe "#list_sender_identities" do
      it "sends a GET request to the sender identities path with no query string" do
        body = { sender_identities: [sender_identity], next: "NDUzNA==" }

        stub = stub_request(:get, api_uri('/v1/sender_identities'))
          .with(headers: get_request_headers)
          .to_return(status: 200, body: body.to_json, headers: {})

        expect(client.list_sender_identities).to eq(JSON.parse(body.to_json))
        expect(client.list_sender_identities({})).to eq(JSON.parse(body.to_json))
        expect(stub).to have_been_requested.twice
      end

      it "sends no body and no Content-Type" do
        stub_request(:get, api_uri('/v1/sender_identities'))
          .to_return(status: 200, body: { sender_identities: [], next: "" }.to_json, headers: {})

        client.list_sender_identities

        expect(
          a_request(:get, api_uri('/v1/sender_identities')).with { |request|
            request.body.nil? && !request.headers.key?("Content-Type")
          }
        ).to have_been_made
      end

      it "sends start, limit, sort and hidden as a query string, drops other keys and nil values" do
        stub = stub_request(:get, api_uri('/v1/sender_identities'))
          .with(headers: get_request_headers, query: { start: "NDUzNA==", limit: "2", sort: "desc", hidden: "true" })
          .to_return(status: 200, body: { sender_identities: [], next: "" }.to_json, headers: {})

        client.list_sender_identities(start: "NDUzNA==", limit: 2, sort: "desc", hidden: true, type: "email")
        client.list_sender_identities(start: "NDUzNA==", limit: 2, sort: "desc", hidden: true, name: nil)

        expect(stub).to have_been_requested.twice
      end

      it "sends hidden: false as false" do
        stub = stub_request(:get, api_uri('/v1/sender_identities'))
          .with(headers: get_request_headers, query: { hidden: "false" })
          .to_return(status: 200, body: { sender_identities: [], next: "" }.to_json, headers: {})

        client.list_sender_identities(hidden: false)

        expect(stub).to have_been_requested
      end

      it "does not send a nil hidden" do
        stub = stub_request(:get, api_uri('/v1/sender_identities'))
          .with(headers: get_request_headers, query: { limit: "5" })
          .to_return(status: 200, body: { sender_identities: [], next: "" }.to_json, headers: {})

        client.list_sender_identities(limit: 5, hidden: nil)

        expect(stub).to have_been_requested
      end

      it "raises an error when options is not a hash" do
        expect {
          client.list_sender_identities("limit=2")
        }.to raise_error(ArgumentError, "options must be a hash")
      end

      it "handles other failures (5xx)" do
        stub_request(:get, api_uri('/v1/sender_identities'))
          .to_return(status: 500, body: "Server unavailable", headers: {})

        expect { client.list_sender_identities }.to(
          raise_error(Customerio::InvalidResponse) { |error|
            expect(error.message).to eq("Server unavailable")
            expect(error.code).to eq("500")
          }
        )
      end
    end

    describe "#get_sender_identity" do
      it "sends a GET request to the sender identity path" do
        body = { sender_identity: sender_identity }

        stub = stub_request(:get, api_uri('/v1/sender_identities/4534'))
          .with(headers: get_request_headers)
          .to_return(status: 200, body: body.to_json, headers: {})

        expect(client.get_sender_identity(4534)).to eq(JSON.parse(body.to_json))
        expect(client.get_sender_identity("4534")).to eq(JSON.parse(body.to_json))
        expect(stub).to have_been_requested.twice
      end

      it "raises an error when the sender id is not a whole number" do
        [nil, "", "abc", "4534/used_by", "1.5", 1.5, -4534, "4534\n"].each do |sender_id|
          expect {
            client.get_sender_identity(sender_id)
          }.to raise_error(ArgumentError, "sender_id must be a whole number")
        end
      end

      it "handles failures (404)" do
        stub_request(:get, api_uri('/v1/sender_identities/4534'))
          .to_return(status: 404, body: "not found", headers: {})

        expect { client.get_sender_identity(4534) }.to(
          raise_error(Customerio::InvalidResponse) { |error|
            expect(error.message).to eq("not found")
            expect(error.code).to eq("404")
          }
        )
      end
    end

    describe "#get_sender_identity_used_by" do
      it "sends a GET request to the used_by path" do
        body = { campaigns: [3, 7], sent_newsletters: [12], draft_newsletters: [] }

        stub = stub_request(:get, api_uri('/v1/sender_identities/4534/used_by'))
          .with(headers: get_request_headers)
          .to_return(status: 200, body: body.to_json, headers: {})

        expect(client.get_sender_identity_used_by(4534)).to eq(JSON.parse(body.to_json))
        expect(client.get_sender_identity_used_by("4534")).to eq(JSON.parse(body.to_json))
        expect(stub).to have_been_requested.twice
      end

      it "sends no body and no Content-Type" do
        stub_request(:get, api_uri('/v1/sender_identities/4534/used_by'))
          .to_return(status: 200, body: { campaigns: [], sent_newsletters: [], draft_newsletters: [] }.to_json, headers: {})

        client.get_sender_identity_used_by(4534)

        expect(
          a_request(:get, api_uri('/v1/sender_identities/4534/used_by')).with { |request|
            request.body.nil? && !request.headers.key?("Content-Type")
          }
        ).to have_been_made
      end

      it "raises an error when the sender id is not a whole number" do
        [nil, "", "abc", "1.5", 1.5, -4534].each do |sender_id|
          expect {
            client.get_sender_identity_used_by(sender_id)
          }.to raise_error(ArgumentError, "sender_id must be a whole number")
        end
      end

      it "handles failures (404)" do
        stub_request(:get, api_uri('/v1/sender_identities/4534/used_by'))
          .to_return(status: 404, body: "not found", headers: {})

        expect { client.get_sender_identity_used_by(4534) }.to(
          raise_error(Customerio::InvalidResponse) { |error|
            expect(error.message).to eq("not found")
            expect(error.code).to eq("404")
          }
        )
      end
    end
  end

  context "subscription center" do
    def get_request_headers
      { 'Authorization': "Bearer #{app_key}", 'User-Agent': 'Customer.io Ruby Client/' + Customerio::VERSION }
    end

    describe "#list_subscription_topics" do
      it "sends a GET request to the subscription topics path" do
        body = {
          topics: [
            { id: 4, identifier: "topic_4", name: "Product Updates", description: "Releases", subscribed_by_default: false },
          ],
        }

        stub = stub_request(:get, api_uri('/v1/subscription_topics'))
          .with(headers: get_request_headers)
          .to_return(status: 200, body: body.to_json, headers: {})

        expect(client.list_subscription_topics).to eq(JSON.parse(body.to_json))
        expect(stub).to have_been_requested
      end

      it "sends no body and no Content-Type" do
        stub_request(:get, api_uri('/v1/subscription_topics'))
          .to_return(status: 200, body: { topics: [] }.to_json, headers: {})

        expect(client.list_subscription_topics).to eq("topics" => [])

        expect(
          a_request(:get, api_uri('/v1/subscription_topics')).with { |request|
            request.body.nil? && !request.headers.key?("Content-Type")
          }
        ).to have_been_made
      end

      it "handles failures (5xx)" do
        stub_request(:get, api_uri('/v1/subscription_topics'))
          .to_return(status: 500, body: "Server unavailable", headers: {})

        expect { client.list_subscription_topics }.to(
          raise_error(Customerio::InvalidResponse) { |error|
            expect(error.message).to eq("Server unavailable")
            expect(error.code).to eq("500")
          }
        )
      end
    end

    describe "#list_subscription_channels" do
      it "sends a GET request to the subscription channels path" do
        body = {
          channels: [
            { id: 1, type: "email", name: "Email", description: "Email messages", subscribed_by_default: true },
          ],
        }

        stub = stub_request(:get, api_uri('/v1/subscription_channels'))
          .with(headers: get_request_headers)
          .to_return(status: 200, body: body.to_json, headers: {})

        expect(client.list_subscription_channels).to eq(JSON.parse(body.to_json))
        expect(stub).to have_been_requested
      end

      it "sends no body and no Content-Type" do
        stub_request(:get, api_uri('/v1/subscription_channels'))
          .to_return(status: 200, body: { channels: [] }.to_json, headers: {})

        expect(client.list_subscription_channels).to eq("channels" => [])

        expect(
          a_request(:get, api_uri('/v1/subscription_channels')).with { |request|
            request.body.nil? && !request.headers.key?("Content-Type")
          }
        ).to have_been_made
      end

      it "handles failures (5xx)" do
        stub_request(:get, api_uri('/v1/subscription_channels'))
          .to_return(status: 500, body: "Server unavailable", headers: {})

        expect { client.list_subscription_channels }.to(
          raise_error(Customerio::InvalidResponse) { |error|
            expect(error.message).to eq("Server unavailable")
            expect(error.code).to eq("500")
          }
        )
      end
    end

    describe "#get_subscription_center_token" do
      let(:token_body) { { token: "signed-token", url: "https://track.customer.io/u/i/signed-token" } }

      it "sends a GET request to the person's token path" do
        stub = stub_request(:get, api_uri('/v1/subscription_center/5/token'))
          .with(headers: get_request_headers)
          .to_return(status: 200, body: token_body.to_json, headers: {})

        expect(client.get_subscription_center_token("5")).to eq(JSON.parse(token_body.to_json))
        expect(client.get_subscription_center_token(5)).to eq(JSON.parse(token_body.to_json))
        expect(stub).to have_been_requested.twice
      end

      it "sends no body and no Content-Type" do
        stub_request(:get, api_uri('/v1/subscription_center/5/token'))
          .to_return(status: 200, body: token_body.to_json, headers: {})

        client.get_subscription_center_token("5")

        expect(
          a_request(:get, api_uri('/v1/subscription_center/5/token')).with { |request|
            request.body.nil? && !request.headers.key?("Content-Type")
          }
        ).to have_been_made
      end

      it "escapes the customer id" do
        stub = stub_request(:get, api_uri('/v1/subscription_center/a%2F..%3Fb%20c%23d/token'))
          .to_return(status: 200, body: token_body.to_json, headers: {})

        client.get_subscription_center_token("a/..?b c#d")

        expect(stub).to have_been_requested
      end

      it "raises an error when the customer id is empty" do
        [nil, "", "  ", 1.5, :id, ["5"]].each do |customer_id|
          expect {
            client.get_subscription_center_token(customer_id)
          }.to raise_error(ArgumentError, "customer_id must be a non-empty string or an integer")
        end
      end

      it "raises the error detail for an id that matches nobody (400)" do
        stub_request(:get, api_uri('/v1/subscription_center/unknown/token'))
          .to_return(status: 400, body: { errors: [{ detail: "bad request", status: "400" }] }.to_json, headers: {})

        expect { client.get_subscription_center_token("unknown") }.to(
          raise_error(Customerio::InvalidResponse) { |error|
            expect(error.message).to eq("bad request")
            expect(error.code).to eq("400")
          }
        )
      end
    end
  end

  context "info" do
    def get_request_headers
      { 'Authorization': "Bearer #{app_key}", 'User-Agent': 'Customer.io Ruby Client/' + Customerio::VERSION }
    end

    describe "#list_ip_addresses" do
      it "sends a GET request to the IP addresses path" do
        body = { ip_addresses: ["35.188.196.183", "104.198.177.219"] }

        stub = stub_request(:get, api_uri('/v1/info/ip_addresses'))
          .with(headers: get_request_headers)
          .to_return(status: 200, body: body.to_json, headers: {})

        expect(client.list_ip_addresses).to eq("ip_addresses" => ["35.188.196.183", "104.198.177.219"])
        expect(stub).to have_been_requested
      end

      it "sends no body, no Content-Type and no query string" do
        stub_request(:get, api_uri('/v1/info/ip_addresses'))
          .to_return(status: 200, body: { ip_addresses: [] }.to_json, headers: {})

        expect(client.list_ip_addresses).to eq("ip_addresses" => [])

        expect(
          a_request(:get, api_uri('/v1/info/ip_addresses')).with { |request|
            request.body.nil? && !request.headers.key?("Content-Type") && request.uri.query.nil?
          }
        ).to have_been_made
      end

      it "handles failures (5xx)" do
        stub_request(:get, api_uri('/v1/info/ip_addresses'))
          .to_return(status: 500, body: "Server unavailable", headers: {})

        expect { client.list_ip_addresses }.to(
          raise_error(Customerio::InvalidResponse) { |error|
            expect(error.message).to eq("Server unavailable")
            expect(error.code).to eq("500")
          }
        )
      end
    end
  end

  context "esp suppressions" do
    def get_request_headers
      { 'Authorization': "Bearer #{app_key}", 'User-Agent': 'Customer.io Ruby Client/' + Customerio::VERSION }
    end

    let(:suppression) { { created: 1650895738, email: "bounced.person@example.com", reason: "Uploaded manually via api.customer.io", status: "550" } }

    describe "#search_suppression" do
      it "sends a GET request to the search path with the address escaped" do
        body = { category: "bounces", suppressions: [suppression] }

        stub = stub_request(:get, api_uri('/v1/esp/search_suppression/bounced.person%40example.com'))
          .with(headers: get_request_headers)
          .to_return(status: 200, body: body.to_json, headers: {})

        expect(client.search_suppression("bounced.person@example.com")).to eq(JSON.parse(body.to_json))
        expect(stub).to have_been_requested
      end

      it "sends no body, no Content-Type and no query string" do
        stub_request(:get, api_uri('/v1/esp/search_suppression/a%40example.com'))
          .to_return(status: 200, body: { suppressions: nil }.to_json, headers: {})

        expect(client.search_suppression("a@example.com")).to eq("suppressions" => nil)

        expect(
          a_request(:get, api_uri('/v1/esp/search_suppression/a%40example.com')).with { |request|
            request.body.nil? && !request.headers.key?("Content-Type") && request.uri.query.nil?
          }
        ).to have_been_made
      end

      it "escapes characters that would change the path" do
        stub = stub_request(:get, api_uri('/v1/esp/search_suppression/a%2B1%2F..%3Fb%20c%23d%40example.com'))
          .to_return(status: 200, body: { suppressions: nil }.to_json, headers: {})

        client.search_suppression("a+1/..?b c#d@example.com")

        expect(stub).to have_been_requested
      end

      it "raises an error without a request when the email is empty" do
        [nil, "", "  ", 5, :email].each do |email|
          expect {
            client.search_suppression(email)
          }.to raise_error(ArgumentError, "email must be a non-empty string")
        end

        expect(a_request(:any, /esp/)).not_to have_been_made
      end

      it "handles failures (5xx)" do
        stub_request(:get, api_uri('/v1/esp/search_suppression/a%40example.com'))
          .to_return(status: 500, body: "Server unavailable", headers: {})

        expect { client.search_suppression("a@example.com") }.to(
          raise_error(Customerio::InvalidResponse) { |error|
            expect(error.message).to eq("Server unavailable")
            expect(error.code).to eq("500")
          }
        )
      end
    end

    describe "#list_suppressions" do
      it "sends a GET request to the type's path with no query string" do
        body = { category: "spam_reports", suppressions: [suppression.merge(reason: "", status: "")] }

        stub = stub_request(:get, api_uri('/v1/esp/suppression/spam_reports'))
          .with(headers: get_request_headers)
          .to_return(status: 200, body: body.to_json, headers: {})

        expect(client.list_suppressions("spam_reports")).to eq(JSON.parse(body.to_json))
        expect(client.list_suppressions("spam_reports", {})).to eq(JSON.parse(body.to_json))
        expect(stub).to have_been_requested.twice
      end

      it "sends no body and no Content-Type" do
        stub_request(:get, api_uri('/v1/esp/suppression/blocks'))
          .to_return(status: 200, body: { suppressions: nil }.to_json, headers: {})

        expect(client.list_suppressions("blocks")).to eq("suppressions" => nil)

        expect(
          a_request(:get, api_uri('/v1/esp/suppression/blocks')).with { |request|
            request.body.nil? && !request.headers.key?("Content-Type")
          }
        ).to have_been_made
      end

      it "sends limit, offset and domain as a query string, drops other keys and nil values" do
        stub = stub_request(:get, api_uri('/v1/esp/suppression/bounces'))
          .with(headers: get_request_headers, query: { limit: "2", offset: "4", domain: "mail.example.com" })
          .to_return(status: 200, body: { category: "bounces", suppressions: [suppression] }.to_json, headers: {})

        client.list_suppressions("bounces", limit: 2, offset: 4, domain: "mail.example.com", email: "a@example.com")
        client.list_suppressions("bounces", limit: 2, offset: 4, domain: "mail.example.com", start: nil)

        expect(stub).to have_been_requested.twice
      end

      it "escapes the suppression type" do
        stub = stub_request(:get, api_uri('/v1/esp/suppression/a%2F..%3Fb'))
          .to_return(status: 400, body: { meta: { error: "invalid type" } }.to_json, headers: {})

        expect { client.list_suppressions("a/..?b") }.to raise_error(Customerio::InvalidResponse)
        expect(stub).to have_been_requested
      end

      it "raises an error without a request when the suppression type is empty" do
        [nil, "", "  ", 1, :bounces].each do |suppression_type|
          expect {
            client.list_suppressions(suppression_type)
          }.to raise_error(ArgumentError, "suppression_type must be a non-empty string")
        end

        expect(a_request(:any, /esp/)).not_to have_been_made
      end

      it "raises an error when options is not a hash" do
        expect {
          client.list_suppressions("bounces", "limit=2")
        }.to raise_error(ArgumentError, "options must be a hash")
      end

      it "raises the error for an unknown type (400)" do
        stub_request(:get, api_uri('/v1/esp/suppression/unknown'))
          .to_return(status: 400, body: { meta: { error: "invalid type" } }.to_json, headers: {})

        expect { client.list_suppressions("unknown") }.to(
          raise_error(Customerio::InvalidResponse) { |error|
            expect(error.message).to eq("invalid type")
            expect(error.code).to eq("400")
          }
        )
      end
    end

    describe "#list_domain_suppressions" do
      it "sends a GET request to the domain's type path with no query string" do
        body = { category: "bounces", suppressions: [suppression], next: "YmFyQGV4YW1wbGUuY29t" }

        stub = stub_request(:get, api_uri('/v1/esp/domains/mail.example.com/suppression/bounces'))
          .with(headers: get_request_headers)
          .to_return(status: 200, body: body.to_json, headers: {})

        expect(client.list_domain_suppressions("mail.example.com", "bounces")).to eq(JSON.parse(body.to_json))
        expect(client.list_domain_suppressions("mail.example.com", "bounces", {})).to eq(JSON.parse(body.to_json))
        expect(stub).to have_been_requested.twice
      end

      it "sends no body and no Content-Type" do
        stub_request(:get, api_uri('/v1/esp/domains/mail.example.com/suppression/spam_reports'))
          .to_return(status: 200, body: { suppressions: [] }.to_json, headers: {})

        expect(client.list_domain_suppressions("mail.example.com", "spam_reports")).to eq("suppressions" => [])

        expect(
          a_request(:get, api_uri('/v1/esp/domains/mail.example.com/suppression/spam_reports')).with { |request|
            request.body.nil? && !request.headers.key?("Content-Type")
          }
        ).to have_been_made
      end

      it "sends limit, email and start as a query string, drops other keys and nil values" do
        stub = stub_request(:get, api_uri('/v1/esp/domains/mail.example.com/suppression/bounces'))
          .with(headers: get_request_headers, query: { limit: "3", email: "a@example.com", start: "YmFy" })
          .to_return(status: 200, body: { suppressions: [] }.to_json, headers: {})

        client.list_domain_suppressions("mail.example.com", "bounces", limit: 3, email: "a@example.com", start: "YmFy", offset: 2)
        client.list_domain_suppressions("mail.example.com", "bounces", limit: 3, email: "a@example.com", start: "YmFy", domain: nil)

        expect(stub).to have_been_requested.twice
      end

      it "escapes the domain and the suppression type" do
        stub = stub_request(:get, api_uri('/v1/esp/domains/a%2F..%3Fb/suppression/c%20d'))
          .to_return(status: 200, body: { suppressions: [] }.to_json, headers: {})

        client.list_domain_suppressions("a/..?b", "c d")

        expect(stub).to have_been_requested
      end

      it "raises an error without a request when the domain or the suppression type is empty" do
        [nil, "", "  ", 1].each do |value|
          expect {
            client.list_domain_suppressions(value, "bounces")
          }.to raise_error(ArgumentError, "domain_name must be a non-empty string")
          expect {
            client.list_domain_suppressions("mail.example.com", value)
          }.to raise_error(ArgumentError, "suppression_type must be a non-empty string")
        end

        expect(a_request(:any, /esp/)).not_to have_been_made
      end

      it "raises an error when options is not a hash" do
        expect {
          client.list_domain_suppressions("mail.example.com", "bounces", "limit=2")
        }.to raise_error(ArgumentError, "options must be a hash")
      end

      it "raises the error for a type other than bounces or spam_reports (400)" do
        stub_request(:get, api_uri('/v1/esp/domains/mail.example.com/suppression/blocks'))
          .to_return(status: 400, body: { meta: { error: "unsupported suppression type" } }.to_json, headers: {})

        expect { client.list_domain_suppressions("mail.example.com", "blocks") }.to(
          raise_error(Customerio::InvalidResponse) { |error|
            expect(error.message).to eq("unsupported suppression type")
            expect(error.code).to eq("400")
          }
        )
      end

      it "raises the error for a domain that isn't a sending domain (404)" do
        stub_request(:get, api_uri('/v1/esp/domains/other.example.com/suppression/bounces'))
          .to_return(status: 404, body: "domain not found", headers: {})

        expect { client.list_domain_suppressions("other.example.com", "bounces") }.to(
          raise_error(Customerio::InvalidResponse) { |error| expect(error.code).to eq("404") }
        )
      end
    end

    describe "#create_suppression" do
      it "sends a POST request with no body to the type and address path" do
        stub = stub_request(:post, api_uri('/v1/esp/suppression/bounces/a%40example.com'))
          .with(headers: get_request_headers)
          .to_return(status: 200, body: "{}", headers: {})

        expect(client.create_suppression("bounces", "a@example.com")).to eq({})

        expect(
          a_request(:post, api_uri('/v1/esp/suppression/bounces/a%40example.com')).with { |request|
            request.body.to_s.empty? && request.headers["Content-Type"] != "application/json" && request.uri.query.nil?
          }
        ).to have_been_made
        expect(stub).to have_been_requested
      end

      it "escapes the suppression type and the address" do
        stub = stub_request(:post, api_uri('/v1/esp/suppression/spam%2F..%3F/a%2B1%2F..%3Fb%40example.com'))
          .to_return(status: 200, body: "{}", headers: {})

        client.create_suppression("spam/..?", "a+1/..?b@example.com")

        expect(stub).to have_been_requested
      end

      it "raises an error without a request when the suppression type or the email is empty" do
        [nil, "", "  ", 1].each do |value|
          expect {
            client.create_suppression(value, "a@example.com")
          }.to raise_error(ArgumentError, "suppression_type must be a non-empty string")
          expect {
            client.create_suppression("bounces", value)
          }.to raise_error(ArgumentError, "email must be a non-empty string")
        end

        expect(a_request(:any, /esp/)).not_to have_been_made
      end

      it "raises the error for a type other than bounces or spam_reports (400)" do
        stub_request(:post, api_uri('/v1/esp/suppression/blocks/a%40example.com'))
          .to_return(status: 400, body: { meta: { error: "blocks are read-only" } }.to_json, headers: {})

        expect { client.create_suppression("blocks", "a@example.com") }.to(
          raise_error(Customerio::InvalidResponse) { |error|
            expect(error.message).to eq("blocks are read-only")
            expect(error.code).to eq("400")
          }
        )
      end
    end

    describe "#delete_suppression" do
      it "sends a DELETE request to the type and address path and returns nil on 204" do
        stub = stub_request(:delete, api_uri('/v1/esp/suppression/spam_reports/a%40example.com'))
          .with(headers: get_request_headers)
          .to_return(status: 204, body: "", headers: {})

        expect(client.delete_suppression("spam_reports", "a@example.com")).to be_nil

        expect(
          a_request(:delete, api_uri('/v1/esp/suppression/spam_reports/a%40example.com')).with { |request|
            request.body.nil? && !request.headers.key?("Content-Type")
          }
        ).to have_been_made
        expect(stub).to have_been_requested
      end

      it "escapes the suppression type and the address" do
        stub = stub_request(:delete, api_uri('/v1/esp/suppression/a%20b/c%23d%40example.com'))
          .to_return(status: 204, body: "", headers: {})

        client.delete_suppression("a b", "c#d@example.com")

        expect(stub).to have_been_requested
      end

      it "raises an error without a request when the suppression type or the email is empty" do
        [nil, "", "  ", 1].each do |value|
          expect {
            client.delete_suppression(value, "a@example.com")
          }.to raise_error(ArgumentError, "suppression_type must be a non-empty string")
          expect {
            client.delete_suppression("bounces", value)
          }.to raise_error(ArgumentError, "email must be a non-empty string")
        end

        expect(a_request(:any, /esp/)).not_to have_been_made
      end

      it "raises the error for a type other than bounces or spam_reports (400)" do
        stub_request(:delete, api_uri('/v1/esp/suppression/invalid_emails/a%40example.com'))
          .to_return(status: 400, body: { meta: { error: "invalid_emails are read-only" } }.to_json, headers: {})

        expect { client.delete_suppression("invalid_emails", "a@example.com") }.to(
          raise_error(Customerio::InvalidResponse) { |error|
            expect(error.message).to eq("invalid_emails are read-only")
            expect(error.code).to eq("400")
          }
        )
      end
    end
  end

  context "data index" do
    describe "#batch_update_attributes" do
      let(:attributes) { [{ name: "plan", description: "The person's plan." }, { name: "vip", privacy_level: 0 }] }

      it "sends a POST request with the attributes and returns nil on 204" do
        stub = stub_request(:post, api_uri('/v1/data_index/attributes'))
          .with(headers: request_headers, body: json(attributes: attributes))
          .to_return(status: 204, body: "", headers: {})

        expect(client.batch_update_attributes(attributes)).to be_nil
        expect(stub).to have_been_requested
      end

      it "sends each attribute as given, string keys and other keys included" do
        input = [{ "name" => "plan" }, { name: "team", description: "The person's team.", object_type_id: 1 }]
        stub = stub_request(:post, api_uri('/v1/data_index/attributes'))
          .with(body: json(attributes: input))
          .to_return(status: 204, body: "", headers: {})

        client.batch_update_attributes(input)

        expect(
          a_request(:post, api_uri('/v1/data_index/attributes')).with { |request| request.uri.query.nil? }
        ).to have_been_made
        expect(stub).to have_been_requested
      end

      it "raises an error without a request unless attributes is a non-empty array of hashes" do
        [nil, [], {}, { name: "plan" }, "plan", ["plan"], [{ name: "plan" }, nil]].each do |bad|
          expect {
            client.batch_update_attributes(bad)
          }.to raise_error(ArgumentError, "attributes must be a non-empty array of hashes")
        end

        expect(a_request(:any, /data_index/)).not_to have_been_made
      end

      it "raises the error for an attribute without a name (422)" do
        body = { errors: [{ detail: "Attribute name is required", source: { pointer: "/data/attributes/attributes[0].name" }, status: "422" }] }
        stub_request(:post, api_uri('/v1/data_index/attributes'))
          .to_return(status: 422, body: body.to_json, headers: {})

        expect { client.batch_update_attributes([{ description: "No name." }]) }.to(
          raise_error(Customerio::InvalidResponse) { |error|
            expect(error.code).to eq("422")
            expect(error.message).to eq(body.to_json)
          }
        )
      end
    end

    describe "#batch_update_events" do
      let(:events) { [{ name: "purchase_completed", description: "A paid order." }, { name: "signed_up" }] }

      it "sends a POST request with the events and returns nil on 204" do
        stub = stub_request(:post, api_uri('/v1/data_index/events'))
          .with(headers: request_headers, body: json(events: events))
          .to_return(status: 204, body: "", headers: {})

        expect(client.batch_update_events(events)).to be_nil
        expect(stub).to have_been_requested
      end

      it "sends each event as given, string keys included" do
        input = [{ "name" => "purchase_completed", "description" => "A paid order." }]
        stub = stub_request(:post, api_uri('/v1/data_index/events'))
          .with(body: json(events: input))
          .to_return(status: 204, body: "", headers: {})

        client.batch_update_events(input)

        expect(stub).to have_been_requested
      end

      it "raises an error without a request unless events is a non-empty array of hashes" do
        [nil, [], {}, { name: "signed_up" }, "signed_up", [:signed_up], [{ name: "signed_up" }, []]].each do |bad|
          expect {
            client.batch_update_events(bad)
          }.to raise_error(ArgumentError, "events must be a non-empty array of hashes")
        end

        expect(a_request(:any, /data_index/)).not_to have_been_made
      end

      it "raises the error for more than 100 events (422)" do
        body = { errors: [{ detail: "Can not update more than 100 events at once", status: "422" }] }
        stub_request(:post, api_uri('/v1/data_index/events'))
          .to_return(status: 422, body: body.to_json, headers: {})

        expect { client.batch_update_events(Array.new(101) { { name: "signed_up" } }) }.to(
          raise_error(Customerio::InvalidResponse) { |error|
            expect(error.code).to eq("422")
            expect(error.message).to eq(body.to_json)
          }
        )
      end

      it "handles failures (5xx)" do
        stub_request(:post, api_uri('/v1/data_index/events'))
          .to_return(status: 500, body: "Server unavailable", headers: {})

        expect { client.batch_update_events(events) }.to(
          raise_error(Customerio::InvalidResponse) { |error|
            expect(error.message).to eq("Server unavailable")
            expect(error.code).to eq("500")
          }
        )
      end
    end
  end

  context "workspaces" do
    def get_request_headers
      { 'Authorization': "Bearer #{app_key}", 'User-Agent': 'Customer.io Ruby Client/' + Customerio::VERSION }
    end

    let(:workspace) do
      {
        id: 101, name: "Workspace 1", messages_sent: 100202, billable_messages_sent: 75124,
        people: 25666, object_types: 4, objects: 10
      }
    end

    describe "#list_workspaces" do
      it "sends a GET request to the workspaces path and returns the parsed response" do
        other = workspace.merge(id: 102, name: "Workspace 2", messages_sent: 0, billable_messages_sent: 0, people: 0, object_types: 0, objects: 0)
        body = { workspaces: [workspace, other] }

        stub = stub_request(:get, api_uri('/v1/workspaces'))
          .with(headers: get_request_headers)
          .to_return(status: 200, body: body.to_json, headers: {})

        expect(client.list_workspaces).to eq(JSON.parse(body.to_json))
        expect(stub).to have_been_requested
      end

      it "sends no body, no Content-Type and no query string" do
        stub_request(:get, api_uri('/v1/workspaces'))
          .to_return(status: 200, body: { workspaces: [workspace] }.to_json, headers: {})

        expect(client.list_workspaces["workspaces"].first["billable_messages_sent"]).to eq(75124)

        expect(
          a_request(:get, api_uri('/v1/workspaces')).with { |request|
            request.body.nil? && !request.headers.key?("Content-Type") && request.uri.query.nil?
          }
        ).to have_been_made
      end

      it "handles failures (5xx)" do
        stub_request(:get, api_uri('/v1/workspaces'))
          .to_return(status: 500, body: "Server unavailable", headers: {})

        expect { client.list_workspaces }.to(
          raise_error(Customerio::InvalidResponse) { |error|
            expect(error.message).to eq("Server unavailable")
            expect(error.code).to eq("500")
          }
        )
      end
    end

    let(:audit_log_entry) do
      {
        id: 9001, timestamp: 1764547200, account_id: 0, user_id: 7, service_account_id: nil,
        ip_addr: "192.0.2.1", object_type: "Segment", object_id: "12", version: 2, action: "Updated",
        data: { name: "VIPs" }, meta: {}, changed_from: { name: "Fans" }, changed_to: { name: "VIPs" }
      }
    end

    let(:audit_log_page) do
      {
        data: [audit_log_entry],
        users: [{ user_id: 7, email: "person@example.com", deleted: nil }],
        pagination: { limit: 20, sort_order: "desc", next_cursor: 9000 }
      }
    end

    let(:audit_log_query) do
      {
        limit: 50, sort_order: "asc", cursor: 9000, user_id: 7, service_account_id: 3,
        ip_addr: "192.0.2.", start_time: "2026-11-01T00:00:00Z", end_time: "2026-11-30T23:59:59Z",
        object_type: "Segment", object_id: "12", action: "updated", attribute_name: "name"
      }
    end

    describe "#list_audit_logs" do
      it "sends a GET request to the audit logs path and returns the parsed response" do
        stub = stub_request(:get, api_uri('/v1/audit_logs'))
          .with(headers: get_request_headers)
          .to_return(status: 200, body: audit_log_page.to_json, headers: {})

        expect(client.list_audit_logs).to eq(JSON.parse(audit_log_page.to_json))
        expect(client.list_audit_logs({})).to eq(JSON.parse(audit_log_page.to_json))
        expect(stub).to have_been_requested.twice
      end

      it "sends no body, no Content-Type and no query string without options" do
        stub_request(:get, api_uri('/v1/audit_logs'))
          .to_return(status: 200, body: audit_log_page.to_json, headers: {})

        expect(client.list_audit_logs["pagination"]["next_cursor"]).to eq(9000)

        expect(
          a_request(:get, api_uri('/v1/audit_logs')).with { |request|
            request.body.nil? && !request.headers.key?("Content-Type") && request.uri.query.nil?
          }
        ).to have_been_made
      end

      it "sends the twelve filters and the campaign filters as a query string, drops other keys and nil values" do
        query = audit_log_query.merge(campaign_id: 44, campaign_type: "triggered_broadcast")
        stub = stub_request(:get, api_uri('/v1/audit_logs'))
          .with(headers: get_request_headers, query: query.transform_values(&:to_s))
          .to_return(status: 200, body: audit_log_page.to_json, headers: {})

        client.list_audit_logs(query.merge(workspace_ids: "1,2"))
        client.list_audit_logs(query.merge(export_id: nil))

        expect(stub).to have_been_requested.twice
      end

      it "does not send nil values" do
        stub = stub_request(:get, api_uri('/v1/audit_logs'))
          .with(headers: get_request_headers, query: { object_type: "Campaign", campaign_type: "exclude_triggered_broadcast" })
          .to_return(status: 200, body: audit_log_page.to_json, headers: {})

        client.list_audit_logs(object_type: "Campaign", campaign_type: "exclude_triggered_broadcast", cursor: nil, campaign_id: nil)

        expect(stub).to have_been_requested
      end

      it "raises an error when options is not a hash" do
        expect {
          client.list_audit_logs("limit=2")
        }.to raise_error(ArgumentError, "options must be a hash")
      end

      it "handles failures (400)" do
        stub_request(:get, api_uri('/v1/audit_logs'))
          .with(query: { start_time: "yesterday" })
          .to_return(status: 400, body: "invalid start_time", headers: {})

        expect { client.list_audit_logs(start_time: "yesterday") }.to(
          raise_error(Customerio::InvalidResponse) { |error|
            expect(error.message).to eq("invalid start_time")
            expect(error.code).to eq("400")
          }
        )
      end
    end

    describe "#get_audit_log" do
      it "sends a GET request to the audit log path and returns the parsed response" do
        body = { data: audit_log_entry, user: { user_id: 7, email: "person@example.com", deleted: nil } }

        stub = stub_request(:get, api_uri('/v1/audit_logs/9001'))
          .with(headers: get_request_headers)
          .to_return(status: 200, body: body.to_json, headers: {})

        expect(client.get_audit_log(9001)).to eq(JSON.parse(body.to_json))
        expect(client.get_audit_log("9001")).to eq(JSON.parse(body.to_json))
        expect(stub).to have_been_requested.twice
      end

      it "raises an error when the audit log id is not a whole number" do
        [nil, "", "abc", "9001/x", "1.5", 1.5, -9001, "9001\n"].each do |audit_log_id|
          expect {
            client.get_audit_log(audit_log_id)
          }.to raise_error(ArgumentError, "audit_log_id must be a whole number")
        end
      end

      it "handles failures (404)" do
        stub_request(:get, api_uri('/v1/audit_logs/9001'))
          .to_return(status: 404, body: "audit log not found", headers: {})

        expect { client.get_audit_log(9001) }.to(
          raise_error(Customerio::InvalidResponse) { |error|
            expect(error.message).to eq("audit log not found")
            expect(error.code).to eq("404")
          }
        )
      end
    end

    describe "#list_account_audit_logs" do
      it "sends a GET request to the account audit logs path and returns the parsed response" do
        stub = stub_request(:get, api_uri('/v1/account/audit_logs'))
          .with(headers: get_request_headers)
          .to_return(status: 200, body: audit_log_page.to_json, headers: {})

        expect(client.list_account_audit_logs).to eq(JSON.parse(audit_log_page.to_json))
        expect(client.list_account_audit_logs({})).to eq(JSON.parse(audit_log_page.to_json))
        expect(stub).to have_been_requested.twice
      end

      it "sends the twelve filters as a query string, drops the campaign filters, other keys and nil values" do
        stub = stub_request(:get, api_uri('/v1/account/audit_logs'))
          .with(headers: get_request_headers, query: audit_log_query.transform_values(&:to_s))
          .to_return(status: 200, body: audit_log_page.to_json, headers: {})

        client.list_account_audit_logs(audit_log_query.merge(campaign_id: 44, campaign_type: "triggered_broadcast"))
        client.list_account_audit_logs(audit_log_query.merge(workspace_ids: "1,2", export_id: nil))

        expect(stub).to have_been_requested.twice
      end

      it "raises an error when options is not a hash" do
        expect {
          client.list_account_audit_logs(nil)
        }.to raise_error(ArgumentError, "options must be a hash")
      end

      it "handles failures (403)" do
        stub_request(:get, api_uri('/v1/account/audit_logs'))
          .to_return(status: 403, body: "forbidden", headers: {})

        expect { client.list_account_audit_logs }.to(
          raise_error(Customerio::InvalidResponse) { |error|
            expect(error.message).to eq("forbidden")
            expect(error.code).to eq("403")
          }
        )
      end
    end

    describe "#get_account_audit_log" do
      it "sends a GET request to the account audit log path and returns the parsed response" do
        body = { data: audit_log_entry.merge(account_id: 5, object_type: "FailedLogin", action: "Created") }

        stub = stub_request(:get, api_uri('/v1/account/audit_logs/9001'))
          .with(headers: get_request_headers)
          .to_return(status: 200, body: body.to_json, headers: {})

        expect(client.get_account_audit_log(9001)).to eq(JSON.parse(body.to_json))
        expect(client.get_account_audit_log("9001")).to eq(JSON.parse(body.to_json))
        expect(stub).to have_been_requested.twice
      end

      it "raises an error when the audit log id is not a whole number" do
        [nil, "", "abc", "9001/x", "1.5", 1.5, -9001, "9001\n"].each do |audit_log_id|
          expect {
            client.get_account_audit_log(audit_log_id)
          }.to raise_error(ArgumentError, "audit_log_id must be a whole number")
        end
      end

      it "handles failures (403)" do
        stub_request(:get, api_uri('/v1/account/audit_logs/9001'))
          .to_return(status: 403, body: "forbidden", headers: {})

        expect { client.get_account_audit_log(9001) }.to(
          raise_error(Customerio::InvalidResponse) { |error|
            expect(error.message).to eq("forbidden")
            expect(error.code).to eq("403")
          }
        )
      end
    end
  end

  context "live notifications" do
    def get_request_headers
      { 'Authorization': "Bearer #{app_key}", 'User-Agent': 'Customer.io Ruby Client/' + Customerio::VERSION }
    end

    let(:instance_id) { "01JDQ7Z3V5K8M2N4P6R8S0T2W4" }
    let(:instance_body) { { instance_id: instance_id } }

    describe "#start_live_notification" do
      let(:request) do
        {
          identifiers: { id: "user_123" },
          notification_type: "io.customer.livenotifications.segments",
          attributes: { header: "Order 1001" },
          content_state: { status: "Packed", segmentsTotal: 4, segmentsComplete: 1 },
          platform: "ios",
          push_payload: { alert: { title: "Order 1001", body: "Your order is packed" } },
          deep_link: "myapp://orders/1001",
          expiration: 1_700_000_000,
        }
      end

      it "sends a POST request with the request as given and returns the parsed response" do
        stub = stub_request(:post, api_uri('/v1/live_notifications/start'))
          .with(headers: request_headers, body: json(request))
          .to_return(status: 200, body: instance_body.to_json, headers: {})

        expect(client.start_live_notification(request)).to eq("instance_id" => instance_id)
        expect(stub).to have_been_requested
      end

      it "sends a request with string keys and each identifier as given" do
        [{ "email" => "person@example.com" }, { "phone" => "+15555550100" }, { "internal" => "a1b2c3d4e5f6" }].each do |identifiers|
          input = {
            "identifiers" => identifiers, "notification_type" => "io.customer.livenotifications.segments",
            "attributes" => { "header" => "Order 1001" }, "content_state" => { "status" => "Packed" },
          }
          stub = stub_request(:post, api_uri('/v1/live_notifications/start'))
            .with(body: json(input))
            .to_return(status: 200, body: instance_body.to_json, headers: {})

          client.start_live_notification(input)

          expect(stub).to have_been_requested
        end
      end

      it "raises an error without a request when the request, identifiers or notification type is missing" do
        [nil, "request", [request]].each do |bad|
          expect {
            client.start_live_notification(bad)
          }.to raise_error(ArgumentError, "request must be a hash")
        end

        [request.except(:identifiers), request.merge(identifiers: nil), request.merge(identifiers: "user_123")].each do |bad|
          expect {
            client.start_live_notification(bad)
          }.to raise_error(ArgumentError, "identifiers must be a hash")
        end

        [request.except(:notification_type), *[nil, "", "  ", 1].map { |type| request.merge(notification_type: type) }].each do |bad|
          expect {
            client.start_live_notification(bad)
          }.to raise_error(ArgumentError, "notification_type must be a non-empty string")
        end

        expect(a_request(:any, /live_notifications/)).not_to have_been_made
      end

      it "raises the API's error without sending when attributes or content_state is missing or empty" do
        %i[attributes content_state].each do |field|
          [request.except(field), request.merge(field => nil), request.merge(field => {})].each do |bad|
            expect {
              client.start_live_notification(bad)
            }.to raise_error(ArgumentError, "#{field} is required to start a live notification")
          end

          expect {
            client.start_live_notification(JSON.parse(json(request.except(field))))
          }.to raise_error(ArgumentError, "#{field} is required to start a live notification")
        end

        expect(a_request(:any, /live_notifications/)).not_to have_been_made
      end

      it "sends a start with attributes and content_state exactly as before" do
        body = '{"identifiers":{"id":"user_123"},"notification_type":"io.customer.livenotifications.segments",' \
               '"attributes":{"header":"Order 1001"},"content_state":{"status":"Packed","segmentsTotal":4,"segmentsComplete":1},' \
               '"platform":"ios","push_payload":{"alert":{"title":"Order 1001","body":"Your order is packed"}},' \
               '"deep_link":"myapp://orders/1001","expiration":1700000000}'
        stub = stub_request(:post, api_uri('/v1/live_notifications/start'))
          .with(headers: request_headers, body: body)
          .to_return(status: 200, body: instance_body.to_json, headers: {})

        client.start_live_notification(request)

        expect(stub).to have_been_requested
      end

      it "leaves the other fields to the API" do
        input = {
          identifiers: {}, notification_type: "io.customer.livenotifications.segments",
          attributes: { header: "Order 1001" }, content_state: { status: "Packed" },
        }
        stub = stub_request(:post, api_uri('/v1/live_notifications/start'))
          .with(body: json(input))
          .to_return(status: 200, body: instance_body.to_json, headers: {})

        client.start_live_notification(input)

        expect(stub).to have_been_requested
      end

      it "raises the error for a malformed request (400)" do
        body = { meta: { error: "exactly one identifier (id, email, phone, or internal) is required" } }
        stub_request(:post, api_uri('/v1/live_notifications/start'))
          .to_return(status: 400, body: body.to_json, headers: {})

        expect { client.start_live_notification(request) }.to(
          raise_error(Customerio::InvalidResponse) { |error|
            expect(error.message).to eq("exactly one identifier (id, email, phone, or internal) is required")
            expect(error.code).to eq("400")
          }
        )
      end
    end

    describe "#update_live_notification" do
      let(:request) do
        {
          instance_id: instance_id,
          content_state: { status: "Out for delivery", segmentsTotal: 4, segmentsComplete: 3 },
          attributes: { header: "Order 1001" },
          push_payload: { alert: { title: "Order 1001", body: "Out for delivery", sound: "default" } },
          deep_link: "myapp://orders/1001",
        }
      end

      it "sends a POST request with the request as given and returns the parsed response" do
        stub = stub_request(:post, api_uri('/v1/live_notifications/update'))
          .with(headers: request_headers, body: json(request))
          .to_return(status: 200, body: instance_body.to_json, headers: {})

        expect(client.update_live_notification(request)).to eq("instance_id" => instance_id)
        expect(stub).to have_been_requested
      end

      it "sends a request with string keys" do
        input = { "instance_id" => instance_id, "content_state" => { "status" => "Out for delivery" } }
        stub = stub_request(:post, api_uri('/v1/live_notifications/update'))
          .with(body: json(input))
          .to_return(status: 200, body: instance_body.to_json, headers: {})

        client.update_live_notification(input)

        expect(stub).to have_been_requested
      end

      it "raises an error without a request when the request or instance id is missing" do
        [nil, instance_id, [request]].each do |bad|
          expect {
            client.update_live_notification(bad)
          }.to raise_error(ArgumentError, "request must be a hash")
        end

        [request.except(:instance_id), *[nil, "", "  ", 1].map { |id| request.merge(instance_id: id) }].each do |bad|
          expect {
            client.update_live_notification(bad)
          }.to raise_error(ArgumentError, "instance_id must be a non-empty string")
        end

        expect(a_request(:any, /live_notifications/)).not_to have_been_made
      end

      it "raises the error for an instance id that isn't a ULID (400)" do
        stub_request(:post, api_uri('/v1/live_notifications/update'))
          .to_return(status: 400, body: { meta: { error: "invalid instance_id" } }.to_json, headers: {})

        expect { client.update_live_notification(request.merge(instance_id: "nope")) }.to(
          raise_error(Customerio::InvalidResponse) { |error|
            expect(error.message).to eq("invalid instance_id")
            expect(error.code).to eq("400")
          }
        )
      end
    end

    describe "#end_live_notification" do
      it "sends a POST request with the request as given and returns the parsed response" do
        request = { instance_id: instance_id, content_state: { status: "Delivered", segmentsTotal: 4, segmentsComplete: 4 } }
        stub = stub_request(:post, api_uri('/v1/live_notifications/end'))
          .with(headers: request_headers, body: json(request))
          .to_return(status: 200, body: instance_body.to_json, headers: {})

        expect(client.end_live_notification(request)).to eq("instance_id" => instance_id)
        expect(stub).to have_been_requested
      end

      it "sends a request with nothing but the instance id, with a string key" do
        input = { "instance_id" => instance_id }
        stub = stub_request(:post, api_uri('/v1/live_notifications/end'))
          .with(body: json(input))
          .to_return(status: 200, body: instance_body.to_json, headers: {})

        client.end_live_notification(input)

        expect(stub).to have_been_requested
      end

      it "raises an error without a request when the request or instance id is missing" do
        [nil, instance_id, [{ instance_id: instance_id }]].each do |bad|
          expect {
            client.end_live_notification(bad)
          }.to raise_error(ArgumentError, "request must be a hash")
        end

        [{}, *[nil, "", "  ", 1].map { |id| { instance_id: id } }].each do |bad|
          expect {
            client.end_live_notification(bad)
          }.to raise_error(ArgumentError, "instance_id must be a non-empty string")
        end

        expect(a_request(:any, /live_notifications/)).not_to have_been_made
      end

      it "raises the error for an alert without a body (400)" do
        stub_request(:post, api_uri('/v1/live_notifications/end'))
          .to_return(status: 400, body: { meta: { error: "push_payload.alert requires a title and body" } }.to_json, headers: {})

        expect { client.end_live_notification(instance_id: instance_id, push_payload: { alert: { title: "Done" } }) }.to(
          raise_error(Customerio::InvalidResponse) { |error| expect(error.code).to eq("400") }
        )
      end
    end

    describe "#get_live_notification" do
      let(:status_body) do
        {
          instance_id: instance_id, notification_type: "io.customer.livenotifications.segments", platform: "ios",
          state: "active", failure_reason: nil, started_at: 1_700_000_000, ended_at: nil, expires_at: 1_700_021_600,
          last_delivery: { id: "dlv_1", operation: "start", status: "sent", source: "api", created_at: 1_700_000_001 },
        }
      end

      it "sends a GET request to the instance's path and returns the parsed response" do
        stub = stub_request(:get, api_uri("/v1/live_notifications/#{instance_id}"))
          .with(headers: get_request_headers)
          .to_return(status: 200, body: status_body.to_json, headers: {})

        expect(client.get_live_notification(instance_id)).to eq(JSON.parse(status_body.to_json))
        expect(stub).to have_been_requested
        expect(
          a_request(:get, api_uri("/v1/live_notifications/#{instance_id}")).with { |request|
            request.body.nil? && !request.headers.key?("Content-Type")
          }
        ).to have_been_made
      end

      it "escapes the instance id" do
        stub = stub_request(:get, api_uri('/v1/live_notifications/a%2F..%3Fb%20c%23d'))
          .to_return(status: 200, body: status_body.to_json, headers: {})

        client.get_live_notification("a/..?b c#d")

        expect(stub).to have_been_requested
      end

      it "raises an error when the instance id is missing" do
        [nil, "", "  ", 1, :id].each do |bad|
          expect {
            client.get_live_notification(bad)
          }.to raise_error(ArgumentError, "instance_id must be a non-empty string")
        end
      end

      it "handles an activity that isn't processed yet (404)" do
        stub_request(:get, api_uri("/v1/live_notifications/#{instance_id}"))
          .to_return(status: 404, body: "not found", headers: {})

        expect { client.get_live_notification(instance_id) }.to(
          raise_error(Customerio::InvalidResponse) { |error|
            expect(error.message).to eq("not found")
            expect(error.code).to eq("404")
          }
        )
      end
    end
  end
end

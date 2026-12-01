require 'spec_helper'
require 'json'
require 'base64'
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
end

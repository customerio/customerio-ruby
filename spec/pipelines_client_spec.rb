require 'spec_helper'
require 'json'

describe Customerio::PipelinesClient do
  let(:us_key) { "sk_us_0123456789ABCDEFGHIJKLMNOPQRSTUV_000000" }
  let(:eu_key) { "sk_eu_0123456789ABCDEFGHIJKLMNOPQRSTUV_000000" }
  let(:public_key) { "pk_us_0123456789ABCDEFGHIJKLMNOPQRSTUV_000000" }
  let(:write_key) { "abc123" }
  let(:client) { Customerio::PipelinesClient.new(us_key) }

  def bearer(key)
    { 'Authorization' => "Bearer #{key}" }
  end

  # Captures the JSON body of the next request to `path` on the US host.
  def stub_pipelines(path, host: "https://cdp.customer.io", status: 200, body: "{}", headers: nil)
    sent = {}
    pattern = headers ? { headers: headers } : {}
    stub = stub_request(:post, "#{host}#{path}")
      .with(**pattern) { |req| sent.replace(JSON.parse(req.body)) }
      .to_return(status: status, body: body)
    [stub, sent]
  end

  describe "constructor" do
    it "requires a write key" do
      expect { Customerio::PipelinesClient.new("") }.to raise_error(ArgumentError, "write_key is required")
      expect { Customerio::PipelinesClient.new(nil) }.to raise_error(ArgumentError, "write_key is required")
      expect { Customerio::PipelinesClient.new("  ") }.to raise_error(ArgumentError, "write_key is required")
    end

    it "raises on a region that isn't a Region" do
      expect {
        Customerio::PipelinesClient.new(us_key, region: :au)
      }.to raise_error(ArgumentError, /region must be an instance of Customerio::Regions::Region/)
    end

    it "sends a pk_ or sk_ key as a Bearer token to the US host" do
      [us_key, public_key].each do |key|
        stub, = stub_pipelines("/v1/identify", headers: bearer(key))
        Customerio::PipelinesClient.new(key).identify(userId: "1")
        expect(stub).to have_been_requested
      end
    end

    it "sends a write key over Basic auth with a blank password" do
      stub, = stub_pipelines("/v1/identify", headers: { 'Authorization' => "Basic #{Base64.strict_encode64("#{write_key}:")}" })
      Customerio::PipelinesClient.new(write_key).identify(userId: "1")
      expect(stub).to have_been_requested
    end

    it "takes the region from the key" do
      expect(Customerio::PipelinesClient.new(us_key).region).to eq(Customerio::Regions::US)
      expect(Customerio::PipelinesClient.new(eu_key).region).to eq(Customerio::Regions::EU)

      stub, = stub_pipelines("/v1/track", host: "https://cdp-eu.customer.io", headers: bearer(eu_key))
      Customerio::PipelinesClient.new(eu_key).track(userId: "1", event: "e")
      expect(stub).to have_been_requested
    end

    it "trims whitespace around a key before reading its prefix" do
      expect(Customerio::PipelinesClient.new("  #{eu_key}\n").region).to eq(Customerio::Regions::EU)
    end

    it "accepts an explicit region that matches the key" do
      expect(Customerio::PipelinesClient.new(eu_key, region: Customerio::Regions::EU).region).to eq(Customerio::Regions::EU)
    end

    it "raises when an explicit region disagrees with the key" do
      expect {
        Customerio::PipelinesClient.new(eu_key, region: Customerio::Regions::US)
      }.to raise_error(ArgumentError, "region us does not match the eu region of this key")
      expect {
        Customerio::PipelinesClient.new(public_key, region: Customerio::Regions::EU)
      }.to raise_error(ArgumentError, "region eu does not match the us region of this key")
    end

    it "defaults a write key to the US and takes any region" do
      expect(Customerio::PipelinesClient.new(write_key).region).to eq(Customerio::Regions::US)

      stub, = stub_pipelines("/v1/identify", host: "https://cdp-eu.customer.io")
      Customerio::PipelinesClient.new(write_key, region: Customerio::Regions::EU).identify(userId: "1")
      expect(stub).to have_been_requested
    end

    it "honors a url override" do
      stub, = stub_pipelines("/v1/identify", host: "https://proxy.test", headers: bearer(us_key))
      Customerio::PipelinesClient.new(us_key, url: "https://proxy.test").identify(userId: "1")
      expect(stub).to have_been_requested
    end

    it "needs a url with a custom region" do
      custom = Customerio::Regions::Region.new("https://track.proxy.test", "https://api.proxy.test")
      expect {
        Customerio::PipelinesClient.new(write_key, region: custom)
      }.to raise_error(ArgumentError, "url is required with a custom region")

      stub, = stub_pipelines("/v1/identify", host: "https://cdp.proxy.test", headers: bearer(eu_key))
      Customerio::PipelinesClient.new(eu_key, region: custom, url: "https://cdp.proxy.test").identify(userId: "1")
      expect(stub).to have_been_requested
    end

    it "requires an https url with a pk_ or sk_ key" do
      expect {
        Customerio::PipelinesClient.new(us_key, url: "http://proxy.test")
      }.to raise_error(ArgumentError, "url must start with https://")
      expect {
        Customerio::PipelinesClient.new(public_key, url: "https://")
      }.to raise_error(ArgumentError, "url is not a valid URL: https://")
    end

    it "lets a write key use an http url" do
      stub, = stub_pipelines("/v1/identify", host: "http://localhost:8080")
      Customerio::PipelinesClient.new(write_key, url: "http://localhost:8080").identify(userId: "1")
      expect(stub).to have_been_requested
    end

    it "sends X-Strict-Mode: 1 when strict_mode is true" do
      stub, = stub_pipelines("/v1/identify", headers: { 'X-Strict-Mode' => '1' })
      Customerio::PipelinesClient.new(us_key, strict_mode: true).identify(userId: "1")
      expect(stub).to have_been_requested
    end

    it "leaves out X-Strict-Mode when strict_mode isn't set" do
      stub_request(:post, "https://cdp.customer.io/v1/identify").to_return(status: 200, body: "{}")
      client.identify(userId: "1")
      expect(
        a_request(:post, "https://cdp.customer.io/v1/identify").with { |req| !req.headers.key?('X-Strict-Mode') }
      ).to have_been_made
    end
  end

  describe "auto-filled fields" do
    it "fills in messageId, timestamp and context.library" do
      _, sent = stub_pipelines("/v1/identify")
      client.identify(userId: "1", traits: { email: "a@example.com" })

      expect(sent["userId"]).to eq("1")
      expect(sent["traits"]).to eq("email" => "a@example.com")
      expect(sent["messageId"]).to match(/\A\h{8}-\h{4}-4\h{3}-\h{4}-\h{12}\z/)
      expect(sent["timestamp"]).to match(/\A\d{4}-\d\d-\d\dT\d\d:\d\d:\d\d\.\d{3}Z\z/)
      expect(sent["context"]).to eq("library" => { "name" => "customerio-ruby", "version" => Customerio::VERSION })
    end

    it "keeps the caller's messageId, timestamp and context.library" do
      _, sent = stub_pipelines("/v1/identify")
      client.identify(
        "userId" => "1",
        "messageId" => "m-1",
        "timestamp" => "2026-01-01T00:00:00.000Z",
        "context" => { "library" => { "name" => "mine", "version" => "1" } }
      )

      expect(sent["messageId"]).to eq("m-1")
      expect(sent["timestamp"]).to eq("2026-01-01T00:00:00.000Z")
      expect(sent["context"]).to eq("library" => { "name" => "mine", "version" => "1" })
    end

    it "sends a Time, DateTime or Date timestamp as ISO 8601 in UTC" do
      _, sent = stub_pipelines("/v1/batch")
      past = Time.new(2026, 1, 1, 9, 30, 15.25, "+05:00")
      client.batch([
        { type: "track", userId: "1", event: "e", timestamp: past },
        { type: "track", userId: "1", event: "e", timestamp: DateTime.new(2026, 1, 1, 9, 30, 15, "-03:00") },
        { type: "track", userId: "1", event: "e", timestamp: Date.new(2026, 1, 1) }
      ])

      expect(sent["batch"].map { |item| item["timestamp"] }).to eq([
        "2026-01-01T04:30:15.250Z",
        "2026-01-01T12:30:15.000Z",
        "2026-01-01T00:00:00.000Z"
      ])
      expect(past.utc_offset).to eq(5 * 3600)
    end

    it "sends a Time timestamp on a single call as ISO 8601" do
      _, sent = stub_pipelines("/v1/track")
      client.track(userId: "1", event: "e", timestamp: Time.utc(2026, 1, 1))
      expect(sent["timestamp"]).to eq("2026-01-01T00:00:00.000Z")
    end

    it "merges default_context under the call's context" do
      _, sent = stub_pipelines("/v1/identify")
      Customerio::PipelinesClient.new(us_key, default_context: { ip: "1.1.1.1", locale: "en-US" })
        .identify(userId: "1", context: { locale: "fr-FR" })

      expect(sent["context"]).to eq(
        "ip" => "1.1.1.1",
        "locale" => "fr-FR",
        "library" => { "name" => "customerio-ruby", "version" => Customerio::VERSION }
      )
    end

    it "returns the parsed response, or {} for an empty body" do
      stub_pipelines("/v1/identify", body: '{"success":true}')
      expect(client.identify(userId: "1")).to eq("success" => true)

      stub_pipelines("/v1/page", body: "")
      expect(client.page(userId: "1")).to eq({})
    end

    it "raises InvalidResponse on a non-2xx answer" do
      stub_pipelines("/v1/identify", status: 401, body: '{"errors":[]}')
      expect { client.identify(userId: "1") }.to raise_error(Customerio::InvalidResponse) { |e| expect(e.code).to eq("401") }
    end
  end

  describe "#identify" do
    it "needs userId or anonymousId" do
      expect { client.identify(traits: {}) }.to raise_error(ArgumentError, "userId or anonymousId is required")
      expect { client.identify(userId: " ") }.to raise_error(ArgumentError, "userId or anonymousId is required")
      expect { client.identify(nil) }.to raise_error(ArgumentError, "payload must be a Hash")
    end

    it "accepts an anonymousId alone" do
      _, sent = stub_pipelines("/v1/identify")
      client.identify(anonymousId: "anon-1")
      expect(sent["anonymousId"]).to eq("anon-1")
      expect(sent).not_to have_key("userId")
    end
  end

  describe "#track" do
    it "needs userId, anonymousId or groupId, and event" do
      expect { client.track(event: "e") }.to raise_error(ArgumentError, "userId, anonymousId or groupId is required")
      expect { client.track(groupId: " ", event: "e") }.to raise_error(ArgumentError, "userId, anonymousId or groupId is required")
      expect { client.track(userId: "1") }.to raise_error(ArgumentError, "event is required")
      expect { client.track(groupId: "acme") }.to raise_error(ArgumentError, "event is required")
    end

    it "accepts a groupId in place of a person id" do
      _, sent = stub_pipelines("/v1/track")
      client.track(groupId: "acme", event: "Plan Changed")
      expect(sent).to include("groupId" => "acme", "event" => "Plan Changed")
      expect(sent).not_to have_key("userId")
      expect(sent).not_to have_key("anonymousId")
    end

    it "posts to /v1/track" do
      _, sent = stub_pipelines("/v1/track")
      client.track(userId: 1, event: "Order Completed", properties: { price: 23.45 })
      expect(sent).to include("userId" => 1, "event" => "Order Completed", "properties" => { "price" => 23.45 })
    end
  end

  describe "#page" do
    it "needs userId or anonymousId" do
      expect { client.page(name: "Pricing") }.to raise_error(ArgumentError, "userId or anonymousId is required")
    end

    it "posts to /v1/page" do
      _, sent = stub_pipelines("/v1/page")
      client.page(userId: "1", name: "Pricing", category: "Docs", properties: { path: "/pricing" })
      expect(sent).to include("name" => "Pricing", "category" => "Docs", "properties" => { "path" => "/pricing" })
    end
  end

  describe "#screen" do
    it "needs userId or anonymousId" do
      expect { client.screen(name: "Settings") }.to raise_error(ArgumentError, "userId or anonymousId is required")
    end

    it "posts to /v1/screen" do
      _, sent = stub_pipelines("/v1/screen")
      client.screen(anonymousId: "anon-1", name: "Settings")
      expect(sent).to include("anonymousId" => "anon-1", "name" => "Settings")
    end
  end

  describe "#group" do
    it "needs groupId" do
      expect { client.group(userId: "1") }.to raise_error(ArgumentError, "groupId is required")
      expect { client.group(groupId: " ", traits: {}) }.to raise_error(ArgumentError, "groupId is required")
    end

    it "accepts a groupId alone" do
      _, sent = stub_pipelines("/v1/group")
      client.group(groupId: "acme", traits: { plan: "enterprise" })
      expect(sent).to include("groupId" => "acme", "traits" => { "plan" => "enterprise" })
      expect(sent).not_to have_key("userId")
      expect(sent).not_to have_key("anonymousId")
    end

    it "posts to /v1/group" do
      _, sent = stub_pipelines("/v1/group")
      client.group(userId: "1", groupId: "acme", traits: { plan: "enterprise" })
      expect(sent).to include("groupId" => "acme", "traits" => { "plan" => "enterprise" })
    end
  end

  describe "#alias" do
    it "needs userId or anonymousId, and previousId" do
      expect { client.alias(previousId: "anon-1") }.to raise_error(ArgumentError, "userId or anonymousId is required")
      expect { client.alias(userId: "1") }.to raise_error(ArgumentError, "previousId is required")
      expect { client.alias(anonymousId: "a") }.to raise_error(ArgumentError, "previousId is required")
    end

    it "accepts an anonymousId in place of userId" do
      _, sent = stub_pipelines("/v1/alias")
      client.alias(anonymousId: "anon-2", previousId: "anon-1")
      expect(sent).to include("anonymousId" => "anon-2", "previousId" => "anon-1")
      expect(sent).not_to have_key("userId")
    end

    it "posts to /v1/alias" do
      _, sent = stub_pipelines("/v1/alias")
      client.alias(userId: "1", previousId: "anon-1")
      expect(sent).to include("userId" => "1", "previousId" => "anon-1")
      expect(sent["messageId"]).not_to be_nil
    end
  end

  describe "#batch" do
    it "needs a non-empty Array" do
      expect { client.batch([]) }.to raise_error(ArgumentError, "items must be a non-empty Array")
      expect { client.batch(type: "identify") }.to raise_error(ArgumentError, "items must be a non-empty Array")
    end

    it "posts to /v1/batch and fills in every item, keeping its type" do
      _, sent = stub_pipelines("/v1/batch")
      client.batch([
        { type: "identify", userId: "1", traits: { plan: "pro" } },
        { "type" => "track", "userId" => "1", "event" => "Subscribed", "messageId" => "m-2" }
      ])

      expect(sent.keys).to eq(["batch"])
      first, second = sent["batch"]
      expect(first).to include("type" => "identify", "userId" => "1", "traits" => { "plan" => "pro" })
      expect(first["messageId"]).not_to be_nil
      expect(first["context"]["library"]["name"]).to eq("customerio-ruby")
      expect(second).to include("type" => "track", "event" => "Subscribed", "messageId" => "m-2")
      expect(second["timestamp"]).not_to be_nil
    end

    it "accepts the identity shapes each single call accepts" do
      _, sent = stub_pipelines("/v1/batch")
      client.batch([
        { type: "alias", anonymousId: "anon-2", previousId: "anon-1" },
        { type: "group", groupId: "acme" },
        { type: :track, groupId: "acme", event: "Plan Changed" }
      ])

      expect(sent["batch"].map { |item| item["type"] }).to eq(%w[alias group track])
    end

    {
      "with no type" => [{ userId: "1", event: "e" }, "type is required"],
      "with another type" => [{ type: "Track", userId: "1", event: "e" }, "type must be one of identify, track, page, screen, group or alias"],
      "identify with no person id" => [{ type: "identify", traits: {} }, "userId or anonymousId is required"],
      "track with no person or group id" => [{ type: "track", event: "e" }, "userId, anonymousId or groupId is required"],
      "track with no event" => [{ type: "track", groupId: "acme" }, "event is required"],
      "page with only a groupId" => [{ type: "page", groupId: "acme" }, "userId or anonymousId is required"],
      "screen with no person id" => [{ "type" => "screen", "name" => "Settings" }, "userId or anonymousId is required"],
      "group with no groupId" => [{ type: "group", userId: "1" }, "groupId is required"],
      "alias with no previousId" => [{ type: "alias", anonymousId: "anon-2" }, "previousId is required"],
      "alias with no person id" => [{ type: "alias", previousId: "anon-1" }, "userId or anonymousId is required"]
    }.each do |shape, (item, message)|
      it "refuses an item #{shape}, naming its index, before sending" do
        stub, = stub_pipelines("/v1/batch")
        items = [{ type: "identify", userId: "1" }, { type: "track", userId: "1", event: "e" }, item]

        expect { client.batch(items) }.to raise_error(ArgumentError, "items[2]: #{message}")
        expect(stub).not_to have_been_requested
      end
    end

    it "sends EU traffic to the EU host" do
      stub, = stub_pipelines("/v1/batch", host: "https://cdp-eu.customer.io", headers: bearer(eu_key))
      Customerio::PipelinesClient.new(eu_key).batch([{ type: "track", userId: "1", event: "e" }])
      expect(stub).to have_been_requested
    end
  end
end

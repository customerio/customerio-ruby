require 'spec_helper'
require 'json'
require 'base64'

describe Customerio::Client do
  let(:site_id) { "SITE_ID" }
  let(:api_key) { "API_KEY" }

  let(:client)   { Customerio::Client.new(site_id, api_key) }
  let(:response) { double("Response", code: 200) }

  def api_uri(path)
    "https://track.customer.io#{path}"
  end

  def request_headers
    token = Base64.strict_encode64("#{site_id}:#{api_key}")
    { 'Authorization': "Basic #{token}", 'Content-Type': 'application/json' }
  end

  def json(data)
    JSON.generate(data)
  end

  it "the base client is initialised with the correct values when no region is passed in" do
    site_id = "SITE_ID"
    api_key = "API_KEY"

    expect(Customerio::BaseClient).to(
      receive(:new)
        .with(
          { site_id: site_id, api_key: api_key },
          {
            region: Customerio::Regions::US,
            url: Customerio::Regions::US.track_url
          }
        )
    )

    client = Customerio::Client.new(site_id, api_key)
  end

  it "raises an error when an incorrect region is passed in" do
    expect {
      Customerio::Client.new("siteid", "apikey", region: :au)
    }.to raise_error /region must be an instance of Customerio::Regions::Region/
  end

  [Customerio::Regions::US, Customerio::Regions::EU].each do |region|
    it "the base client is initialised with the correct values when the region \"#{region}\" is passed in" do
      site_id = "SITE_ID"
      api_key = "API_KEY"

      expect(Customerio::BaseClient).to(
        receive(:new)
          .with(
            { site_id: site_id, api_key: api_key },
            {
              region: region,
              url: region.track_url
            }
          )
      )

      client = Customerio::Client.new(site_id, api_key, { region: region })
    end
  end

  it "uses json by default" do
    body = { id: 5, name: "Bob" }
    client = Customerio::Client.new("SITE_ID", "API_KEY")

    stub_request(:put, api_uri('/api/v1/customers/5')).
      with(body: json(body),
           headers: {'Content-Type'=>'application/json'}).
      to_return(status: 200, body: "", headers: {})

    client.identify(body)
  end

  describe "headers" do
    let(:body) { { id: 1, token: :test } }

    it "sends the basic headers, base64 encoded with the request" do
      client = Customerio::Client.new("SITE_ID", "API_KEY")

      stub_request(:put, api_uri('/api/v1/customers/1')).
        with(body: json(body), headers: request_headers).
        to_return(status: 200, body: "", headers: {})

      client.identify(body)
    end
  end

  describe "#identify" do
    it "sends a PUT request to customer.io's customer API" do
      stub_request(:put, api_uri('/api/v1/customers/5')).
         with(body: json(id: "5")).
         to_return(status: 200, body: "", headers: {})

      client.identify(id: "5")
    end

    it "escapes customer IDs" do
      stub_request(:put, api_uri('/api/v1/customers/5%20')).
         with(body: json({ id: "5 " })).
         to_return(status: 200, body: "", headers: {})

      client.identify(id: "5 ")

      stub_request(:put, api_uri('/api/v1/customers/5%2F')).
         with(body: { id: "5/" }).
         to_return(status: 200, body: "", headers: {})
      client.identify(id: "5/")
    end

    it "sends a PUT request to customer.io's customer API using json headers" do
      client = Customerio::Client.new("SITE_ID", "API_KEY")
      body = { id: 5, name: "Bob" }

      stub_request(:put, api_uri('/api/v1/customers/5')).
        with(body: json(body),
             headers: {'Content-Type'=>'application/json'}).
        to_return(status: 200, body: "", headers: {})

      client.identify(body)
    end

    it "raises an error if PUT doesn't return a 2xx response code" do
      stub_request(:put, api_uri('/api/v1/customers/5')).
        with(body: json(id: 5)).
        to_return(status: 500, body: "", headers: {})

      expect { client.identify(id: 5) }.to raise_error(Customerio::InvalidResponse)
    end

    it "includes the HTTP response with raised errors" do
      stub_request(:put, api_uri('/api/v1/customers/5')).
        with(body: json(id: 5)).
        to_return(status: 500, body: "Server unavailable", headers: {})

      expect { client.identify(id: 5) }.to raise_error {|error|
      expect(error).to be_a(Customerio::InvalidResponse)
      expect(error.code).to eq("500")
      expect(error.message).to eq("Server unavailable")
      }
    end

    it "sends along all attributes" do
      time = Time.now.to_i

      stub_request(:put, api_uri('/api/v1/customers/5')).with(
        body: {
          id: 5,
          email: "customer@example.com",
          created_at: time,
          first_name: "Bob",
          plan: "basic",
          anonymous_id: "anon-id"
        }).to_return(status: 200, body: "", headers: {})

      client.identify({
        id: 5,
        anonymous_id: "anon-id",
        email: "customer@example.com",
        created_at: time,
        first_name: "Bob",
        plan: "basic"
      })
    end

    it "requires an id attribute" do
      expect { client.identify(email: "customer@example.com") }.to raise_error(Customerio::Client::MissingIdAttributeError)
      expect { client.identify(id: "") }.to raise_error(Customerio::Client::MissingIdAttributeError)
      expect { client.identify(cio_id: "") }.to raise_error(Customerio::Client::MissingIdAttributeError)
      expect { client.identify(customer_id: "") }.to raise_error(Customerio::Client::MissingIdAttributeError)
    end

    it 'should not raise errors when attribute keys are strings' do
      stub_request(:put, api_uri('/api/v1/customers/5')).
        with(body: json(id: 5)).
        to_return(status: 200, body: "", headers: {})

      attributes = { "id" => 5 }

      expect { client.identify(attributes) }.not_to raise_error
    end

    it 'uses cio_id for customer id, when present, for id updates' do
      stub_request(:put, api_uri('/api/v1/customers/cio_347f00d')).with(
        body: {
          cio_id: "347f00d",
          id: 5
        }).to_return(status: 200, body: "", headers: {})

      client.identify({
        cio_id: "347f00d",
        id: 5
      })
    end

    it 'uses cio_id for customer id, when present, for email updates' do
      stub_request(:put, api_uri('/api/v1/customers/cio_347f00d')).with(
        body: {
          cio_id: "347f00d",
          email: "different.customer@example.com"
        }).to_return(status: 200, body: "", headers: {})

      client.identify({
        cio_id: "347f00d",
        email: "different.customer@example.com"
      })
    end

    it 'allows updates with cio_id as the only id' do
      stub_request(:put, api_uri('/api/v1/customers/cio_347f00d')).with(
        body: {
          cio_id: "347f00d",
          location: "here"
        }).to_return(status: 200, body: "", headers: {})

      client.identify({
        cio_id: "347f00d",
        location: "here"
      })
    end

    it "uses provided id rather than id" do
      stub_request(:put, api_uri('/api/v1/customers/1234')).
        with(body: json(id: "5")).
        to_return(status: 200, body: "", headers: {})

      client.identify(
        customer_id: "1234",
        id: "5"
      )
    end

    it "uses provided cio_id rather than id" do
      stub_request(:put, api_uri('/api/v1/customers/cio_5')).
        with(body: json(id: "5")).
        to_return(status: 200, body: "", headers: {})

      client.identify(
        customer_id: "cio_5",
        id: "5"
      )
    end

    it "uses provided email rather than id" do
      stub_request(:put, api_uri('/api/v1/customers/customer@example.com')).
        with(body: json(id: "5")).
        to_return(status: 200, body: "", headers: {})

      client.identify(
        customer_id: "customer@example.com",
        id: "5"
      )
    end
  end

  describe "#delete" do
    it "sends a DELETE request to the customer.io's event API" do
      stub_request(:delete, api_uri('/api/v1/customers/5')).
        to_return(status: 200, body: "", headers: {})

      client.delete(5)
    end

    it "throws an error when customer_id is missing" do
      stub_request(:put, /track.customer.io/)
        .to_return(status: 200, body: "", headers: {})

      expect { client.delete(" ") }.to raise_error(Customerio::Client::ParamError, "customer_id must be a non-empty string")
    end

    it "escapes customer IDs" do
      stub_request(:delete, api_uri('/api/v1/customers/5%20')).
         to_return(status: 200, body: "", headers: {})

      client.delete("5 ")
    end
  end

  describe "#suppress" do
    it "sends a POST request to the customer.io's suppress API" do
      stub_request(:post, api_uri('/api/v1/customers/5/suppress')).
        to_return(status: 200, body: "", headers: {})

      client.suppress(5)
    end

    it "throws an error when customer_id is missing" do
      stub_request(:put, /track.customer.io/)
        .to_return(status: 200, body: "", headers: {})

      expect { client.suppress(" ") }.to raise_error(Customerio::Client::ParamError, "customer_id must be a non-empty string")
    end
  end

  describe "#unsuppress" do
    it "sends a POST request to the customer.io's unsuppress API" do
      stub_request(:post, api_uri('/api/v1/customers/5/unsuppress')).
        to_return(status: 200, body: "", headers: {})

      client.unsuppress(5)
    end

    it "throws an error when customer_id is missing" do
      stub_request(:put, /track.customer.io/)
        .to_return(status: 200, body: "", headers: {})

      expect { client.suppress(" ") }.to raise_error(Customerio::Client::ParamError, "customer_id must be a non-empty string")
    end
  end

  describe "#pageview" do
    it "allows sending pageview event" do
      stub_request(:post, api_uri('/api/v1/customers/5/events')).
        with(body: json(name: "http://customer.io", data: {}, type: "page")).
        to_return(status: 200, body: "", headers: {})

      client.pageview(5, "http://customer.io")
    end
  end

  describe "#track" do
    it "raises an error if POST doesn't return a 2xx response code" do
      stub_request(:post, api_uri('/api/v1/customers/5/events')).
        with(body: json(name: "purchase", data: {})).
        to_return(status: 500, body: "", headers: {})

      expect { client.track(5, "purchase") }.to raise_error(Customerio::InvalidResponse)
    end

    it "throws an error when customer_id or event_name is missing" do
      stub_request(:put, /track.customer.io/)
        .to_return(status: 200, body: "", headers: {})

      expect { client.track(" ", "test_event") }.to raise_error(Customerio::Client::ParamError, "customer_id must be a non-empty string")
      expect { client.track(5, " ") }.to raise_error(Customerio::Client::ParamError, "event_name must be a non-empty string")
    end

    it "uses the site_id and api key for basic auth and sends the event name" do
      stub_request(:post, api_uri('/api/v1/customers/5/events')).
        with(body: json(name: "purchase", data: {})).
        to_return(status: 200, body: "", headers: {})

      client.track(5, "purchase")
    end

    it "sends any optional event attributes" do
      stub_request(:post, api_uri('/api/v1/customers/5/events')).
         with(body: json({
          name: "purchase",
          data: {
            type: "socks",
            price: "13.99"
          }
        })).
        to_return(status: 200, body: "", headers: {})

      client.track(5, "purchase", {type: "socks", price: "13.99"})
    end

    it "copes with arrays" do
      stub_request(:post, api_uri('/api/v1/customers/5/events')).
         with(body: {
          name: "event",
          data: {
            things: ["a", "b", "c"]
          }
        }).
        to_return(status: 200, body: "", headers: {})

      client.track(5, "event", {things: ["a", "b", "c"]})
    end

    it "copes with hashes" do
      stub_request(:post, api_uri('/api/v1/customers/5/events')).
         with(body: {
          name: "event",
          data: {
            stuff: { a: "b" }
          }
        }).
        to_return(status: 200, body: "", headers: {})

      client.track(5, "event", {stuff: { a: "b" }})
    end

    it "sends a POST request as json using json headers" do
      client = Customerio::Client.new("SITE_ID", "API_KEY")
      data = { type: "socks", price: "13.99" }
      body = { name: "purchase", data: data }

      stub_request(:post, api_uri('/api/v1/customers/5/events')).
        with(body: json(body),
             headers: {'Content-Type'=>'application/json'}).
        to_return(status: 200, body: "", headers: {})

      client.track(5, "purchase", data)
    end

    it "allows sending of a timestamp via keyword arg" do
      stub_request(:post, api_uri('/api/v1/customers/5/events')).
        with(body: json({
          name: "purchase",
          data: {
            type: "socks",
            price: "13.99"
          },
          timestamp: 1561231234
        })).
        to_return(status: 200, body: "", headers: {})

      client.track(5, "purchase", {type: "socks", price: "13.99"}, timestamp: 1561231234)
    end

    it "sends an event type via keyword arg, apart from the attributes" do
      stub = stub_request(:post, api_uri('/api/v1/customers/5/events')).
        with(body: {
          name: "/pricing",
          data: { type: "socks" },
          type: "page",
          id: "01HB4HBDKTFWYZCK01DMRSWRFD",
          timestamp: 1561231234
        }).
        to_return(status: 200, body: "", headers: {})

      client.track(5, "/pricing", { type: "socks" }, id: "01HB4HBDKTFWYZCK01DMRSWRFD", timestamp: 1561231234, event_type: "page")
      expect(stub).to have_been_requested
    end

    it "leaves the event type out when event_type is nil or blank" do
      stub = stub_request(:post, api_uri('/api/v1/customers/5/events')).
        with(body: { name: "purchase", data: {} }).
        to_return(status: 200, body: "", headers: {})

      client.track(5, "purchase", event_type: nil)
      client.track(5, "purchase", event_type: "")
      expect(stub).to have_been_requested.twice
    end

    it "allows sending of a timestamp via attributes for backwards compat" do
      stub_request(:post, api_uri('/api/v1/customers/5/events')).
        with(body: json({
          name: "purchase",
          data: {
            type: "socks",
            price: "13.99",
            timestamp: 1561231234
          },
          timestamp: 1561231234
        })).
        to_return(status: 200, body: "", headers: {})

      client.track(5, "purchase", {type: "socks", price: "13.99", timestamp: 1561231234})
    end

    it "raises an error if timestamp is in milliseconds" do
      expect {
        client.track(5, "purchase", {type: "socks", price: "13.99"}, timestamp: 1561231234000)
      }.to raise_error(Customerio::Client::ParamError, /timestamp must be a valid integer/)
    end

    it "raises an error if timestamp is a date" do
      expect {
        client.track(5, "purchase", {type: "socks", price: "13.99"}, timestamp: Time.now)
      }.to raise_error(Customerio::Client::ParamError, /timestamp must be a valid integer/)
    end

    it "raises an error if timestamp isn't an integer" do
      expect {
        client.track(5, "purchase", {type: "socks", price: "13.99"}, timestamp: "Hello world")
      }.to raise_error(Customerio::Client::ParamError, /timestamp must be a valid integer/)
    end

    it "sends an event id for deduplication when provided" do
      stub_request(:post, api_uri('/api/v1/customers/5/events')).
        with(body: json({
          name: "purchase",
          data: { type: "socks" },
          id: "01HB4HBDKTFWYZCK01DMRSWRFD"
        })).
        to_return(status: 200, body: "", headers: {})

      client.track(5, "purchase", { type: "socks" }, id: "01HB4HBDKTFWYZCK01DMRSWRFD")
    end

    it "doesn't send id when not provided" do
      stub_request(:post, api_uri('/api/v1/customers/5/events')).
        with(body: json({
          name: "purchase",
          data: { type: "socks" }
        })).
        to_return(status: 200, body: "", headers: {})

      client.track(5, "purchase", { type: "socks" })
    end

    it "sends a timestamp as a top-level field when provided as keyword arg" do
      stub_request(:post, api_uri('/api/v1/customers/5/events')).
        with(body: json({
          name: "purchase",
          data: { type: "socks" },
          timestamp: 1561231234
        })).
        to_return(status: 200, body: "", headers: {})

      client.track(5, "purchase", { type: "socks" }, timestamp: 1561231234)
    end

    it "supports both id and timestamp keyword args together" do
      stub_request(:post, api_uri('/api/v1/customers/5/events')).
        with(body: json({
          name: "purchase",
          data: { type: "socks" },
          timestamp: 1561231234,
          id: "01HB4HBDKTFWYZCK01DMRSWRFD"
        })).
        to_return(status: 200, body: "", headers: {})

      client.track(5, "purchase", { type: "socks" }, id: "01HB4HBDKTFWYZCK01DMRSWRFD", timestamp: 1561231234)
    end

    context "tracking an anonymous event" do
      let(:anon_id) { "anon-id" }

      it "sends a POST request to the customer.io's anonymous event API" do
        stub_request(:post, api_uri('/api/v1/events')).
          with(body: { anonymous_id: anon_id, name: "purchase", data: {} }).
          to_return(status: 200, body: "", headers: {})

        client.track_anonymous(anon_id, "purchase")
      end

      it "sends any optional event attributes" do
        stub_request(:post, api_uri('/api/v1/events')).
          with(body: {
            anonymous_id: anon_id,
            name: "purchase",
            data: {
              type: "socks",
              price: "13.99"
            }
          }).
          to_return(status: 200, body: "", headers: {})

        client.track_anonymous(anon_id, "purchase", { type: "socks", price: "13.99" })
      end

      it "allows sending of a timestamp via keyword arg" do
        stub_request(:post, api_uri('/api/v1/events')).
          with(body: {
            anonymous_id: anon_id,
            name: "purchase",
            data: {
              type: "socks",
              price: "13.99"
            },
            timestamp: 1561231234
          }).
          to_return(status: 200, body: "", headers: {})

        client.track_anonymous(anon_id, "purchase", { type: "socks", price: "13.99" }, timestamp: 1561231234)
      end

      it "raises an error if POST doesn't return a 2xx response code" do
          stub_request(:post, api_uri('/api/v1/events')).
            with(body: { anonymous_id: anon_id, name: "purchase", data: {} }).
            to_return(status: 500, body: "", headers: {})

        expect { client.track_anonymous(anon_id, "purchase") }.to raise_error(Customerio::InvalidResponse)
      end

      it "doesn't pass along anonymous_id if it is blank" do
          stub_request(:post, api_uri('/api/v1/events')).
            with(body: { name: "some_event", data: {} }).
            to_return(status: 200, body: "", headers: {})

        client.track_anonymous("", "some_event")
      end

      it "doesn't pass along anonymous_id if it is nil" do
        stub_request(:post, api_uri('/api/v1/events')).
          with(body: { name: "some_event", data: {} }).
          to_return(status: 200, body: "", headers: {})

        client.track_anonymous(nil, "some_event")
      end

      it "throws an error when event_name is missing" do
          stub_request(:post, api_uri('/api/v1/events')).
            with(body: { anonymous_id: anon_id, name: "purchase", data: {} }).
            to_return(status: 500, body: "", headers: {})

        expect { client.track_anonymous(anon_id, "") }.to raise_error(Customerio::Client::ParamError)
      end

      it "sends an event id for deduplication when provided" do
        stub_request(:post, api_uri('/api/v1/events')).
          with(body: {
            anonymous_id: anon_id,
            name: "purchase",
            data: {},
            id: "01HB4HBDKTFWYZCK01DMRSWRFD"
          }).
          to_return(status: 200, body: "", headers: {})

        client.track_anonymous(anon_id, "purchase", {}, id: "01HB4HBDKTFWYZCK01DMRSWRFD")
      end

      it "sends an event type via keyword arg" do
        stub = stub_request(:post, api_uri('/api/v1/events')).
          with(body: {
            anonymous_id: anon_id,
            name: "Home",
            data: {},
            type: "screen"
          }).
          to_return(status: 200, body: "", headers: {})

        client.track_anonymous(anon_id, "Home", event_type: "screen")
        expect(stub).to have_been_requested
      end

      it "leaves the event type out when event_type is nil" do
        stub = stub_request(:post, api_uri('/api/v1/events')).
          with(body: { anonymous_id: anon_id, name: "purchase", data: {} }).
          to_return(status: 200, body: "", headers: {})

        client.track_anonymous(anon_id, "purchase", {}, event_type: nil)
        expect(stub).to have_been_requested
      end
    end
  end

  describe "#devices" do
    it "allows for the creation of a new device" do
      stub_request(:put, api_uri('/api/v1/customers/5/devices')).
        to_return(status: 200, body: "", headers: {})

      client.add_device(5, "androidDeviceID", "ios", {last_used: 1561235678})
      client.add_device(5, "iosDeviceID", "android")
    end
    it "requires a valid customer_id when creating" do
      stub_request(:put, api_uri('/api/v1/customers/5/devices')).
        to_return(status: 200, body: "", headers: {})

       expect { client.add_device("", "ios", "myDeviceID") }.to raise_error(Customerio::Client::ParamError)
       expect { client.add_device(nil, "ios", "myDeviceID", {last_used: 1561235678}) }.to raise_error(Customerio::Client::ParamError)
    end
    it "requires a valid token when creating" do
      stub_request(:put, api_uri('/api/v1/customers/5/devices')).
        to_return(status: 200, body: "", headers: {})

       expect { client.add_device(5, "", "ios") }.to raise_error(Customerio::Client::ParamError)
       expect { client.add_device(5, nil, "ios", {last_used: 1561235678}) }.to raise_error(Customerio::Client::ParamError)
    end
    it "requires a valid platform when creating" do
      stub_request(:put, api_uri('/api/v1/customers/5/devices')).
        to_return(status: 200, body: "", headers: {})

       expect { client.add_device(5, "token", "") }.to raise_error(Customerio::Client::ParamError)
       expect { client.add_device(5, "toke", nil, {last_used: 1561235678}) }.to raise_error(Customerio::Client::ParamError)
    end
    it "accepts a nil data param" do
      stub_request(:put, api_uri('/api/v1/customers/5/devices')).
        to_return(status: 200, body: "", headers: {})

        client.add_device(5, "ios", "myDeviceID", nil)
    end
    it "fails on invalid data param" do
      stub_request(:put, api_uri('/api/v1/customers/5/devices')).
        to_return(status: 200, body: "", headers: {})

       expect { client.add_device(5, "ios", "myDeviceID", 1000) }.to raise_error(Customerio::Client::ParamError)
    end
    it "supports deletion of devices by token" do
      stub_request(:delete, api_uri('/api/v1/customers/5/devices/myDeviceID')).
        to_return(status: 200, body: "", headers: {})

      client.delete_device(5, "myDeviceID")
    end
    it "requires a valid customer_id when deleting" do
      stub_request(:delete, api_uri('/api/v1/customers/5/devices/myDeviceID')).
        to_return(status: 200, body: "", headers: {})

       expect { client.delete_device("", "myDeviceID") }.to raise_error(Customerio::Client::ParamError)
       expect { client.delete_device(nil, "myDeviceID") }.to raise_error(Customerio::Client::ParamError)
    end
    it "requires a valid device_id when deleting" do
      stub_request(:delete, api_uri('/api/v1/customers/5/devices/myDeviceID')).
        to_return(status: 200, body: "", headers: {})

       expect { client.delete_device(5, "") }.to raise_error(Customerio::Client::ParamError)
       expect { client.delete_device(5, nil) }.to raise_error(Customerio::Client::ParamError)
    end
  end

  describe "#track_push_notification_event" do
    attr_accessor :client, :attributes

    before(:each) do
      @client = Customerio::Client.new("SITE_ID", "API_KEY")
      @attributes = {
        :delivery_id => 'foo',
        :device_id => 'bar',
        :timestamp => Time.now.to_i
      }
    end

    it "sends a POST request to customer.io's /push/events endpoint" do
      stub_request(:post, api_uri('/push/events')).
        with(
          :body => json(attributes.merge({
              :event => 'opened'
          })),
          :headers => {
            'Content-Type' => 'application/json'
          }).
        to_return(:status => 200, :body => "", :headers => {})

      client.track_push_notification_event('opened', attributes)
    end

    it "should raise if event is invalid" do
      stub_request(:post, api_uri('/push/events')).
        to_return(:status => 200, :body => "", :headers => {})

      expect {
        client.track_push_notification_event('closed', attributes.merge({ :delivery_id => nil }))
      }.to raise_error(Customerio::Client::ParamError, 'event_name must be one of opened, converted, or delivered')
    end

    it "should raise if delivery_id is invalid" do
      stub_request(:post, api_uri('/push/events')).
        to_return(:status => 200, :body => "", :headers => {})

      expect {
        client.track_push_notification_event('opened', attributes.merge({ :delivery_id => nil }))
      }.to raise_error(Customerio::Client::ParamError, 'delivery_id must be a non-empty string')

      expect {
        client.track_push_notification_event('opened', attributes.merge({ :delivery_id => '' }))
      }.to raise_error(Customerio::Client::ParamError, 'delivery_id must be a non-empty string')
    end

    it "should raise if device_id is invalid" do
      stub_request(:post, api_uri('/push/events')).
        to_return(:status => 200, :body => "", :headers => {})

      expect {
        client.track_push_notification_event('opened', attributes.merge({ :device_id => nil }))
      }.to raise_error(Customerio::Client::ParamError, 'device_id must be a non-empty string')

      expect {
        client.track_push_notification_event('opened', attributes.merge({ :device_id => '' }))
      }.to raise_error(Customerio::Client::ParamError, 'device_id must be a non-empty string')
    end

    it "should raise if timestamp is invalid" do
      stub_request(:post, api_uri('/push/events')).
        to_return(:status => 200, :body => "", :headers => {})

      expect {
        client.track_push_notification_event('opened', attributes.merge({ :timestamp => nil }))
      }.to raise_error(Customerio::Client::ParamError, 'timestamp must be a valid timestamp')

      expect {
        client.track_push_notification_event('opened', attributes.merge({ :timestamp => 999999999 }))
      }.to raise_error(Customerio::Client::ParamError, 'timestamp must be a valid timestamp')

      expect {
        client.track_push_notification_event('opened', attributes.merge({ :timestamp => 100000000000 }))
      }.to raise_error(Customerio::Client::ParamError, 'timestamp must be a valid timestamp')
    end
  end

  describe "#track_delivery_metric" do
    attr_accessor :client, :attributes

    before(:each) do
      @client = Customerio::Client.new("SITE_ID", "API_KEY")
      @attributes = {
        :delivery_id => "abc123"
      }
    end

    it "sends a POST request to customer.io's /api/v1/metrics endpoint" do
      stub_request(:post, api_uri("/api/v1/metrics")).
        with(
          :body => json({
            :delivery_id => "abc123",
            :metric => "opened"
          }),
          :headers => {
            "Content-Type" => "application/json"
          }).
        to_return(:status => 200, :body => "", :headers => {})

      client.track_delivery_metric("opened", attributes)
    end

    it "sends optional attributes when provided" do
      time = Time.now.to_i

      stub_request(:post, api_uri("/api/v1/metrics")).
        with(
          :body => json({
            :delivery_id => "abc123",
            :metric => "clicked",
            :timestamp => time,
            :recipient => "user@example.com",
            :href => "https://example.com/page"
          }),
          :headers => {
            "Content-Type" => "application/json"
          }).
        to_return(:status => 200, :body => "", :headers => {})

      client.track_delivery_metric("clicked", {
        :delivery_id => "abc123",
        :timestamp => time,
        :recipient => "user@example.com",
        :href => "https://example.com/page"
      })
    end

    it "sends reason attribute for bounced metrics" do
      stub_request(:post, api_uri("/api/v1/metrics")).
        with(
          :body => json({
            :delivery_id => "abc123",
            :metric => "bounced",
            :reason => "mailbox full"
          }),
          :headers => {
            "Content-Type" => "application/json"
          }).
        to_return(:status => 200, :body => "", :headers => {})

      client.track_delivery_metric("bounced", {
        :delivery_id => "abc123",
        :reason => "mailbox full"
      })
    end

    it "ignores attributes not in the allowed list" do
      stub_request(:post, api_uri("/api/v1/metrics")).
        with(
          :body => json({
            :delivery_id => "abc123",
            :metric => "opened"
          }),
          :headers => {
            "Content-Type" => "application/json"
          }).
        to_return(:status => 200, :body => "", :headers => {})

      client.track_delivery_metric("opened", {
        :delivery_id => "abc123",
        :device_id => "should_be_ignored",
        :extra => "also_ignored"
      })
    end

    it "raises an error when timestamp is not a valid integer" do
      expect {
        client.track_delivery_metric("delivered", {
          :delivery_id => "abc123",
          :timestamp => "not-a-timestamp"
        })
      }.to raise_error(Customerio::Client::ParamError, /timestamp must be a valid integer/)
    end

    it "should raise if metric_name is invalid" do
      expect {
        client.track_delivery_metric("closed", attributes)
      }.to raise_error(Customerio::Client::ParamError, /metric_name must be one of/)
    end

    it "should raise if delivery_id is missing" do
      expect {
        client.track_delivery_metric("opened", { :delivery_id => nil })
      }.to raise_error(Customerio::Client::ParamError, "delivery_id must be a non-empty string")

      expect {
        client.track_delivery_metric("opened", { :delivery_id => "" })
      }.to raise_error(Customerio::Client::ParamError, "delivery_id must be a non-empty string")
    end

    it "should raise if delivery_id is whitespace" do
      expect {
        client.track_delivery_metric("opened", { :delivery_id => "   " })
      }.to raise_error(Customerio::Client::ParamError, "delivery_id must be a non-empty string")
    end

    %w[opened clicked converted delivered bounced deferred dropped spammed].each do |metric|
      it "accepts '#{metric}' as a valid metric" do
        stub_request(:post, api_uri("/api/v1/metrics")).
          to_return(:status => 200, :body => "", :headers => {})

        client.track_delivery_metric(metric, attributes)
      end
    end

    it "works with string keys in the attributes hash" do
      stub_request(:post, api_uri("/api/v1/metrics")).
        with(
          :body => json({
            :delivery_id => "abc123",
            :metric => "opened"
          }),
          :headers => {
            "Content-Type" => "application/json"
          }).
        to_return(:status => 200, :body => "", :headers => {})

      client.track_delivery_metric("opened", {
        "delivery_id" => "abc123"
      })
    end

    it "raises an error if POST doesn't return a 2xx response code" do
      stub_request(:post, api_uri("/api/v1/metrics")).
        to_return(:status => 500, :body => "Server Error", :headers => {})

      expect {
        client.track_delivery_metric("opened", attributes)
      }.to raise_error(Customerio::InvalidResponse)
    end
  end

  describe "#merge_customers" do
    before(:each) do
      @client = Customerio::Client.new("SITE_ID", "API_KEY")
    end

    it "should raise validation errors on merge params" do
      expect {
        client.merge_customers("", "id1", Customerio::IdentifierType::ID, "id2")
      }.to raise_error(Customerio::Client::ParamError, 'invalid primary_id_type')

      expect {
        client.merge_customers(Customerio::IdentifierType::EMAIL, "", Customerio::IdentifierType::ID, "id2")
      }.to raise_error(Customerio::Client::ParamError, 'primary_id must be a non-empty string')

      expect {
        client.merge_customers(Customerio::IdentifierType::CIOID, "id1", "", "id2")
      }.to raise_error(Customerio::Client::ParamError, 'invalid secondary_id_type')

      expect {
        client.merge_customers(Customerio::IdentifierType::ID, "id1", Customerio::IdentifierType::ID, "")
      }.to raise_error(Customerio::Client::ParamError, 'secondary_id must be a non-empty string')
    end

    it "requires a valid customer_id when creating" do
      stub_request(:post, api_uri('/api/v1/merge_customers')).
        to_return(status: 200, body: "", headers: {})

      client.merge_customers(Customerio::IdentifierType::ID, "ID1", Customerio::IdentifierType::EMAIL, "hello@company.com")
    end
  end

  describe "#batch" do
    it "sends a POST request to the batch API with mixed operations" do
      operations = [
        {
          type: "person",
          identifiers: { id: "42" },
          action: "identify",
          attributes: { first_name: "Jane", plan: "premium" }
        },
        {
          type: "person",
          identifiers: { id: "42" },
          action: "event",
          name: "purchase",
          data: { amount: 99 }
        },
        {
          type: "person",
          identifiers: { id: "99" },
          action: "delete"
        }
      ]

      stub_request(:post, api_uri('/api/v2/batch')).
        with(body: json({ batch: operations })).
        to_return(status: 200, body: "", headers: {})

      client.batch(operations)
    end

    it "sends object operations" do
      operations = [
        {
          type: "object",
          identifiers: { object_type_id: "1", object_id: "acme" },
          action: "identify",
          attributes: { name: "Acme Corp" }
        }
      ]

      stub_request(:post, api_uri('/api/v2/batch')).
        with(body: json({ batch: operations })).
        to_return(status: 200, body: "", headers: {})

      client.batch(operations)
    end

    it "raises an error when operations is empty" do
      expect { client.batch([]) }.to raise_error(Customerio::Client::ParamError)
    end

    it "raises an error when operations is not an array" do
      expect { client.batch("not an array") }.to raise_error(Customerio::Client::ParamError)
    end

    it "raises an error on non-2xx response" do
      operations = [
        {
          type: "person",
          identifiers: { id: "42" },
          action: "identify",
          attributes: { first_name: "Jane" }
        }
      ]

      stub_request(:post, api_uri('/api/v2/batch')).
        with(body: json({ batch: operations })).
        to_return(status: 400, body: "Bad request", headers: {})

      expect { client.batch(operations) }.to raise_error(Customerio::InvalidResponse)
    end
  end

  describe "#entity" do
    it "sends one operation to the v2 entity API as given and returns the response" do
      operation = {
        type: "person",
        identifiers: { id: "42" },
        action: "identify",
        attributes: { first_name: "Jane", plan: "premium" }
      }

      stub = stub_request(:post, api_uri('/api/v2/entity')).
        with(body: json(operation), headers: request_headers).
        to_return(status: 200, body: "{}", headers: {})

      response = client.entity(operation)

      expect(stub).to have_been_requested
      expect(response.code).to eq("200")
    end

    it "sends object and string-keyed operations unchanged" do
      operation = {
        "type" => "object",
        "identifiers" => { "object_type_id" => "1", "object_id" => "acme" },
        "action" => "identify",
        "attributes" => { "name" => "Acme Corp" }
      }

      stub = stub_request(:post, api_uri('/api/v2/entity')).
        with(body: json(operation)).
        to_return(status: 200, body: "", headers: {})

      client.entity(operation)

      expect(stub).to have_been_requested
    end

    it "requires a non-empty hash" do
      [nil, {}, [], [{ type: "person" }], "identify"].each do |operation|
        expect { client.entity(operation) }.to raise_error(Customerio::Client::ParamError, "operation must be a non-empty hash")
      end

      expect(a_request(:any, /track.customer.io/)).not_to have_been_made
    end

    it "raises an error on non-2xx response" do
      stub_request(:post, api_uri('/api/v2/entity')).
        to_return(status: 400, body: '{"errors":[{"reason":"required","field":"identifiers"}]}', headers: {})

      expect { client.entity(type: "person", action: "identify") }.to(
        raise_error(Customerio::InvalidResponse) { |error| expect(error.code).to eq("400") }
      )
    end
  end

  describe "#add_customers_to_segment" do
    it "sends a POST request to the segment's add_customers API" do
      stub = stub_request(:post, api_uri('/api/v1/segments/4/add_customers')).
        with(body: json({ ids: ["1", 2] }), headers: request_headers).
        to_return(status: 200, body: "", headers: {})

      client.add_customers_to_segment(4, ["1", 2])

      expect(stub).to have_been_requested
    end

    it "sends id_type as a query parameter, as given" do
      stub_email = stub_request(:post, api_uri('/api/v1/segments/4/add_customers?id_type=email')).
        with(body: json({ ids: ["jane@example.com"] })).
        to_return(status: 200, body: "", headers: {})
      stub_phone = stub_request(:post, api_uri('/api/v1/segments/4/add_customers?id_type=phone')).
        with(body: json({ ids: ["+14165552368"] })).
        to_return(status: 200, body: "", headers: {})

      client.add_customers_to_segment("4", ["jane@example.com"], Customerio::IdentifierType::EMAIL)
      client.add_customers_to_segment(4, ["+14165552368"], "phone")

      expect(stub_email).to have_been_requested
      expect(stub_phone).to have_been_requested
    end

    it "requires a segment_id and a non-empty array of ids" do
      [nil, "", " "].each do |segment_id|
        expect {
          client.add_customers_to_segment(segment_id, ["1"])
        }.to raise_error(Customerio::Client::ParamError, "segment_id must be a non-empty string")
      end

      [nil, [], "1"].each do |ids|
        expect {
          client.add_customers_to_segment(4, ids)
        }.to raise_error(Customerio::Client::ParamError, "ids must be a non-empty array")
      end

      expect(a_request(:any, /track.customer.io/)).not_to have_been_made
    end

    it "raises an error on non-2xx response" do
      stub_request(:post, api_uri('/api/v1/segments/4/add_customers')).
        to_return(status: 400, body: "Bad request", headers: {})

      expect { client.add_customers_to_segment(4, ["1"]) }.to raise_error(Customerio::InvalidResponse)
    end
  end

  describe "#remove_customers_from_segment" do
    it "sends a POST request to the segment's remove_customers API" do
      stub = stub_request(:post, api_uri('/api/v1/segments/4/remove_customers')).
        with(body: json({ ids: ["1", 2] }), headers: request_headers).
        to_return(status: 200, body: "", headers: {})
      stub_cio_id = stub_request(:post, api_uri('/api/v1/segments/4/remove_customers?id_type=cio_id')).
        with(body: json({ ids: ["a3000001"] })).
        to_return(status: 200, body: "", headers: {})

      client.remove_customers_from_segment(4, ["1", 2])
      client.remove_customers_from_segment(4, ["a3000001"], Customerio::IdentifierType::CIOID)

      expect(stub).to have_been_requested
      expect(stub_cio_id).to have_been_requested
    end

    it "requires a segment_id and a non-empty array of ids" do
      expect {
        client.remove_customers_from_segment("", ["1"])
      }.to raise_error(Customerio::Client::ParamError, "segment_id must be a non-empty string")

      expect {
        client.remove_customers_from_segment(4, [])
      }.to raise_error(Customerio::Client::ParamError, "ids must be a non-empty array")

      expect(a_request(:any, /track.customer.io/)).not_to have_been_made
    end
  end

  describe "#get_account_region" do
    let(:region_body) { { url: "https://track.customer.io", region: "us", environment_id: 3 } }

    it "sends a GET request to the account region API and returns the parsed response" do
      stub = stub_request(:get, api_uri('/api/v1/accounts/region')).
        with(headers: { 'Authorization': request_headers[:Authorization] }).
        to_return(status: 200, body: region_body.to_json, headers: {})

      expect(client.get_account_region).to eq(JSON.parse(region_body.to_json))
      expect(stub).to have_been_requested
    end

    it "sends no body and no Content-Type" do
      stub_request(:get, api_uri('/api/v1/accounts/region')).
        to_return(status: 200, body: region_body.to_json, headers: {})

      client.get_account_region

      expect(
        a_request(:get, api_uri('/api/v1/accounts/region')).with { |request|
          request.body.nil? && !request.headers.key?("Content-Type")
        }
      ).to have_been_made
    end

    it "uses the client's region" do
      stub = stub_request(:get, "https://track-eu.customer.io/api/v1/accounts/region").
        to_return(status: 200, body: region_body.merge(url: "https://track-eu.customer.io", region: "eu").to_json, headers: {})

      eu = Customerio::Client.new(site_id, api_key, region: Customerio::Regions::EU)
      expect(eu.get_account_region["region"]).to eq("eu")
      expect(stub).to have_been_requested
    end

    it "raises an error on non-2xx response" do
      stub_request(:get, api_uri('/api/v1/accounts/region')).
        to_return(status: 401, body: "Unauthorized", headers: {})

      expect { client.get_account_region }.to(
        raise_error(Customerio::InvalidResponse) { |error|
          expect(error.code).to eq("401")
          expect(error.message).to eq("Unauthorized")
        }
      )
    end
  end

  describe "#submit_form" do
    let(:data) { { email: "person@example.com", first_name: "Jane" } }

    it "sends a POST request with the form fields under data" do
      stub = stub_request(:post, api_uri('/api/v1/forms/contact_us/submit')).
        with(body: json({ data: data }), headers: request_headers).
        to_return(status: 204, body: "", headers: {})

      response = client.submit_form("contact_us", data)

      expect(stub).to have_been_requested
      expect(response.code).to eq("204")
    end

    it "escapes the form id" do
      stub = stub_request(:post, api_uri('/api/v1/forms/a%2Fb%20c/submit')).
        with(body: json({ data: { "id" => "42" } })).
        to_return(status: 204, body: "", headers: {})

      client.submit_form("a/b c", { "id" => "42" })

      expect(stub).to have_been_requested
    end

    it "requires a form_id and a non-empty hash of data" do
      [nil, "", " "].each do |form_id|
        expect {
          client.submit_form(form_id, data)
        }.to raise_error(Customerio::Client::ParamError, "form_id must be a non-empty string")
      end

      [nil, {}, [], "email=person@example.com"].each do |bad|
        expect {
          client.submit_form("contact_us", bad)
        }.to raise_error(Customerio::Client::ParamError, "data must be a non-empty hash")
      end

      expect { client.submit_form("contact_us") }.to raise_error(Customerio::Client::ParamError, "data must be a non-empty hash")
      expect(a_request(:any, /track.customer.io/)).not_to have_been_made
    end

    it "raises an error on non-2xx response" do
      stub_request(:post, api_uri('/api/v1/forms/contact_us/submit')).
        to_return(status: 400, body: '{"meta":{"error":"missing identifier form field"}}', headers: {})

      expect { client.submit_form("contact_us", { first_name: "Jane" }) }.to(
        raise_error(Customerio::InvalidResponse) { |error| expect(error.code).to eq("400") }
      )
    end
  end

  describe "#unsubscribe" do
    it "sends a POST to /unsubscribe/{delivery_id} at the host root with unsubscribe true by default" do
      stub = stub_request(:post, api_uri('/unsubscribe/RPILAgUBcRhIBqSfeiIwdIYJKxTY')).
        with(body: json({ unsubscribe: true }), headers: request_headers).
        to_return(status: 200, body: "{}", headers: {})

      response = client.unsubscribe("RPILAgUBcRhIBqSfeiIwdIYJKxTY")

      expect(stub).to have_been_requested
      expect(response.code).to eq("200")
    end

    it "sends unsubscribe false when asked" do
      stub = stub_request(:post, api_uri('/unsubscribe/RPILAgUBcRhIBqSfeiIwdIYJKxTY')).
        with(body: json({ unsubscribe: false })).
        to_return(status: 200, body: "{}", headers: {})

      client.unsubscribe("RPILAgUBcRhIBqSfeiIwdIYJKxTY", false)

      expect(stub).to have_been_requested
    end

    it "escapes the delivery id and uses the client's region" do
      stub = stub_request(:post, "https://track-eu.customer.io/unsubscribe/RPILAgUBcRillFPDbQQ%3D").
        with(body: json({ unsubscribe: true })).
        to_return(status: 200, body: "{}", headers: {})

      eu = Customerio::Client.new(site_id, api_key, region: Customerio::Regions::EU)
      eu.unsubscribe("RPILAgUBcRillFPDbQQ=")

      expect(stub).to have_been_requested
    end

    it "requires a delivery_id" do
      [nil, "", " "].each do |delivery_id|
        expect {
          client.unsubscribe(delivery_id)
        }.to raise_error(Customerio::Client::ParamError, "delivery_id must be a non-empty string")
      end

      expect(a_request(:any, /track.customer.io/)).not_to have_been_made
    end

    it "raises an error on non-2xx response" do
      stub_request(:post, api_uri('/unsubscribe/unknown')).
        to_return(status: 400, body: "", headers: {})

      expect { client.unsubscribe("unknown") }.to(
        raise_error(Customerio::InvalidResponse) { |error| expect(error.code).to eq("400") }
      )
    end
  end
end

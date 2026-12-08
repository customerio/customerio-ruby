require 'spec_helper'
require 'json'
require 'base64'

describe Customerio::BaseClient do
  let(:url) { "https://test.customer.io" }

  let(:site_id) { "SITE_ID" }
  let(:api_key) { "API_KEY" }
  let(:track_client) { Customerio::BaseClient.new({ site_id: site_id, api_key: api_key }, { url: url }) }

  let(:app_key) { "APP_KEY" }
  let(:api_client) { Customerio::BaseClient.new({ app_key: app_key }, { url: url }) }

  def api_uri(path)
    "#{url}#{path}"
  end

  def track_client_request_headers
    token = Base64.strict_encode64("#{site_id}:#{api_key}")
    { 'Authorization': "Basic #{token}", 'Content-Type': 'application/json', 'User-Agent': 'Customer.io Ruby Client/' + Customerio::VERSION }
  end

  def api_client_request_headers
    { 'Authorization': "Bearer #{app_key}", 'Content-Type': 'application/json', 'User-Agent': 'Customer.io Ruby Client/' + Customerio::VERSION }
  end

  describe "with a site ID and API key" do
    it "uses the correct basic auth" do
      stub_request(:put, api_uri('/some/path')).
        with(headers: track_client_request_headers).
        to_return(status: 200, body: "", headers: {})

      track_client.request(:put, '/some/path', "")
    end
  end

  describe "with an app key" do
    it "uses the correct bearer token" do
      stub_request(:put, api_uri('/some/path')).
        with(headers: api_client_request_headers).
        to_return(status: 200, body: "", headers: {})

      api_client.request(:put, '/some/path', "")
    end
  end

  describe "with an IPv6 host" do
    it "connects to the address without brackets" do
      client = Customerio::BaseClient.new({ app_key: app_key }, { url: "https://[::1]:8443" })
      stub = stub_request(:get, "https://[::1]:8443/some/path").to_return(status: 200, body: "")

      expect(Net::HTTP).to receive(:new).with("::1", 8443).and_call_original
      client.request(:get, '/some/path')
      expect(stub).to have_been_requested
    end
  end

  describe "GET requests" do
    describe "with a site ID and API key" do
      it "sends a GET request with basic auth" do
        stub_request(:get, api_uri('/some/path')).
          with(headers: track_client_request_headers).
          to_return(status: 200, body: "", headers: {})

        track_client.request(:get, '/some/path', "")
      end
    end

    describe "with an app key" do
      it "sends a GET request with bearer token" do
        stub_request(:get, api_uri('/some/path')).
          with(headers: api_client_request_headers).
          to_return(status: 200, body: "", headers: {})

        api_client.request(:get, '/some/path', "")
      end
    end
  end

  describe "#verify_response" do
    it "throws an error when the response isn't between 200 and 300" do
      stub_request(:put, api_uri('/some/path')).
        with(headers: api_client_request_headers).
        to_return(status: 400, body: "", headers: {})

      expect { api_client.request_and_verify_response(:put, '/some/path', "") }.to(
        raise_error(Customerio::InvalidResponse)
      )
    end

    it "returns the response when the status is 200" do
      stub_request(:put, api_uri('/some/path')).
        with(headers: api_client_request_headers).
        to_return(status: 200, body: "Test", headers: {})

      expect(api_client.request_and_verify_response(:put, '/some/path', "").body).to eq("Test")
    end
  end

  describe "#request_multipart" do
    it "sends the parts as multipart/form-data with the client's auth" do
      stub = stub_request(:post, api_uri('/some/path'))
        .with(headers: { 'Authorization': "Bearer #{app_key}", 'User-Agent': 'Customer.io Ruby Client/' + Customerio::VERSION })
        .to_return(status: 200, body: "{}", headers: {})

      parts = [["file", "\x89PNG\x00".b, { filename: "a\"b.png", content_type: "image/png" }], ["name", "Logo"], ["parent_folder_id", 12]]
      response = api_client.request_multipart(:post, '/some/path', parts)

      expect(response.body).to eq("{}")
      expect(stub).to have_been_requested
      expect(
        a_request(:post, api_uri('/some/path')).with { |request|
          boundary = request.headers["Content-Type"][/\Amultipart\/form-data; boundary=(\S+)\z/, 1]
          expected = [
            "--#{boundary}",
            "Content-Disposition: form-data; name=\"file\"; filename=\"a%22b.png\"",
            "Content-Type: image/png",
            "",
            "\x89PNG\x00".b,
            "--#{boundary}",
            "Content-Disposition: form-data; name=\"name\"",
            "",
            "Logo",
            "--#{boundary}",
            "Content-Disposition: form-data; name=\"parent_folder_id\"",
            "",
            "12",
            "--#{boundary}--",
            "",
          ].map(&:b).join("\r\n")
          !boundary.nil? && request.body.b == expected
        }
      ).to have_been_made
    end

    it "sends a file part without a content type when none is given" do
      stub_request(:post, api_uri('/some/path')).to_return(status: 200, body: "{}", headers: {})

      api_client.request_multipart(:post, '/some/path', [["file", "x", { filename: "notes" }]])

      expect(
        a_request(:post, api_uri('/some/path')).with { |request|
          request.body.include?("Content-Disposition: form-data; name=\"file\"; filename=\"notes\"\r\n\r\nx\r\n")
        }
      ).to have_been_made
    end

    it "uses a new boundary for each request" do
      stub_request(:post, api_uri('/some/path')).to_return(status: 200, body: "{}", headers: {})
      boundaries = []
      2.times { api_client.request_multipart(:post, '/some/path', [["name", "Logo"]]) }

      expect(
        a_request(:post, api_uri('/some/path')).with { |request|
          boundaries << request.headers["Content-Type"]
          true
        }
      ).to have_been_made.twice
      expect(boundaries.uniq.size).to eq(2)
    end
  end
end

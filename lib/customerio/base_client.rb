# frozen_string_literal: true

require "json"
require "net/http"
require "securerandom"
require "uri"

module Customerio
  DEFAULT_TIMEOUT = 10

  class InvalidRequest < StandardError; end

  class InvalidResponse < StandardError
    attr_reader :code, :response

    def initialize(code, body, response = nil)
      @code = code
      @response = response

      super(body)
    end
  end

  class BaseClient
    def initialize(auth, options = {})
      @auth = auth
      @timeout = options[:timeout] || DEFAULT_TIMEOUT
      @base_uri = options[:url]
    end

    def request(method, path, body = nil, headers = {})
      execute(method, path, body, headers)
    end

    def request_and_verify_response(method, path, body = nil, headers = {})
      verify_response(request(method, path, body, headers))
    end

    # Sends a multipart/form-data request instead of a JSON one. parts is an
    # Array of `[name, value]` for a form field, or
    # `[name, value, { filename: "...", content_type: "..." }]` for a file;
    # a file without a :content_type is sent without one. Values are sent as
    # their bytes.
    def request_multipart(method, path, parts, headers = {})
      execute(method, path, nil, headers, form: parts)
    end

    private

    def execute(method, path, body = nil, headers = {}, form: nil)
      uri = URI.join(@base_uri, path)
      request_headers = headers.dup

      # hostname drops the brackets around an IPv6 address, which host keeps.
      session = Net::HTTP.new(uri.hostname, uri.port)
      session.use_ssl = uri.scheme == "https"
      session.open_timeout = @timeout
      session.read_timeout = @timeout

      req = request_class(method).new(uri.request_uri)

      request_headers["User-Agent"] = "Customer.io Ruby Client/#{VERSION}"

      if @auth.key?(:site_id) && @auth.key?(:api_key)
        req.initialize_http_header(request_headers)
        req.basic_auth @auth[:site_id], @auth[:api_key]
      else
        request_headers["Authorization"] = "Bearer #{@auth[:app_key]}"
        req.initialize_http_header(request_headers)
      end

      attach_body(req, body, form)

      session.start do |http|
        http.request(req)
      end
    end

    # Sets body on the request as JSON, or form as multipart/form-data.
    def attach_body(req, body, form)
      unless body.nil?
        req.add_field("Content-Type", "application/json")
        req.body = JSON.generate(body)
      end

      return if form.nil?

      boundary = "CustomerioRubyBoundary#{SecureRandom.hex(16)}"
      req.add_field("Content-Type", "multipart/form-data; boundary=#{boundary}")
      req.body = multipart_body(form, boundary)
    end

    def request_class(method)
      case method
      when :post
        Net::HTTP::Post
      when :put
        Net::HTTP::Put
      when :delete
        Net::HTTP::Delete
      when :get
        Net::HTTP::Get
      else
        raise InvalidRequest, "Invalid request method #{method.inspect}"
      end
    end

    # Builds a multipart/form-data body from parts, as #request_multipart
    # describes them.
    def multipart_body(parts, boundary)
      body = String.new(encoding: Encoding::BINARY)

      parts.each do |name, value, file|
        body << "--#{boundary}\r\n".b
        body << "Content-Disposition: form-data; name=\"#{multipart_quote(name)}\"".b
        body << "; filename=\"#{multipart_quote(file[:filename])}\"".b if file
        body << "\r\n".b
        body << "Content-Type: #{file[:content_type]}\r\n".b if file && file[:content_type]
        body << "\r\n".b << value.to_s.b << "\r\n".b
      end

      body << "--#{boundary}--\r\n".b
    end

    # Escapes a field name or filename for a Content-Disposition header the
    # way browsers do: a double quote, carriage return or line feed is
    # percent-encoded.
    def multipart_quote(value)
      value.to_s.gsub("\"", "%22").gsub("\r", "%0D").gsub("\n", "%0A")
    end

    def verify_response(response)
      case response
      when Net::HTTPSuccess
        response
      else
        raise InvalidResponse.new(response.code, response.body, response)
      end
    end
  end
end

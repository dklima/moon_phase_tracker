# frozen_string_literal: true

require "spec_helper"
require "webmock/rspec"

RSpec.describe MoonPhaseTracker::Client do
  subject(:client) { described_class.new }

  let(:secret) { "sk-secret-abc123" }

  def stub_api(status: 200, body: "{}", reason: "OK")
    WebMock.stub_request(:get, %r{aa\.usno\.navy\.mil})
           .to_return(status: [ status, reason ], body: body,
                      headers: { "Content-Type" => "application/json" })
  end

  def api_error
    client.phases_from_date("2025-08-04")
    fail "expected MoonPhaseTracker::APIError to be raised"
  rescue MoonPhaseTracker::APIError => e
    e
  end

  describe "error messages" do
    it "keeps the server error text out of APIError" do
      stub_api(body: { "error" => "bad token #{secret}" }.to_json)

      expect(api_error.message).not_to include(secret)
    end

    it "reports the HTTP status when the server error text is dropped" do
      stub_api(body: { "error" => "bad token #{secret}" }.to_json)

      expect(api_error.message).to include("HTTP 200")
    end

    it "keeps a malformed response body out of APIError and its cause" do
      # The JSON parser echoes body text past the failure point into ParserError#message
      stub_api(body: %( {"a":@,"k":"#{secret}"} ))

      error = api_error

      expect(error.message).not_to include(secret)
      expect(error.cause).to be_nil
    end

    it "maps a null JSON body to APIError", :aggregate_failures do
      stub_api(body: "null")

      error = api_error

      expect(error.message).to eq("Malformed response from API")
      expect(error.cause).to be_nil
    end

    it "maps an array JSON body to APIError without leaking the body", :aggregate_failures do
      stub_api(body: %( ["#{secret}"] ))

      error = api_error

      expect(error.message).to eq("Malformed response from API")
      expect(error.message).not_to include(secret)
      expect(error.cause).to be_nil
    end

    it "keeps the HTTP reason phrase out of APIError" do
      stub_api(status: 503, reason: "upstream #{secret}", body: "")

      message = api_error.message

      expect(message).not_to include(secret)
      expect(message).to include("HTTP 503")
    end

    it "maps a malformed HTTP response to APIError without leaking its status line" do
      # WebMock rebuilds status lines, so the exception is injected directly
      WebMock.stub_request(:get, %r{aa\.usno\.navy\.mil})
             .to_raise(Net::HTTPBadResponse.new(%(wrong status line: "503 #{secret}")))

      error = api_error

      expect(error.message).not_to include(secret)
      expect(error.cause).to be_nil
    end

    it "keeps a retriable status line out of NetworkError and its cause" do
      # A real status line carries the reason phrase; WebMock rebuilds it, so inject it
      WebMock.stub_request(:get, %r{aa\.usno\.navy\.mil})
             .to_raise(Net::HTTPRetriableError.new(%(502 #{secret}),
                                                   Net::HTTPInternalServerError.new("1.1", "502", secret)))

      expect { client.phases_from_date("2025-08-04") }.to raise_error(MoonPhaseTracker::NetworkError) { |error|
        expect(error.message).not_to include(secret)
        expect(error.cause).to be_nil
      }
    end
  end

  describe "input validation" do
    # Validation runs before the request, so a regression reaches the network instead
    it "rejects a date that is not in YYYY-MM-DD format" do
      expect { client.phases_from_date("08-04-2025") }
        .to raise_error(MoonPhaseTracker::InvalidDateError, "Date must be in YYYY-MM-DD format")
    end
  end
end

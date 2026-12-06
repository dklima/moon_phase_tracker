# frozen_string_literal: true

require "net/http"
require "json"
require "uri"
require_relative "rate_limiter"

module MoonPhaseTracker
  class Client
    BASE_URL = "https://aa.usno.navy.mil/api/moon/phases"
    TIMEOUT = 10

    def initialize(rate_limiter: nil)
      @uri_cache = {}
      @rate_limiter = rate_limiter || create_default_rate_limiter
    end

    def phases_from_date(date, num_phases = 12)
      validate_date_format!(date)
      validate_num_phases!(num_phases)

      params = { date: date, nump: num_phases }
      make_request("#{BASE_URL}/date", params)
    end

    def phases_for_year(year)
      validate_year!(year)

      params = { year: year }
      make_request("#{BASE_URL}/year", params)
    end

    def rate_limit_info
      @rate_limiter&.configuration
    end

    private

    def create_default_rate_limiter
      return nil if ENV["MOON_PHASE_RATE_LIMIT"] == "0" || ENV["MOON_PHASE_RATE_LIMIT"] == "false"

      RateLimiter.new
    end

    def make_request(endpoint, params = {})
      uri = build_uri(endpoint, params)

      @rate_limiter&.throttle

      begin
        response = fetch_with_timeout(uri)
        parse_response(response)
      rescue Net::OpenTimeout, Net::ReadTimeout
        # Same rule as malformed responses: no exception text in messages or cause
        raise NetworkError, "Request timeout", cause: nil
      # Net::HTTPRetriableError is not a Net::HTTPError subclass; listing it keeps 5xx status lines out
      rescue Net::HTTPError, Net::HTTPRetriableError, SocketError
        raise NetworkError, "Network error", cause: nil
      rescue Net::HTTPBadResponse, JSON::ParserError
        # Remote text stays out of messages and causes: it can carry credentials into user logs
        raise APIError, "Malformed response from API", cause: nil
      end
    end

    def build_uri(endpoint, params)
      cache_key = "#{endpoint}_#{params.hash}"

      @uri_cache[cache_key] ||= begin
        uri = URI(endpoint)
        uri.query = URI.encode_www_form(params) unless params.empty?
        uri
      end
    end

    def fetch_with_timeout(uri)
      Net::HTTP.start(uri.host, uri.port, use_ssl: uri.scheme == "https",
                                          open_timeout: TIMEOUT, read_timeout: TIMEOUT) do |http|
        request = Net::HTTP::Get.new(uri)
        request["User-Agent"] = "MoonPhaseTracker/#{MoonPhaseTracker::VERSION}"

        response = http.request(request)

        unless response.is_a?(Net::HTTPSuccess)
          raise APIError, "API request failed with HTTP #{response.code}"
        end

        response
      end
    end

    def parse_response(response)
      data = JSON.parse(response.body)

      # Server-supplied text stays out of messages: it can carry credentials into user logs
      raise APIError, "API returned an error (HTTP #{response.code})" if data["error"]

      data
    end

    def validate_date_format!(date)
      return if date.match?(/^\d{4}-\d{1,2}-\d{1,2}$/)

      raise InvalidDateError, "Date must be in YYYY-MM-DD format"
    end

    def validate_num_phases!(num_phases)
      return if num_phases.is_a?(Integer) && num_phases.between?(1, 99)

      raise InvalidDateError, "Number of phases must be between 1 and 99"
    end

    def validate_year!(year)
      current_year = Date.today.year

      return if year.is_a?(Integer) && year.between?(1700, current_year + 10)

      raise InvalidDateError, "Year must be between 1700 and #{current_year + 10}"
    end
  end
end

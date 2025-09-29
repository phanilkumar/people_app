# frozen_string_literal: true

require 'net/http'
require 'uri'
require 'json'
require 'ipaddr'
require 'maxminddb'

# Lightweight Geo-IP lookup with caching and pluggable providers.
# Defaults to ipapi.co (no key needed for basic country data).
#
# ENV:
# - GEOIP_PROVIDER: ipapi | ipinfo | maxmind (default: ipapi)
# - GEOIP_CACHE_TTL: seconds (default: 21600 = 6 hours)
# - IPAPI_API_KEY: optional key for ipapi (paid tiers)
# - IPINFO_TOKEN: optional token for ipinfo
# - MAXMIND_DB_PATH: absolute path to GeoLite2 *.mmdb file
class GeoIpService
  Result = Struct.new(:country, :region, :city, :raw, keyword_init: true)

  class << self
    def lookup(ip_address)
      return empty_result if ip_address.to_s.empty?
      return empty_result if internal_ip?(ip_address)

      cache_key = cache_key_for(ip_address)
      cached = Rails.cache.read(cache_key)
      return cached if cached.is_a?(Result)

      result = fetch_from_provider(ip_address)
      Rails.cache.write(cache_key, result, expires_in: cache_ttl)
      result
    rescue => e
      Rails.logger.debug("GeoIpService lookup error: #{e.class}: #{e.message}")
      empty_result
    end

    private

    def fetch_from_provider(ip_address)
      case provider
      when 'maxmind'
        fetch_maxmind(ip_address)
      when 'ipinfo'
        fetch_ipinfo(ip_address)
      else # 'ipapi'
        fetch_ipapi(ip_address)
      end
    end

    def fetch_maxmind(ip_address)
      db_path = ENV['MAXMIND_DB_PATH'].to_s
      return empty_result if db_path.empty?

      reader = maxmind_reader(db_path)
      record = reader.get(ip_address) || {}

      # Prefer country ISO code; fall back to registered_country
      country = safe_str(record.dig('country', 'iso_code') || record.dig('registered_country', 'iso_code'))
      region = safe_str(record.dig('subdivisions', 0, 'names', 'en') || record.dig('subdivisions', 0, 'iso_code'))
      city = safe_str(record.dig('city', 'names', 'en'))

      Result.new(
        country: country,
        region: region,
        city: city,
        raw: record
      )
    rescue => e
      Rails.logger.debug("GeoIpService maxmind error: #{e.class}: #{e.message}")
      empty_result
    end

    def fetch_ipapi(ip_address)
      api_key = ENV['IPAPI_API_KEY']
      base = 'https://ipapi.co'
      url = api_key.to_s.empty? ?
        URI.parse("#{base}/#{ip_address}/json/") :
        URI.parse("#{base}/#{ip_address}/json/?key=#{api_key}")

      data = http_get_json(url)
      Result.new(
        country: safe_str(data['country']),
        region: safe_str(data['region']),
        city: safe_str(data['city']),
        raw: data
      )
    end

    def fetch_ipinfo(ip_address)
      token = ENV['IPINFO_TOKEN']
      base = 'https://ipinfo.io'
      url = token.to_s.empty? ?
        URI.parse("#{base}/#{ip_address}/json") :
        URI.parse("#{base}/#{ip_address}/json?token=#{token}")

      data = http_get_json(url)
      Result.new(
        country: safe_str(data['country']),
        region: safe_str(data['region']),
        city: safe_str(data['city']),
        raw: data
      )
    end

    def http_get_json(uri)
      http = Net::HTTP.new(uri.host, uri.port)
      http.use_ssl = uri.scheme == 'https'
      http.open_timeout = 1.0
      http.read_timeout = 1.5
      request = Net::HTTP::Get.new(uri.request_uri)
      response = http.request(request)
      JSON.parse(response.body) rescue {}
    end

    def cache_key_for(ip_address)
      "geoip:#{provider}:#{ip_address}"
    end

    def provider
      (ENV['GEOIP_PROVIDER'] || 'ipapi').downcase
    end

    def maxmind_reader(db_path)
      @maxmind_reader ||= MaxMindDB.new(db_path)
    end

    def cache_ttl
      ttl = (ENV['GEOIP_CACHE_TTL'] || 21_600).to_i
      ttl.positive? ? ttl.seconds : 6.hours
    end

    def internal_ip?(ip)
      ipaddr = IPAddr.new(ip) rescue nil
      return true if ipaddr.nil?

      return true if ipaddr.loopback?
      # RFC1918 IPv4 ranges
      private_ranges = [
        IPAddr.new('10.0.0.0/8'),
        IPAddr.new('172.16.0.0/12'),
        IPAddr.new('192.168.0.0/16'),
      ]
      return true if private_ranges.any? { |r| r.include?(ipaddr) }

      # Unique local IPv6
      return true if IPAddr.new('fc00::/7').include?(ipaddr) rescue false

      false
    end

    def empty_result
      Result.new(country: '', region: '', city: '', raw: {})
    end

    def safe_str(value)
      value.to_s.strip
    end
  end
end

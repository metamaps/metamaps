# frozen_string_literal: true

# bad code that should be checked over before entering one of the
# nice files from the right side of this repo
class HacksController < ApplicationController
  include ActionView::Helpers::TextHelper # string truncate method

  MAX_REDIRECTS = 5

  # rate limited by rack-attack - currently 5r/s
  def load_url_title
    authorize :Hack
    render json: lookup_title(params[:url])
  end

  private

  def lookup_title(url)
    response, url = get_with_redirects(url)
    { success: true, title: get_encoded_title(response), url: url }
  rescue StandardError
    { success: false }
  end

  def get_with_redirects(url)
    uri = URI.parse(url)
    response = fetch(uri)
    redirects = 0
    while response.code == '301'
      raise ArgumentError, 'too many redirects' if (redirects += 1) > MAX_REDIRECTS
      uri = URI.join(uri, response['location'])
      response = fetch(uri)
    end
    [response, uri.to_s]
  end

  def fetch(uri)
    raise ArgumentError, 'not a public http(s) url' unless public_http_url?(uri)
    Net::HTTP.start(uri.hostname, uri.port, use_ssl: uri.scheme == 'https',
                                        open_timeout: 5, read_timeout: 5) do |http|
      http.request(Net::HTTP::Get.new(uri))
    end
  end

  # don't let users point the server at itself, the private network or the
  # cloud metadata address. (The name is resolved again on connect, so this
  # doesn't stop DNS rebinding; it blocks the plain cases.)
  def public_http_url?(uri)
    return false unless uri.is_a?(URI::HTTP) && uri.hostname.present?
    addresses = Addrinfo.getaddrinfo(uri.hostname, nil, nil, :STREAM).map(&:ip_address).uniq
    addresses.any? && addresses.none? { |ip| private_address?(IPAddr.new(ip)) }
  rescue SocketError, IPAddr::InvalidAddressError
    false
  end

  def private_address?(ip)
    ip = ip.native # ::ffff:127.0.0.1 -> 127.0.0.1
    ip.loopback? || ip.private? || ip.link_local? || IPAddr.new('0.0.0.0/8').include?(ip)
  end

  def get_encoded_title(http_response)
    # ensure there's actually an html title tag
    title = http_response.body.sub(%r{.*(<title>.*</title>).*}m, '\1')
    return '' unless title.starts_with?('<title>')
    return '' unless title.ends_with?('</title>')
    title = title.sub('<title>', '').sub(%r{</title>$}, '')

    # encode and trim the title to 140 usable characters
    charset = http_response['content-type'].sub(/.*charset=(.*);?.*/, '\1')
    charset = nil if charset == 'text/html'
    title = title.force_encoding(charset) if charset
    truncate(title, length: 140)
  end
end

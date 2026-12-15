require "net/http"

# Google Places (New), only the free or cheap parts (prices checked 15 Dec):
# - find_place_id: Text Search asking only for the place ID ("Essentials (IDs Only)", free)
# - photo: Place Details asking only for photos (free), then one Place Photos request
#   (1,000 free a month, then about $7 per 1,000; capped per day in Google Cloud)
# Google's rules: we store only the place ID; photo names expire and may not be cached,
# so every photo is looked up fresh, and each one is shown with its author's credit.
# Anything that goes wrong returns nil, so pages fall back to the category drawing.
class GooglePlaces
  BASE = "https://places.googleapis.com/v1".freeze
  TIMEOUT = 3 # seconds

  def self.enabled?
    ENV["GOOGLE_PLACES_API_KEY"].present?
  end

  def find_place_id(query)
    return unless self.class.enabled?

    data = request(Net::HTTP::Post, "#{BASE}/places:searchText", field_mask: "places.id",
                                                                 body: { textQuery: query, pageSize: 1 })
    data&.dig("places", 0, "id")
  end

  # { url:, author:, author_url: } for the place's first photo, or nil.
  def photo(place_id)
    return unless self.class.enabled? && place_id.present?

    details = request(Net::HTTP::Get, "#{BASE}/places/#{CGI.escape(place_id)}", field_mask: "photos")
    first = details&.dig("photos", 0) or return

    media = request(Net::HTTP::Get, "#{BASE}/#{first['name']}/media?maxWidthPx=800&skipHttpRedirect=true")
    return unless media&.dig("photoUri")

    author = first.dig("authorAttributions", 0) || {}
    { url: media["photoUri"], author: author["displayName"], author_url: author["uri"] }
  end

  private

  def request(verb, url, field_mask: nil, body: nil)
    req = build_request(verb, URI(url), field_mask, body)
    options = { use_ssl: true, open_timeout: TIMEOUT, read_timeout: TIMEOUT }
    response = Net::HTTP.start(req.uri.host, req.uri.port, options) { |http| http.request(req) }
    raise "Google Places #{response.code}: #{response.body.to_s.truncate(200)}" unless response.is_a?(Net::HTTPSuccess)

    JSON.parse(response.body)
  rescue StandardError => e
    Sentry.capture_exception(e)
    Rails.logger.warn("GooglePlaces failed: #{e.class}: #{e.message}")
    nil
  end

  def build_request(verb, uri, field_mask, body)
    req = verb.new(uri)
    req["X-Goog-Api-Key"] = ENV.fetch("GOOGLE_PLACES_API_KEY")
    req["X-Goog-FieldMask"] = field_mask if field_mask
    if body
      req["Content-Type"] = "application/json"
      req.body = body.to_json
    end
    req
  end
end

# An uploaded photo, stored in the database as a small WebP image (column: data).
# The including model sets the size to crop to, with WIDTH and HEIGHT.
module StoredPhoto
  extend ActiveSupport::Concern

  class Invalid < StandardError; end

  UPLOAD_TYPES = %w[image/jpeg image/png image/webp].freeze
  MAX_UPLOAD_SIZE = 5.megabytes

  included do
    validates :data, presence: true

    # Everything but the image itself, for pages that only need its URL.
    scope :without_data, -> { select(column_names - ["data"]) }
  end

  class_methods do
    # Turns an uploaded file into the cropped WebP we store (also drops the photo's
    # GPS location and other metadata). Raises Invalid with a message for the form.
    def shrink(upload)
      raise Invalid, "must be smaller than 5 MB" if upload.size > MAX_UPLOAD_SIZE
      # Read from the file itself: the browser can claim any type.
      raise Invalid, "must be a JPG, PNG or WebP image" unless UPLOAD_TYPES.include?(Marcel::MimeType.for(upload))

      upload.rewind
      to_webp(upload.read)
    end

    private

    def to_webp(image)
      require "vips" # needs the libvips system library, see Gemfile
      Vips::Image.thumbnail_buffer(image, self::WIDTH, height: self::HEIGHT, crop: :centre)
                 .webpsave_buffer(Q: 80, strip: true)
    rescue LoadError, Vips::Error => e
      Rails.logger.error("#{name}.to_webp failed: #{e.class} – #{e.message}")
      raise Invalid, "could not be read. Please try another one"
    end
  end
end

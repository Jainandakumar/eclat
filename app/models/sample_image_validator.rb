class SampleImageValidator
  SUPPORTED_TYPES = %w[image/jpeg image/png image/gif image/webp].freeze

  def self.error_for(upload)
    return if upload.blank?
    return 'Choose a JPG, PNG, GIF, or WebP image.' unless upload.is_a?(ActionDispatch::Http::UploadedFile)

    content_type = Marcel::MimeType.for(upload.tempfile)
    return if SUPPORTED_TYPES.include?(content_type)

    'Choose a JPG, PNG, GIF, or WebP image.'
  ensure
    upload.tempfile.rewind if upload.is_a?(ActionDispatch::Http::UploadedFile)
  end
end

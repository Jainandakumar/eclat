require 'aws-sdk-core'
require 'aws-sigv4'

class ImagesPresenter
  def initialize(image_object)
    @image_object = image_object
  end

  def get_image(size = "100x100")
    if @image_object.attached? && @image_object.content_type != "application/pdf"
      blob = @image_object.blob if Rails.env.development?
      if blob && blob.service.class.name == 'ActiveStorage::Service::S3Service'
        blob.service.url(blob.key, expires_in: 5.minutes, filename: blob.filename,
                         disposition: :inline, content_type: blob.content_type)
      end
      @image_object.variant(resize: size).processed
    else
      nil
    end
  rescue ActiveStorage::FileNotFoundError, Aws::Errors::MissingCredentialsError, Aws::Sigv4::Errors::MissingCredentialsError => error
    raise unless Rails.env.development?

    Rails.logger.warn(
      "Skipping unavailable image preview in development: #{error.message}"
    )
    nil
  rescue MiniMagick::Error, MiniMagick::Invalid => error
    Rails.logger.warn("Image preview could not be resized; displaying the original: #{error.message}")
    @image_object.blob
  end
end

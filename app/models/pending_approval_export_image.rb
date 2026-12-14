require 'aws-sdk-core'
require 'aws-sigv4'
require 'image_processing/mini_magick'
require 'open3'

class PendingApprovalExportImage
  EXTENSIONS = { 'image/jpeg' => 'jpg', 'image/png' => 'png', 'image/gif' => 'gif', 'image/webp' => 'webp' }.freeze
  JPEG_DIMENSION_MARKERS = ([0xc0, 0xc1, 0xc2, 0xc3, 0xc5, 0xc6, 0xc7, 0xc9, 0xca, 0xcb, 0xcd, 0xce, 0xcf]).freeze

  def self.prepare(attachment, directory, item_id:)
    return unless attachment.attached? && attachment.blob.variable?

    source = File.join(directory, "source-#{item_id}")
    File.open(source, 'wb') { |file| attachment.blob.download { |chunk| file.write(chunk) } }
    content_type = File.open(source, 'rb') { |file| Marcel::MimeType.for(file) }
    extension = EXTENSIONS[content_type]
    return unless extension

    original = "#{source}.#{extension}"
    File.rename(source, original)
    preview = File.join(directory, "preview-#{item_id}.png")
    begin
      ImageProcessing::MiniMagick.source(original).resize_to_limit(160, 160).convert('png').call(destination: preview)
      path = preview
    rescue MiniMagick::Error, MiniMagick::Invalid, Errno::ENOENT => error
      Rails.logger.warn("Could not resize export image for item #{item_id}: #{error.message}")
      path = if convert_with_sips(original, preview)
        preview
      elsif extension != 'webp'
        original
      end
      return unless path
    end

    dimensions = image_dimensions(path)
    return unless dimensions && dimensions.all?(&:positive?)

    scale = [88.0 / dimensions[0], 88.0 / dimensions[1], 1.0].min
    { path: path, width: [(dimensions[0] * scale).round, 1].max, height: [(dimensions[1] * scale).round, 1].max }
  rescue ActiveStorage::FileNotFoundError => error
    Rails.logger.warn("Could not read export image for item #{item_id}: #{error.message}")
    nil
  rescue Aws::Errors::MissingCredentialsError, Aws::Sigv4::Errors::MissingCredentialsError => error
    raise unless Rails.env.development?

    Rails.logger.warn("Could not read export image for item #{item_id}: #{error.message}")
    nil
  end

  def self.convert_with_sips(source, destination)
    return false unless File.executable?('/usr/bin/sips')

    _output, _error, status = Open3.capture3('/usr/bin/sips', '-Z', '160', '-s', 'format', 'png', source, '--out', destination)
    status.success? && File.file?(destination)
  rescue SystemCallError => error
    Rails.logger.warn("Could not convert export image: #{error.message}")
    false
  end
  private_class_method :convert_with_sips

  def self.image_dimensions(path)
    File.open(path, 'rb') do |file|
      signature = file.read(24)
      return signature.byteslice(16, 8).unpack('N2') if signature&.start_with?("\x89PNG\r\n\x1a\n".b) && signature.bytesize >= 24
      return signature.byteslice(6, 4).unpack('v2') if signature&.start_with?('GIF8') && signature.bytesize >= 10
      return unless signature&.start_with?("\xff\xd8".b)

      file.seek(2)
      until file.eof?
        next unless file.read(1) == "\xff".b
        marker = file.read(1)&.ord
        marker = file.read(1)&.ord while marker == 0xff
        break unless marker
        next if marker == 0x01 || (0xd0..0xd9).cover?(marker)

        length = file.read(2)&.unpack1('n')
        break unless length && length >= 2
        if JPEG_DIMENSION_MARKERS.include?(marker)
          data = file.read(5)
          return data.byteslice(1, 4).unpack('n2').reverse if data && data.bytesize == 5
          break
        end
        file.seek(length - 2, IO::SEEK_CUR)
      end
      nil
    end
  end
  private_class_method :image_dimensions
end

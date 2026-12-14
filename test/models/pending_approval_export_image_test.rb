require 'test_helper'
require 'minitest/mock'
require 'tmpdir'
require 'aws-sdk-core'
require 'aws-sigv4'
require 'base64'

class PendingApprovalExportImageTest < ActiveSupport::TestCase
  self.fixture_table_names = []

  test 'embeds locally available images with their aspect ratio' do
    image_path = Rails.root.join('app/assets/images/ei_logo.jpg')
    blob = Object.new
    blob.define_singleton_method(:variable?) { true }
    blob.define_singleton_method(:download) { |&block| block.call(File.binread(image_path)) }
    attachment = Object.new
    attachment.define_singleton_method(:attached?) { true }
    attachment.define_singleton_method(:blob) { blob }

    Dir.mktmpdir do |directory|
      image = PendingApprovalExportImage.prepare(attachment, directory, item_id: 1)
      assert File.file?(image[:path])
      assert_operator image[:width], :<=, 88
      assert_operator image[:height], :<=, 88
      assert_in_delta 321.0 / 316, image[:width].to_f / image[:height], 0.03
    end
  end

  test 'handles missing local files and missing AWS credentials in development' do
    [ActiveStorage::FileNotFoundError, Aws::Errors::MissingCredentialsError, Aws::Sigv4::Errors::MissingCredentialsError].each do |error_class|
      blob = Object.new
      blob.define_singleton_method(:variable?) { true }
      blob.define_singleton_method(:download) { |&| raise error_class.new }
      attachment = Object.new
      attachment.define_singleton_method(:attached?) { true }
      attachment.define_singleton_method(:blob) { blob }

      Dir.mktmpdir do |directory|
        Rails.env.stub(:development?, true) do
          assert_nil PendingApprovalExportImage.prepare(attachment, directory, item_id: 1)
        end
      end
    end
  end

  test 'embeds png and gif images even when the image processor is unavailable' do
    images = {
      'png' => 'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+jRZkAAAAASUVORK5CYII=',
      'gif' => 'R0lGODlhAQABAIAAAAAAAP///yH5BAEAAAAALAAAAAABAAEAAAIBRAA7'
    }
    PendingApprovalExportImage
    images.each do |extension, encoded|
      contents = Base64.decode64(encoded)
      blob = Object.new
      blob.define_singleton_method(:variable?) { true }
      blob.define_singleton_method(:download) { |&block| block.call(contents) }
      attachment = Object.new
      attachment.define_singleton_method(:attached?) { true }
      attachment.define_singleton_method(:blob) { blob }

      Dir.mktmpdir do |directory|
        ImageProcessing::MiniMagick.stub(:source, ->(*) { raise MiniMagick::Error, 'Unavailable' }) do
          image = PendingApprovalExportImage.prepare(attachment, directory, item_id: 1)
          assert_includes [".#{extension}", '.png'], File.extname(image[:path])
          assert_equal image[:width], image[:height]
          assert_operator image[:width], :<=, 88
        end
      end
    end
  end

  test 'converts webp images with the macOS image tool when ImageMagick is unavailable' do
    skip 'macOS image tool is unavailable' unless File.executable?('/usr/bin/sips')

    contents = Base64.decode64('UklGRiIAAABXRUJQVlA4IBYAAAAwAQCdASoBAAEAAUAmJaQAA3AA/vuUAAA=')
    blob = Object.new
    blob.define_singleton_method(:variable?) { true }
    blob.define_singleton_method(:download) { |&block| block.call(contents) }
    attachment = Object.new
    attachment.define_singleton_method(:attached?) { true }
    attachment.define_singleton_method(:blob) { blob }

    Dir.mktmpdir do |directory|
      ImageProcessing::MiniMagick.stub(:source, ->(*) { raise MiniMagick::Error, 'Unavailable' }) do
        image = PendingApprovalExportImage.prepare(attachment, directory, item_id: 1)
        assert_equal '.png', File.extname(image[:path])
        assert_equal image[:width], image[:height]
        assert_operator image[:width], :<=, 88
      end
    end
  end
end

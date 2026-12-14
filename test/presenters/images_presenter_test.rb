require 'test_helper'
require 'aws-sdk-core'
require 'aws-sigv4'
require 'minitest/mock'
require 'active_storage/service/s3_service'

class ImagesPresenterTest < ActiveSupport::TestCase
  self.fixture_table_names = []

  test 'uses the original when image processing is unavailable' do
    blob = Object.new
    attachment = Object.new
    attachment.define_singleton_method(:attached?) { true }
    attachment.define_singleton_method(:content_type) { 'image/jpeg' }
    attachment.define_singleton_method(:blob) { blob }
    attachment.define_singleton_method(:variant) { |*| raise MiniMagick::Error, 'ImageMagick unavailable' }

    assert_same blob, ImagesPresenter.new(attachment).get_image
  end

  test 'skips missing storage credentials and files only in development' do
    [Aws::Errors::MissingCredentialsError, Aws::Sigv4::Errors::MissingCredentialsError, ActiveStorage::FileNotFoundError].each do |error_class|
      attachment = Object.new
      attachment.define_singleton_method(:attached?) { true }
      attachment.define_singleton_method(:content_type) { 'image/jpeg' }
      blob = Object.new
      blob.define_singleton_method(:service) { Object.new }
      attachment.define_singleton_method(:blob) { blob }
      attachment.define_singleton_method(:variant) { |*| raise error_class.new }
      presenter = ImagesPresenter.new(attachment)

      Rails.env.stub(:development?, true) do
        assert_nil presenter.get_image, "#{error_class} should not break local previews"
      end
      Rails.env.stub(:development?, false) do
        assert_raises(error_class) { presenter.get_image }
      end
    end
  end

  test 'skips inaccessible S3 images before returning a cached variant in development' do
    service = ActiveStorage::Service::S3Service.allocate
    service.define_singleton_method(:url) { |*args, **options| raise Aws::Sigv4::Errors::MissingCredentialsError.new }
    blob = Object.new
    blob.define_singleton_method(:service) { service }
    blob.define_singleton_method(:key) { 'image-key' }
    blob.define_singleton_method(:filename) { 'image.jpg' }
    blob.define_singleton_method(:content_type) { 'image/jpeg' }
    attachment = Object.new
    attachment.define_singleton_method(:attached?) { true }
    attachment.define_singleton_method(:content_type) { 'image/jpeg' }
    attachment.define_singleton_method(:blob) { blob }
    attachment.define_singleton_method(:variant) { |*| raise 'Variant should not be accessed without storage credentials' }

    Rails.env.stub(:development?, true) do
      assert_nil ImagesPresenter.new(attachment).get_image
    end
  end
end

ENV['RAILS_ENV'] ||= 'test'
require File.expand_path('../../config/environment', __FILE__)
require 'rails/test_help'

class ActiveSupport::TestCase
  # Setup all fixtures in test/fixtures/*.yml for all tests in alphabetical order.
  fixtures :all

  # Add more helper methods to be used by all tests here...
end

module ControllerTestContext
  def self.included(base)
    base.include Devise::Test::IntegrationHelpers
  end

  def create_admin_context
    @admin = User.create!(name: 'Test administrator', email: 'admin@example.test', phone: '1234567890', password: 'password123', is_active: true, is_admin: true, buyer_ids: [])
    @buyer = Buyer.create!(name: 'Test vendor', address: 'Test address')
    sign_in @admin
  end
end

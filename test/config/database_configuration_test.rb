require 'test_helper'
require 'erb'
require 'yaml'

class DatabaseConfigurationTest < ActiveSupport::TestCase
  self.fixture_table_names = []

  test 'production retains the existing Render database when no URL is configured' do
    with_database_url(nil) do
      config = production_config
      assert_equal 'eclat-couriers-0d01', config[:host]
      assert_equal 3306, config[:port]
      assert_equal 'eclat-couriers', config[:database]
    end
  end

  test 'production database URL overrides the Render fallback' do
    with_database_url('mysql2://test_user:test_password@override.example:4407/override_db') do
      config = production_config
      assert_equal 'override.example', config[:host]
      assert_equal 4407, config[:port]
      assert_equal 'override_db', config[:database]
      assert_equal 'test_user', config[:username]
    end
  end

  private

  def production_config
    yaml = ERB.new(Rails.root.join('config/database.yml').read).result
    configs = ActiveRecord::DatabaseConfigurations.new(YAML.safe_load(yaml, aliases: true))
    configs.configs_for(env_name: 'production').first.configuration_hash
  end

  def with_database_url(value)
    previous = ENV['DATABASE_URL']
    value.nil? ? ENV.delete('DATABASE_URL') : ENV['DATABASE_URL'] = value
    yield
  ensure
    previous.nil? ? ENV.delete('DATABASE_URL') : ENV['DATABASE_URL'] = previous
  end
end

# frozen_string_literal: true

# Run as a Render cron job in the same region as the private MySQL service.
# The API key is supplied by Render, never stored in this file.
require 'json'
require 'net/http'
require 'socket'
require 'timeout'
require 'uri'

class RenderServiceSchedule
  API_URL = 'https://api.render.com/v1/services'
  MAX_WAIT_SECONDS = 300
  POLL_SECONDS = 5

  def initialize(api:, mysql_id:, web_id:, mysql_ready:, clock: -> { Process.clock_gettime(Process::CLOCK_MONOTONIC) }, sleeper: ->(seconds) { sleep(seconds) })
    @api, @mysql_id, @web_id, @mysql_ready = api, mysql_id, web_id, mysql_ready
    @clock, @sleeper = clock, sleeper
  end

  def resume
    change(@mysql_id, 'resume', false)
    wait_until('MySQL to accept connections') { @mysql_ready.call }
    change(@web_id, 'resume', false)
    puts 'Both services have been resumed.'
  end

  def suspend
    change(@web_id, 'suspend', true)
    change(@mysql_id, 'suspend', true)
    puts 'Both services have been suspended.'
  end

  private

  def change(service_id, action, desired_suspended)
    state = @api.state(service_id)
    unless state == desired_suspended
      @api.change(service_id, action)
      wait_until("#{service_id} to become #{desired_suspended ? 'suspended' : 'active'}") { @api.state(service_id) == desired_suspended }
    end
  end

  def wait_until(description)
    deadline = @clock.call + MAX_WAIT_SECONDS
    until yield
      raise "Timed out waiting for #{description}" if @clock.call >= deadline

      @sleeper.call(POLL_SECONDS)
    end
  end
end

class RenderScheduleApi
  def initialize(key)
    @key = key
  end

  def state(id)
    response = request(Net::HTTP::Get, id)
    JSON.parse(response.body).fetch('suspended')
  end

  def change(id, action)
    request(Net::HTTP::Post, id, action)
  end

  private

  def request(method, id, action = nil)
    raise 'Invalid service ID' unless id.match?(/\Asrv-[a-z0-9]+\z/)
    raise 'Invalid action' if action && !%w[resume suspend].include?(action)

    uri = URI([RenderServiceSchedule::API_URL, id, action].compact.join('/'))
    request = method.new(uri)
    request['Authorization'] = "Bearer #{@key}"
    request['Accept'] = 'application/json'
    response = Net::HTTP.start(uri.host, uri.port, use_ssl: true, open_timeout: 10, read_timeout: 30) { |http| http.request(request) }
    raise "Render API #{method.name.split('::').last} failed for #{id}: HTTP #{response.code}" unless response.is_a?(Net::HTTPSuccess)

    response
  end
end

if $PROGRAM_NAME == __FILE__
  action = ARGV.fetch(0) { abort 'Usage: ruby script/render_service_schedule.rb resume|suspend' }
  abort 'Action must be resume or suspend' unless %w[resume suspend].include?(action)
  host = ENV.fetch('MYSQL_PRIVATE_HOST')
  port = Integer(ENV.fetch('MYSQL_PRIVATE_PORT', '3306'))
  ready = lambda do
    Socket.tcp(host, port, connect_timeout: 3) { |socket| socket.close }
    true
  rescue SystemCallError, SocketError, Timeout::Error
    false
  end
  scheduler = RenderServiceSchedule.new(api: RenderScheduleApi.new(ENV.fetch('RENDER_API_KEY')), mysql_id: ENV.fetch('MYSQL_SERVICE_ID'), web_id: ENV.fetch('WEB_SERVICE_ID'), mysql_ready: ready)
  scheduler.public_send(action)
end

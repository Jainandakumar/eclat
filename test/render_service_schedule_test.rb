require 'minitest/autorun'
require_relative '../script/render_service_schedule'

class RenderServiceScheduleTest < Minitest::Test
  class FakeApi
    attr_reader :calls

    def initialize(states)
      @states, @calls = states, []
    end

    def state(id)
      @calls << "state:#{id}"
      @states.fetch(id)
    end

    def change(id, action)
      @calls << "#{action}:#{id}"
      @states[id] = action == 'resume' ? 'not_suspended' : 'suspended'
    end
  end

  def test_resumes_database_and_waits_for_it_before_starting_web
    api = FakeApi.new('db' => 'suspended', 'web' => 'suspended')
    ready = -> { api.calls << 'mysql-ready'; true }
    scheduler(api, ready).resume
    assert_operator api.calls.index('resume:db'), :<, api.calls.index('mysql-ready')
    assert_operator api.calls.index('mysql-ready'), :<, api.calls.index('resume:web')
  end

  def test_suspends_web_before_database
    api = FakeApi.new('db' => 'not_suspended', 'web' => 'not_suspended')
    scheduler(api, -> { true }).suspend
    assert_operator api.calls.index('suspend:web'), :<, api.calls.index('suspend:db')
  end

  def test_does_not_start_web_if_database_is_not_ready
    api = FakeApi.new('db' => 'suspended', 'web' => 'suspended')
    time = 0
    job = scheduler(api, -> { false }, clock: -> { time }, sleeper: ->(seconds) { time += seconds })
    assert_raises(RuntimeError) { job.resume }
    refute_includes api.calls, 'resume:web'
  end

  def test_repeated_runs_do_not_repeat_api_changes
    api = FakeApi.new('db' => 'not_suspended', 'web' => 'not_suspended')
    scheduler(api, -> { true }).resume
    refute api.calls.any? { |call| call.start_with?('resume:') }
  end

  private

  def scheduler(api, ready, **options)
    RenderServiceSchedule.new(api: api, mysql_id: 'db', web_id: 'web', mysql_ready: ready, **options)
  end
end

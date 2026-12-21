# frozen_string_literal: true

require "tablecheck"
require "webmock/rspec"

RSpec.configure do |config|
  # Enable flags like --only-failures and --next-failure
  config.example_status_persistence_file_path = ".rspec_status"

  # Disable RSpec exposing methods globally on `Module` and `main`
  config.disable_monkey_patching!

  config.expect_with :rspec do |c|
    c.syntax = :expect
  end

  # Keep test output clean: the global logger is silenced by default, and
  # logging specs attach their own logger (or spy) explicitly.
  config.before(:each) do
    Tablecheck.configuration.logger = nil
  end
end

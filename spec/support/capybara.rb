# frozen_string_literal: true

# Capybara + Cuprite setup for system specs. Drives real headless Chromium so
# we don't fake the JS layer (chat ActionCable, matching auto-redirect, etc.).
require "capybara/rspec"
require "capybara/cuprite"

Capybara.register_driver(:cuprite) do |app|
  Capybara::Cuprite::Driver.new(
    app,
    window_size: [ 1280, 800 ],
    headless: ENV["HEADFUL"].blank?,
    process_timeout: 20,
    timeout: 15,
    js_errors: true,
    inspector: ENV["INSPECTOR"].present?,
    browser_options: {
      "no-sandbox" => nil,
      "disable-dev-shm-usage" => nil
    }
  )
end

Capybara.server = :puma, { Silent: true, Threads: "1:4" }
Capybara.default_max_wait_time = 5
Capybara.default_driver = :rack_test
Capybara.javascript_driver = :cuprite
Capybara.disable_animation = true

# Pin the server to all interfaces so the Cuprite browser can reach it via
# `127.0.0.1`. `localhost` resolves to ::1 first on macOS and Puma binds to v4.
Capybara.server_host = "127.0.0.1"
Capybara.app_host = "http://127.0.0.1"

RSpec.configure do |config|
  config.before(type: :system) do
    driven_by :rack_test
  end

  config.before(type: :system, js: true) do
    driven_by :cuprite
  end
end

# frozen_string_literal: true

class Rack::Attack
  throttle("onboarding/ip", limit: 60, period: 1.minute) do |req|
    req.ip if req.path.start_with?("/onboarding")
  end

  throttle("api/ip", limit: 30, period: 1.minute) do |req|
    req.ip if req.path.start_with?("/api")
  end
end

# frozen_string_literal: true

class Rack::Attack
  throttle("onboarding/ip", limit: 60, period: 1.minute) do |req|
    req.ip if req.path.start_with?("/onboarding")
  end

  throttle("api/ip", limit: 30, period: 1.minute) do |req|
    req.ip if req.path.start_with?("/api")
  end

  # Public legal forms — strict throttling to prevent inbox flooding of
  # abuse@/privacy@. Limits chosen so a typical good-faith reporter never
  # hits them, but mass-scripts get blocked quickly.
  throttle("report/ip", limit: 5, period: 1.hour) do |req|
    req.ip if req.path == "/report" && req.post?
  end

  throttle("dsr/ip", limit: 3, period: 1.hour) do |req|
    req.ip if req.path == "/dsr-request" && req.post?
  end

  # Daily fallback in case attacker rotates IPs slowly. Bucket per
  # /24 network to slow distributed spam.
  throttle("report/network", limit: 30, period: 1.day) do |req|
    next unless req.path == "/report" && req.post?

    req.ip.to_s.split(".").first(3).join(".") if req.ip
  end

  # Admin login lockout — 5 attempts per 20 minutes per IP.
  throttle("admin-login/ip", limit: 5, period: 20.minutes) do |req|
    req.ip if req.path == "/admin/sign_in" && req.post?
  end
end

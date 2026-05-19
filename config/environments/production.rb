require "active_support/core_ext/integer/time"

Rails.application.configure do
  # Settings specified here will take precedence over those in config/application.rb.

  # Code is not reloaded between requests.
  config.enable_reloading = false

  # Eager load code on boot for better performance and memory savings (ignored by Rake tasks).
  config.eager_load = true

  # Full error reports are disabled.
  config.consider_all_requests_local = false

  # Turn on fragment caching in view templates.
  config.action_controller.perform_caching = true

  # Cache assets for far-future expiry since they are all digest stamped.
  config.public_file_server.headers = { "cache-control" => "public, max-age=#{1.year.to_i}" }

  # Enable serving of images, stylesheets, and JavaScripts from an asset server.
  # config.asset_host = "http://assets.example.com"

  # Store uploaded files on the local file system (see config/storage.yml for options).
  config.active_storage.service = :local

  # TLS is terminated by Cloudflare; the app itself receives requests over the
  # private network as HTTP, but X-Forwarded-Proto is forwarded so Rails knows
  # the original scheme. This lets `force_ssl` redirects target HTTPS without
  # forcing local HTTPS termination.
  config.assume_ssl = true

  # Force all access over SSL, set Strict-Transport-Security with preload,
  # and mark cookies as secure.
  config.force_ssl  = true
  config.ssl_options = {
    hsts: { expires: 1.year, subdomains: true, preload: true },
    redirect: { exclude: ->(request) { request.path == "/up" } }
  }

  # Log to STDOUT with the current request id as a default log tag.
  config.log_tags = [ :request_id ]
  config.logger   = ActiveSupport::TaggedLogging.logger(STDOUT)

  # Change to "debug" to log everything (including potentially personally-identifiable information!).
  config.log_level = ENV.fetch("RAILS_LOG_LEVEL", "info")

  # Prevent health checks from clogging up the logs.
  config.silence_healthcheck_path = "/up"

  # Don't log any deprecations.
  config.active_support.report_deprecations = false

  # Replace the default in-process memory cache store with a durable alternative.
  # config.cache_store = :mem_cache_store

  # Replace the default in-process and non-durable queuing backend for Active Job.
  # config.active_job.queue_adapter = :resque

  # Bubble up email errors so a misconfigured SMTP doesn't silently swallow
  # legal-notice mail to abuse@/privacy@.
  config.action_mailer.raise_delivery_errors = true
  config.action_mailer.perform_deliveries    = true
  config.action_mailer.delivery_method       = :smtp

  config.action_mailer.default_url_options = {
    host:     ENV.fetch("CANONICAL_HOST", "maskchat.app"),
    protocol: "https"
  }

  # SMTP credentials live in `Rails.application.credentials.smtp`; the
  # production environment requires them to be present at boot. Add them via
  # `bin/rails credentials:edit -e production`.
  config.action_mailer.smtp_settings = {
    address:              Rails.application.credentials.dig(:smtp, :address),
    port:                 Rails.application.credentials.dig(:smtp, :port) || 587,
    domain:               Rails.application.credentials.dig(:smtp, :domain) || ENV.fetch("CANONICAL_HOST", "maskchat.app"),
    user_name:            Rails.application.credentials.dig(:smtp, :user_name),
    password:             Rails.application.credentials.dig(:smtp, :password),
    authentication:       :plain,
    enable_starttls_auto: true
  }.compact

  # Enable locale fallbacks for I18n (makes lookups for any locale fall back to
  # the I18n.default_locale when a translation cannot be found).
  config.i18n.fallbacks = true

  # Do not dump schema after migrations.
  config.active_record.dump_schema_after_migration = false

  # Only use :id for inspections in production.
  config.active_record.attributes_for_inspect = [ :id ]

  # DNS rebinding protection (`Host` header) — only requests with one of the
  # canonical hosts are accepted. Health-check endpoint is exempted because
  # Kubernetes/Kamal probes use the pod IP, not a Host header.
  canonical = ENV.fetch("CANONICAL_HOST", "maskchat.app")
  config.hosts = [
    canonical,
    "www.#{canonical}",
    /.*\.#{Regexp.escape(canonical)}/
  ]
  config.host_authorization = { exclude: ->(request) { request.path == "/up" } }
end

source "https://rubygems.org"

# Bundle edge Rails instead: gem "rails", github: "rails/rails", branch: "main"
gem "rails", "~> 8.1.3"
# The modern asset pipeline for Rails [https://github.com/rails/propshaft]
gem "propshaft"
# Use postgresql as the database for Active Record
gem "pg", "~> 1.1"
# Use the Puma web server [https://github.com/puma/puma]
gem "puma", ">= 5.0"
# Bundle and transpile JavaScript [https://github.com/rails/jsbundling-rails]
gem "jsbundling-rails"
# Hotwire's SPA-like page accelerator [https://turbo.hotwired.dev]
gem "turbo-rails"
# Hotwire's modest JavaScript framework [https://stimulus.hotwired.dev]
gem "stimulus-rails"
# Bundle and process CSS [https://github.com/rails/cssbundling-rails]
gem "cssbundling-rails"
# Build JSON APIs with ease [https://github.com/rails/jbuilder]
gem "jbuilder"

# Anonymous identity (ULID for `users.anon_id`, `conversations.id`)
gem "ulid"

# Полный набор русских/английских переводов для встроенных
# хелперов Rails: `time_ago_in_words`, число падежей, формат
# дат и т.д. Без этого view показывает «Translation missing:
# ru.datetime.distance_in_words.x_minutes».
gem "rails-i18n", "~> 8.0"

# Admin authentication
gem "devise", "~> 5.0", ">= 5.0.3"

# Use Active Model has_secure_password [https://guides.rubyonrails.org/active_model_basics.html#securepassword]
# gem "bcrypt", "~> 3.1.7"

# Windows does not include zoneinfo files, so bundle the tzinfo-data gem
gem "tzinfo-data", platforms: %i[ windows jruby ]

# Use the database-backed adapters for Rails.cache, Active Job, and Action Cable
gem "solid_cache"
gem "solid_queue"
gem "solid_cable"

# Action Cable adapter: redis (production cable.yml); dev uses async. Solid Cable is DB-backed separately.
gem "redis", ">= 4.0.1"

gem "rack-attack"
gem "view_component"

# Markdown rendering for legal/*.md pages. Used by LegalController +
# bin/legal-sync. Pinned because legal docs are version-controlled and
# we want byte-identical output across deploys.
gem "redcarpet", "~> 3.6"

# Reduces boot times through caching; required in config/boot.rb
gem "bootsnap", require: false

# Deploy this application anywhere as a Docker container [https://kamal-deploy.org]
gem "kamal", require: false

# Add HTTP asset caching/compression and X-Sendfile acceleration to Puma [https://github.com/basecamp/thruster/]
gem "thruster", require: false

# Use Active Storage variants [https://guides.rubyonrails.org/active_storage_overview.html#transforming-images]
gem "image_processing", "~> 1.2"

group :development, :test do
  # See https://guides.rubyonrails.org/debugging_rails_applications.html#debugging-with-the-debug-gem
  gem "debug", platforms: %i[ mri windows ], require: "debug/prelude"

  # Audits gems for known security defects (use config/bundler-audit.yml to ignore issues)
  gem "bundler-audit", require: false

  # Static analysis for security vulnerabilities [https://brakemanscanner.org/]
  gem "brakeman", require: false

  # Omakase Ruby styling [https://github.com/rubocop-rails-omakase/]
  gem "rubocop-rails-omakase", require: false
end

group :development do
  # Use console on exceptions pages [https://github.com/rails/web-console]
  gem "web-console"
end

gem "rspec-rails", "~> 8.0", groups: [ :development, :test ]
gem "factory_bot_rails", "~> 6.5", groups: [ :development, :test ]
gem "mock_redis", ">= 0.46", group: :test

# Capybara + Cuprite — real headless Chromium for system specs.
# Replaces hand-rolled manual regression for stable flows.
gem "capybara", "~> 3.40", group: :test
gem "cuprite", "~> 0.15", group: :test

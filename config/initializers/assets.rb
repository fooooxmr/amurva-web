# Be sure to restart your server when you modify this file.

# Version of your assets, change this if you want to expire all your assets.
Rails.application.config.assets.version = "1.0"

# Make self-hosted fonts servable through propshaft. Without this entry,
# `url("../fonts/onest/...")` inside onest.css wouldn't resolve.
Rails.application.config.assets.paths << Rails.root.join("app", "assets", "fonts")

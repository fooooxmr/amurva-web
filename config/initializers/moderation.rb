# frozen_string_literal: true

# Drop the cached stop-word lists on every Rails reload so devs can edit
# config/moderation/*.yml without restarting the server.
Rails.application.reloader.to_prepare do
  Moderation::StopWordList.reload! if defined?(Moderation::StopWordList)
end

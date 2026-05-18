# frozen_string_literal: true

module RequestAnonSession
  def sign_in_anon!(user)
    host! "www.example.com"

    allow_any_instance_of(ApplicationController).to receive(:anon_id).and_return(user.anon_id)
    allow_any_instance_of(ApplicationController).to receive(:current_user).and_return(user)
  end
end

RSpec.configure do |config|
  config.include RequestAnonSession, type: :request
end

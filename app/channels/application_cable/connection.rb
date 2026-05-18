# frozen_string_literal: true

module ApplicationCable
  class Connection < ActionCable::Connection::Base
    identified_by :current_user

    def connect
      anon = cookies.signed[:anon_id].presence
      reject_unauthorized_connection unless anon

      user = User.find_by(anon_id: anon)
      reject_unauthorized_connection unless user

      self.current_user = user
    end
  end
end

# frozen_string_literal: true

require "rails_helper"

# Проверяет, что данные настроения пользователя долетают до layout
# в виде `data-mood="<mood>"` на <body> — это включает соответствующую
# палитру и фоновый арт в CSS (см. amurva-ui.css `body.app-body[data-mood=…]`).
RSpec.describe "Mood-driven theming", type: :request do
  context "anonymous visitor (no mood yet)" do
    it "renders the body with an empty `data-mood`" do
      get root_path
      expect(response.body).to match(/<body[^>]*data-mood=""/)
    end
  end

  context "onboarded user" do
    User::MOODS.each do |mood|
      it "puts data-mood=\"#{mood}\" on the body when the user's mood is :#{mood}" do
        user = create(:user, :onboarded, mood: mood)
        sign_in_anon!(user)

        get root_path

        expect(response.body).to match(/<body[^>]*data-mood="#{mood}"/)
      end
    end
  end
end

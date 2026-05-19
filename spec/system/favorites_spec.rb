# frozen_string_literal: true

require "rails_helper"

# Covers E5 MVP: save a partner from chat, find them on /favorites, remove.
RSpec.describe "Favorites", type: :system, js: true do
  before do
    enable_qa_mode!
    pass_onboarding!(mood: "talk")
    visit matching_path
    click_button "[QA] Подсоединить фейкового собеседника"
    expect(page).to have_current_path(%r{/conversations/[0-9A-Z]+}, ignore_query: true)
    @conversation = Conversation.last
    auto_accept_confirms!
  end

  it "saves a partner from the chat toolbar and shows them on /favorites" do
    open_chat_action!(I18n.t("conversations.favorite_add")) do |modal|
      within(modal) { click_button I18n.t("conversations.favorite_dialog.add_confirm") }
    end

    # На странице чата notice-тосты подавлены (см. amurva-ui.css —
    # «.page-chat .toast--notice { display: none }»): inline-фидбэк
    # даёт сама кнопка тулбара, превращаясь в «Сохранён».
    expect(page).to have_button(I18n.t("conversations.favorite_added"), wait: 5)

    real_user = User.where("anon_id NOT LIKE 'QA%'").first
    peer_id = @conversation.peer_a_anon_id == real_user.anon_id ? @conversation.peer_b_anon_id : @conversation.peer_a_anon_id
    expect(Favorite.alive.where(user_anon_id: real_user.anon_id, peer_anon_id: peer_id)).to exist

    visit favorites_path
    expect(page).to have_css(".favorite-card")
  end

  it "removes a partner via the action menu (delete-self)" do
    real_user = User.where("anon_id NOT LIKE 'QA%'").first
    create(:favorite,
           user_anon_id: real_user.anon_id,
           peer_anon_id: @conversation.peer_b_anon_id)

    visit favorites_path
    expect(page).to have_css(".favorite-card")

    within(".favorite-card") do
      # «⋮» открывает details-меню; затем выбираем «Удалить у себя»
      find("summary.favorite-card__menu-trigger").click
      click_button I18n.t("favorites.actions.delete_self")
    end

    # confirm dialog
    within(".modal__dialog", text: I18n.t("favorites.delete_self_dialog.title")) do
      click_button I18n.t("favorites.delete_self_dialog.confirm")
    end

    expect(page).to have_content(I18n.t("favorites.empty_title"), wait: 5)
  end
end

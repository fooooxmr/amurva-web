Rails.application.routes.draw do
  devise_for :admin_users,
             path: "admin",
             skip: [ :registrations ],
             controllers: { sessions: "admin/sessions" }
  # Define your application routes per the DSL in https://guides.rubyonrails.org/routing.html

  # Reveal health status on /up that returns 200 if the app boots with no exceptions, otherwise 500.
  # Can be used by load balancers and uptime monitors to verify that the app is live.
  get "up" => "rails/health#show", as: :rails_health_check

  # E13 PWA: dynamic manifest + service worker.
  # SW отдаётся как application/javascript (вот для чего нужен Rails::PWA
  # controller), и не имеет ограничений origin: scope="/" работает.
  get "manifest.json",  to: "rails/pwa#manifest", defaults: { format: :json }, as: :pwa_manifest
  get "service-worker.js", to: "rails/pwa#service_worker", defaults: { format: :js }, as: :pwa_service_worker

  root "home#index"

  resource :onboarding, only: [], controller: "onboarding" do
    get :age
    post :confirm_age
    get :mood
    post :select_mood
    get :tags
    post :complete
  end

  # Legal documents — version-controlled in app/legal/*.md, rendered by
  # LegalController. ru is default-locale without prefix; en is under /en.
  scope "(:locale)", locale: /en/, defaults: { locale: "ru" } do
    get "legal",                  to: "legal#index",   as: :legal_index
    get "legal/:slug",            to: "legal#show",    as: :legal_document,
                                  constraints: { slug: /[a-z][a-z0-9\-]+/ }
    # История версий документа (см. Privacy Policy §«История изменений»).
    # Минимальный snapshot — текущая версия и git-history (если задан
    # `LEGAL_HISTORY_REPO_URL`).
    get "legal/:slug/history",    to: "legal#history", as: :legal_document_history,
                                  constraints: { slug: /[a-z][a-z0-9\-]+/ }
  end

  # Public forms — notice-and-takedown + Data Subject Requests.
  # GET /report → form; POST /report → submission; GET /report/:id → ack.
  get  "/report",      to: "content_reports#new",    as: :new_content_report
  post "/report",      to: "content_reports#create", as: :content_reports
  get  "/report/:id",  to: "content_reports#show",   as: :content_report,
                       constraints: { id: /REP-[A-Z0-9]+/ }

  get  "/dsr-request",     to: "dsr_requests#new",    as: :new_dsr_request
  post "/dsr-request",     to: "dsr_requests#create", as: :dsr_requests
  get  "/dsr-request/:id", to: "dsr_requests#show",   as: :dsr_request,
                           constraints: { id: /DSR-[A-Z0-9]+/ }

  # UK Online Safety Act 2023 s. 12 — geoblock with explanation page.
  get "/blocked/uk", to: "blocked#uk", as: :blocked_uk

  # Sitemap for search engines + transparency.
  get "/sitemap.xml", to: "sitemaps#index", defaults: { format: :xml }

  # CSP violation reports (Content-Security-Policy `report-uri`).
  post "/csp-violation-report", to: "csp_violations#create"

  # Backward-compatible redirects from pre-v1.0 stub pages.
  get "privacy",              to: redirect("/legal/privacy-policy", status: 301)
  get "terms",                to: redirect("/legal/terms-of-service", status: 301)
  get "community-guidelines", to: redirect("/legal/community-guidelines", status: 301)
  get "about",                to: redirect("/legal/imprint", status: 301)

  get "health", to: "health#show"

  resource :matching, only: %i[show create destroy], controller: "matching"
  resources :conversations, only: %i[show] do
    member do
      post :end
      post :report
      post :block
    end

    # Post-chat opinion: пользователь может (опционально) поставить
    # тёплый/нейтральный/холодный rating + теги после завершения чата.
    resource :rating, only: %i[new create], controller: "peer_ratings"

    # E11: реакции (emoji) на конкретное сообщение через стабильный
    # `mid`. Toggle-семантика: повторный POST с тем же emoji снимает
    # реакцию. Snapshot реактов broadcast'ится через ConversationChannel.
    resources :reactions, only: %i[create], controller: "message_reactions"

    # E11.3: правка/удаление сообщения. Адресуется по `mid` (ULID),
    # см. `MessagesController`.
    resources :messages, only: %i[update destroy], param: :id
  end

  resources :favorites, only: %i[index create destroy], param: :peer_anon_id do
    collection do
      delete :delete_chat
      post :block_peer
      post :report
    end
  end

  resource :profile, only: %i[edit update], controller: "profiles"

  # Lazy-pool цитат под настроение. Пуш-ловер 5000 строк (по 1k на mood)
  # в HTML-атрибут — это 250+КБ inline JSON на каждый рендер, что прибивает
  # FCP и тянет лишний трафик на mobile. Поэтому отдаём JSON-endpoint:
  # mood-quote stimulus-controller подгружает пул при connect и пишет в
  # localStorage с TTL 1 час, чтобы между переходами не качать заново.
  get "/quotes/:mood", to: "quotes#show", as: :mood_quotes,
                      constraints: { mood: /talk|argue|quiet|sad|flirt/ },
                      defaults: { format: :json }

  # «Почувствуй себя причастным» — публичная форма обратной связи,
  # куда любой пользователь может прислать пожелание, идею или
  # сообщить о баге. Запросы попадают в админку, где админ
  # помечает их решёнными и добавляет комментарий.
  resources :feedbacks, only: %i[new create]
  # Публичная страница тикета — открывается по `public_token` без
  # аутентификации. Юзер кладёт ссылку в закладку и возвращается
  # посмотреть, что ответил админ.
  get "/feedbacks/:token", to: "feedbacks#show", as: :public_feedback

  namespace :admin do
    root to: "dashboard#show"
    resources :reports, only: %i[index show update]
    resources :users, only: %i[index show], param: :anon_id
    post "users/:anon_id/moderate", to: "moderations#create", as: :user_moderate
    resources :feedbacks, only: %i[index show update]
  end

  # QA test kit — pair with a fake peer, toggle the helper UI. Routes only
  # exist in environments where `Rails.application.config.qa_tools_enabled`
  # is true (development + test); see `config/initializers/qa_tools.rb`.
  if Rails.application.config.x.qa_tools_enabled
    namespace :qa do
      post "session/enable",      to: "sessions#enable",      as: :session_enable
      post "session/disable",     to: "sessions#disable",     as: :session_disable
      post "session/login_admin", to: "sessions#login_admin", as: :session_login_admin

      post "matching/fake_peer",      to: "matching#fake_peer",      as: :matching_fake_peer
      post "matching/clear_cooldown", to: "matching#clear_cooldown", as: :matching_clear_cooldown
      post "matching/clear_queue",    to: "matching#clear_queue",    as: :matching_clear_queue

      post "users/ban_self",   to: "users#ban_self",   as: :users_ban_self
      post "users/unban_self", to: "users#unban_self", as: :users_unban_self

      resources :conversations, only: [] do
        member do
          post :fake_peer_message
          post :fake_peer_end
        end
      end
    end
  end
end

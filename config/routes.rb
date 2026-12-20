# HTML routes (German paths, docs/api-contract.md section 4) and the versioned JSON API (/api/v1, section 1).
Rails.application.routes.draw do
  # Liveness probe for Docker/Fly/Render (excluded from host authorization and the SSL redirect).
  get "up" => "rails/health#show", as: :rails_health_check

  # PWA (Rails 8 files in app/views/pwa): /manifest.json and /service-worker.js
  get "manifest" => "rails/pwa#manifest", as: :pwa_manifest
  get "service-worker" => "rails/pwa#service_worker", as: :pwa_service_worker

  # Hotwire Native path configuration (static JSON, future native shells)
  get "configurations/:platform", to: "configurations#show", as: :native_configuration, constraints: { platform: /ios_v1|android_v1/ }, defaults: { format: :json }

  # ---------------------------------------------------------------- HTML
  root "home#show"

  # Learning rounds ("Runden")
  post "runden", to: "rounds#create", as: :rounds
  get "runden/:id/uebung", to: "rounds#exercise", as: :round_exercise
  post "runden/:id/weiter", to: "rounds#advance", as: :round_advance
  post "runden/:id/antworten", to: "answers#create", as: :round_answers
  get "runden/:id/auswertung", to: "recaps#show", as: :round_recap

  # n-Deklination word drill ("Wortübung"), opened by the normal Üben button when the learner keeps missing these words
  # The multiple-choice drill covers cases, prepositions, adjectives and genders, not only words: /quiz, not /woerter (owner, 2026-12-09).
  post "quiz", to: "word_drills#create", as: :word_drills
  get "quiz/:id", to: "word_drills#show", as: :word_drill
  post "quiz/:id/antworten", to: "word_drills#answer", as: :word_drill_answers
  post "quiz/:id/weglassen", to: "word_drills#drop", as: :word_drill_drop
  get "quiz/:id/auswertung", to: "word_drills#recap", as: :word_drill_recap
  # Old /woerter links (open tabs, history) still land on the same quiz.
  get "woerter/:id", to: redirect { |p, req| "/quiz/#{p[:id]}#{"?#{req.query_string}" if req.query_string.present?}" }
  get "woerter/:id/auswertung", to: redirect { |p, req| "/quiz/#{p[:id]}/auswertung#{"?#{req.query_string}" if req.query_string.present?}" }
  post "woerter/:id/antworten", to: "word_drills#answer"

  # Reports ("Fehler melden")
  get "fehler-melden", to: "reports#new", as: :new_report
  post "fehler-meldungen", to: "reports#create", as: :reports

  get "niveau", to: "level_ups#show", as: :level_up
  get "staerken", to: "strengths#show", as: :strengths
  get "analyse", to: "analyses#show", as: :analysis
  get "so-entscheidet-luecke", to: "insights#show", as: :insight
  post "nachschlagen", to: "lookups#create", as: :lookups
  get "regeln", to: "rule_cards#index", as: :rule_cards
  get "regeln/:slug", to: "rule_cards#show", as: :rule_card, constraints: { slug: %r{[^/]+} } # card ids contain dots (ART.DAT)

  # Leaderboards
  get "rangliste", to: "leaderboards#show", as: :leaderboard
  get "rangliste/themen", to: "leaderboards#topics", as: :leaderboard_topics
  get "rangliste/themen/:slug", to: "leaderboards#topic", as: :leaderboard_topic

  # Groups
  get "gruppen", to: "groups#index", as: :groups
  post "gruppen", to: "groups#create"
  post "gruppen/beitreten", to: "group_memberships#create", as: :join_group
  get "gruppen/:id", to: "groups#show", as: :group
  delete "gruppen/:id/mitgliedschaft", to: "group_memberships#destroy", as: :group_membership
  delete "gruppen/:id/mitglieder/:user", to: "group_members#destroy", as: :group_member
  post "gruppen/:id/einladung", to: "group_invites#rotate", as: :group_invite_rotation
  get "g/:code", to: "group_invites#show", as: :group_invite

  # Account and identity
  get "registrieren", to: "registrations#new", as: :signup
  post "registrieren", to: "registrations#create"
  get "anmelden", to: "logins#new", as: :login
  post "anmelden", to: "logins#create"
  delete "abmelden", to: "logins#destroy", as: :logout
  get "konto/zusammenfuehren", to: "merges#show", as: :account_merge
  post "konto/zusammenfuehren", to: "merges#create"
  get "konto", to: "accounts#show", as: :account
  delete "konto", to: "accounts#destroy"
  patch "konto/name", to: "accounts#update_name", as: :account_name
  get "sprache", to: "accounts#language", as: :language_prompt
  patch "konto/sprache", to: "accounts#update_translation_language", as: :account_translation_language
  patch "konto/passwort", to: "accounts#update_password", as: :account_password
  get "passwort/vergessen", to: "password_resets#new", as: :new_password_reset
  post "passwort/vergessen", to: "password_resets#create", as: :password_resets
  get "passwort/zuruecksetzen/:token", to: "password_resets#edit", as: :edit_password_reset
  patch "passwort/zuruecksetzen", to: "password_resets#update", as: :password_reset

  # Legal and static pages
  get "impressum", to: "pages#imprint", as: :imprint
  get "datenschutz", to: "pages#privacy", as: :privacy
  get "offline", to: "pages#offline", as: :offline
  get "404", to: "errors#not_found", as: :not_found_page
  get "500", to: "errors#internal_error", as: :internal_error_page

  # Admin (HTML twins of endpoints 31-37, 42, 43)
  namespace :admin do
    get "meldungen", to: "reports#index", as: :reports
    get "aufgaben/:id", to: "exercises#show", as: :exercise
    post "aufgaben/:id/freigeben", to: "exercises#approve", as: :approve_exercise
    post "aufgaben/:id/verwerfen", to: "exercises#reject", as: :reject_exercise
    get "pool", to: "pool#show", as: :pool
    get "laeufe", to: "generation_runs#index", as: :generation_runs
    patch "namen/:id", to: "users#update", as: :user
    get "regelkarten", to: "rule_cards#index", as: :rule_cards
  end

  # Screen previews from sample data (frontend visual checks); never routed in production.
  if Rails.env.development? || Rails.env.test?
    get "dev/previews", to: "dev/previews#index", as: :dev_previews
    get "dev/previews/:name", to: "dev/previews#show", as: :dev_preview
  end

  # ---------------------------------------------------------------- JSON API
  namespace :api, defaults: { format: :json } do
    namespace :v1 do
      get "health", to: "health#show"
      get "openapi.yaml", to: "openapi#show", format: false

      post "auth/guest", to: "auth#guest"
      post "auth/signup", to: "auth#signup"
      post "auth/login", to: "auth#login"
      delete "auth/session", to: "auth#logout"
      post "auth/merge", to: "auth#merge"
      post "auth/password_reset", to: "auth#password_reset"
      post "auth/password_reset/confirm", to: "auth#password_reset_confirm"

      get "me", to: "me#show"
      patch "me", to: "me#update"
      delete "me", to: "me#destroy"
      patch "me/password", to: "me#password"
      get "me/progress", to: "me#progress"
      get "me/mastery", to: "me#mastery"

      post "sessions", to: "sessions#create"
      get "sessions/current", to: "sessions#current"
      get "sessions/:session_id", to: "sessions#show"
      post "sessions/:session_id/next_item", to: "sessions#next_item"
      get "sessions/:session_id/recap", to: "sessions#recap"

      post "items/:item_id/answer", to: "items#answer"
      post "items/:item_id/report", to: "items#report"

      get "topics", to: "topics#index"
      get "rule_cards", to: "rule_cards#index"
      get "rule_cards/:card_id", to: "rule_cards#show", constraints: { card_id: %r{[^/]+} } # card ids contain dots
      get "leaderboards", to: "leaderboards#show"

      get "groups", to: "groups#index"
      post "groups", to: "groups#create"
      post "groups/join", to: "groups#join"
      get "groups/preview", to: "groups#preview"
      get "groups/:group_id", to: "groups#show"
      delete "groups/:group_id/membership", to: "groups#leave"
      delete "groups/:group_id/members/:user_id", to: "groups#kick"
      post "groups/:group_id/invite/rotate", to: "groups#rotate_invite"

      post "users/:user_id/report", to: "users#report"

      namespace :admin do
        get "reports", to: "reports#index"
        get "exercises/:exercise_id", to: "exercises#show"
        post "exercises/:exercise_id/approve", to: "exercises#approve"
        post "exercises/:exercise_id/reject", to: "exercises#reject"
        post "topup", to: "topup#create"
        get "pool", to: "pool#show"
        get "generation_runs", to: "generation_runs#index"
        patch "users/:user_id", to: "users#update"
        get "rule_cards", to: "rule_cards#index"
      end

      # Anything else under /api/v1 gets the JSON error envelope, not an HTML 404.
      match "*unmatched", to: "base#route_not_found", via: :all, format: false
    end

    match "*unmatched", to: "v1/base#route_not_found", via: :all, format: false
  end
end

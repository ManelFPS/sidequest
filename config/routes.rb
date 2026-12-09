Rails.application.routes.draw do
  devise_for :users, controllers: {
    registrations: 'registrations'
  }

  root "pages#home"

  # Developer 1 — Groups and organizer dashboard
  resources :groups, only: %i[index show new create edit update] do
    resources :events, only: %i[new create]
  end

  resources :events, only: %i[show edit update] do
    # Developer 2 — Events and activities
    member do
      patch :finalize
    end

    resources :activities, only: %i[new create edit update destroy] do
      member do
        patch :publish
      end
    end

    # Lead Programmer — Participant management
    resources :participants, only: %i[create edit update destroy] do
      member do
        patch :regenerate_access
        patch :revoke_access
      end
    end

    # Developer 4 — AI assistant
    resource :ai_chat, only: %i[show create] do
      resources :ai_messages, only: :create
    end
  end

  # Lead Programmer — Guest invitations
  get "invite/:token", to: "guests/sessions#show", as: :guest_invitation
  post "invite/:token", to: "guests/sessions#create"

  namespace :guests do
    resource :session, only: :destroy

    resources :events, only: [] do
      resource :participant, only: %i[show edit update]
    end
  end
end

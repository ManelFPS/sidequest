Rails.application.routes.draw do
  devise_for :users, controllers: {
    registrations: 'registrations'
  }

  root "pages#home"

  # The signed-in user's profile photo (the form is on the profile page)
  resource :avatar, only: %i[show update]

  # Developer 1 — Groups and organizer dashboard
  resources :groups, only: %i[index show new create edit update destroy] do
    resources :events, only: %i[new create]
    resource :photo, only: :show, controller: "group_photos"
  end

  resources :events, only: %i[show edit update destroy] do
    member do
      patch :finalize
      patch :reopen # undo finalize (organizer only)
    end

    resources :activities, only: %i[new create edit update destroy]

    resources :polls, only: %i[new create destroy]

    resources :participants, only: %i[create edit update destroy] do
      # The organizer takes part too: POST /events/:event_id/participants/join
      collection do
        post :join
        post :copy # reuse another event's guest list
      end

      member do
        patch :regenerate_access
        patch :revoke_access
      end
    end

    resource :ai_chat, only: %i[show create] do
      post :retry_reply
      post :add_suggestion
      delete :clear
      resources :ai_messages, only: :create
    end
  end

  # "Add to calendar" on the final plan: /calendar/<signed event id>.ics
  get "calendar/:id", to: "calendars#show", as: :event_calendar, format: :ics

  # A real photo of an activity's place (Google Places), by signed activity id
  get "place-photos/:id", to: "place_photos#show", as: :place_photo

  get "invite/:token", to: "guests/sessions#show", as: :guest_invitation
  post "invite/:token", to: "guests/sessions#create"

  namespace :guests do
    resource :session, only: :destroy

    resources :events, only: [] do
      resource :participant, only: %i[show edit update] do
        patch :rsvp # Going / Maybe / Can't make it, once the plan is final
        patch :rate # "How was it?", once the event is completed
      end

      resources :activities, only: :create # guests suggest an idea

      # A guest's ballot for one poll: /guests/events/:event_id/polls/:poll_id/response
      resources :polls, only: [] do
        resource :response, only: %i[new create edit update], controller: "poll_responses"
      end
    end
  end
end

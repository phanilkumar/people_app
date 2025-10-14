Rails.application.routes.draw do
  get "home/index"
  devise_for :users, controllers: {
    omniauth_callbacks: "users/omniauth_callbacks",
    sessions: "users/sessions"
  }
  
  # Phone authentication routes within Devise scope
  devise_scope :user do
    get '/phone_otp_verification', to: 'users/sessions#phone_otp_verification', as: :phone_otp_verification
    post '/verify_phone_otp', to: 'users/sessions#verify_phone_otp'
    post '/resend_phone_otp', to: 'users/sessions#resend_phone_otp'
  end
  # Legal pages
  get "/terms", to: "legal#terms", as: :terms
  get "/privacy", to: "legal#privacy", as: :privacy
  # Define your application routes per the DSL in https://guides.rubyonrails.org/routing.html

  # Reveal health status on /up that returns 200 if the app boots with no exceptions, otherwise 500.
  # Can be used by load balancers and uptime monitors to verify that the app is live.
  get "up" => "rails/health#show", as: :rails_health_check

  # Render dynamic PWA files from app/views/pwa/* (remember to link manifest in application.html.erb)
  # get "manifest" => "rails/pwa#manifest", as: :pwa_manifest
  # get "service-worker" => "rails/pwa#service_worker", as: :pwa_service_worker

  # Favicon route
  get "favicon.ico", to: redirect("/assets/favicon.ico", status: 301)

  # Defines the root path route ("/")
  root "home#index"
end

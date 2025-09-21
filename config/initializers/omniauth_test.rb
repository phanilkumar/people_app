if Rails.env.test?
  require "omniauth"
  OmniAuth.config.test_mode = true
  OmniAuth.config.allowed_request_methods = [ :get, :post ]
end

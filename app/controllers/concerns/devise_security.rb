# frozen_string_literal: true

module DeviseSecurity
  extend ActiveSupport::Concern

  included do
    # No security checks - relying on rate limiting only
  end

  private

end

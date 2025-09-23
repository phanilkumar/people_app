class LegalController < ApplicationController
  def terms
    respond_to do |format|
      format.html  # fallback (full page if JS disabled)
      format.turbo_stream
    end
  end

  def privacy
    respond_to do |format|
      format.html  # fallback (full page if JS disabled)
      format.turbo_stream
    end
  end
end

require 'rails_helper'

RSpec.describe LegalController, type: :request do
  describe 'GET #terms' do
    context 'when requesting HTML format' do
      it 'returns a successful response' do
        get terms_path
        expect(response).to have_http_status(:success)
      end

      it 'renders the terms template' do
        get terms_path
        expect(response).to render_template(:terms)
      end

      it 'returns HTML content type' do
        get terms_path
        expect(response.content_type).to include('text/html')
      end

      it 'includes proper HTML structure' do
        get terms_path
        expect(response.body).to include('<div class="legal-page">')
      end

      it 'renders the terms partial' do
        get terms_path
        expect(response.body).to include('legal-page')
      end
    end

    context 'when requesting turbo_stream format' do
      it 'returns a successful response' do
        get terms_path, params: {}, headers: { 'Accept' => 'text/vnd.turbo-stream.html' }
        expect(response).to have_http_status(:success)
      end

      it 'renders the turbo_stream template' do
        get terms_path, params: {}, headers: { 'Accept' => 'text/vnd.turbo-stream.html' }
        expect(response).to render_template('legal/terms')
      end

      it 'returns turbo_stream content type' do
        get terms_path, params: {}, headers: { 'Accept' => 'text/vnd.turbo-stream.html' }
        expect(response.content_type).to include('text/vnd.turbo-stream.html')
      end
    end

    context 'with different request formats' do
      it 'handles HTML requests by default' do
        get terms_path
        expect(response.content_type).to include('text/html')
      end

      it 'responds to turbo_stream format when requested' do
        get terms_path, params: {}, headers: { 'Accept' => 'text/vnd.turbo-stream.html' }
        expect(response).to have_http_status(:success)
      end
    end
  end

  describe 'GET #privacy' do
    context 'when requesting HTML format' do
      it 'returns a successful response' do
        get privacy_path
        expect(response).to have_http_status(:success)
      end

      it 'renders the privacy template' do
        get privacy_path
        expect(response).to render_template(:privacy)
      end

      it 'returns HTML content type' do
        get privacy_path
        expect(response.content_type).to include('text/html')
      end

      it 'includes proper HTML structure' do
        get privacy_path
        expect(response.body).to include('<div class="legal-page">')
      end

      it 'renders the privacy partial' do
        get privacy_path
        expect(response.body).to include('legal-page')
      end
    end

    context 'when requesting turbo_stream format' do
      it 'returns a successful response' do
        get privacy_path, params: {}, headers: { 'Accept' => 'text/vnd.turbo-stream.html' }
        expect(response).to have_http_status(:success)
      end

      it 'renders the turbo_stream template' do
        get privacy_path, params: {}, headers: { 'Accept' => 'text/vnd.turbo-stream.html' }
        expect(response).to render_template('legal/privacy')
      end

      it 'returns turbo_stream content type' do
        get privacy_path, params: {}, headers: { 'Accept' => 'text/vnd.turbo-stream.html' }
        expect(response.content_type).to include('text/vnd.turbo-stream.html')
      end
    end

    context 'with different request formats' do
      it 'handles HTML requests by default' do
        get privacy_path
        expect(response.content_type).to include('text/html')
      end

      it 'responds to turbo_stream format when requested' do
        get privacy_path, params: {}, headers: { 'Accept' => 'text/vnd.turbo-stream.html' }
        expect(response).to have_http_status(:success)
      end
    end
  end

  describe 'controller behavior' do
    it 'inherits from ApplicationController' do
      expect(LegalController.superclass).to eq(ApplicationController)
    end

    it 'responds to terms action' do
      expect(LegalController.new).to respond_to(:terms)
    end

    it 'responds to privacy action' do
      expect(LegalController.new).to respond_to(:privacy)
    end
  end

  describe 'view rendering' do
    it 'uses the correct layout for terms' do
      get terms_path
      expect(response).to render_template('layouts/application')
    end

    it 'uses the correct layout for privacy' do
      get privacy_path
      expect(response).to render_template('layouts/application')
    end
  end

  describe 'routing' do
    it 'generates terms_path helper' do
      expect(terms_path).to eq('/terms')
    end

    it 'generates privacy_path helper' do
      expect(privacy_path).to eq('/privacy')
    end
  end

  describe 'response formats' do
    context 'for terms action' do
      it 'responds to HTML format' do
        get terms_path, params: {}, headers: { 'Accept' => 'text/html' }
        expect(response).to have_http_status(:success)
      end

      it 'responds to turbo_stream format' do
        get terms_path, params: {}, headers: { 'Accept' => 'text/vnd.turbo-stream.html' }
        expect(response).to have_http_status(:success)
      end
    end

    context 'for privacy action' do
      it 'responds to HTML format' do
        get privacy_path, params: {}, headers: { 'Accept' => 'text/html' }
        expect(response).to have_http_status(:success)
      end

      it 'responds to turbo_stream format' do
        get privacy_path, params: {}, headers: { 'Accept' => 'text/vnd.turbo-stream.html' }
        expect(response).to have_http_status(:success)
      end
    end
  end

  describe 'accessibility and security' do
    it 'allows access to terms without authentication' do
      get terms_path
      expect(response).to have_http_status(:success)
    end

    it 'allows access to privacy without authentication' do
      get privacy_path
      expect(response).to have_http_status(:success)
    end

    it 'does not require CSRF token for GET requests' do
      get terms_path
      expect(response).to have_http_status(:success)
    end
  end
end

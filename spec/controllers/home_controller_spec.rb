require 'rails_helper'

RSpec.describe HomeController, type: :request do
  describe 'GET #index' do
    context 'when user is not authenticated' do
      it 'returns a successful response' do
        get root_path
        expect(response).to have_http_status(:success)
      end

      it 'renders the index template' do
        get root_path
        expect(response).to render_template(:index)
      end

      it 'renders content for unauthenticated users' do
        get root_path
        expect(response.body).to include('Welcome to Ecommerce App')
        expect(response.body).to include('Please sign up or log in to access all features')
        expect(response.body).to include('Sign Up')
        expect(response.body).to include('Login')
      end

      it 'does not render authenticated user content' do
        get root_path
        expect(response.body).not_to include('Hello,')
        expect(response.body).not_to include('Profile')
        expect(response.body).not_to include('Products')
        expect(response.body).not_to include('Orders')
      end
    end

    context 'when user is authenticated' do
      let(:user) { create(:user) }

      before do
        sign_in user
      end

      it 'returns a successful response' do
        get root_path
        expect(response).to have_http_status(:success)
      end

      it 'renders the index template' do
        get root_path
        expect(response).to render_template(:index)
      end

      it 'renders content for authenticated users' do
        get root_path
        expect(response.body).to include('Welcome to Ecommerce App')
        expect(response.body).to include("Hello, <strong>#{user.email}</strong>!")
        expect(response.body).to include('You can now access all the features')
        expect(response.body).to include('Profile')
        expect(response.body).to include('Products')
        expect(response.body).to include('Orders')
      end

      it 'does not render unauthenticated user content' do
        get root_path
        expect(response.body).not_to include('Please sign up or log in to access all features')
        expect(response.body).not_to include('Sign Up')
        expect(response.body).not_to include('Login')
      end

      it 'includes user-specific links' do
        get root_path
        expect(response.body).to include('Edit Profile')
        expect(response.body).to include(edit_user_registration_path)
      end

      it 'shows coming soon buttons for future features' do
        get root_path
        expect(response.body).to include('Coming Soon')
      end
    end

    context 'with different user types' do
      let(:user) { create(:user, email: 'test@example.com') }

      before do
        sign_in user
      end

      it 'displays the correct user email' do
        get root_path
        expect(response.body).to include('test@example.com')
      end
    end

    context 'response headers and content type' do
      it 'returns HTML content type' do
        get root_path
        expect(response.content_type).to include('text/html')
      end

      it 'includes proper HTML structure' do
        get root_path
        expect(response.body).to include('<div class="jumbotron')
        expect(response.body).to include('<h1 class="display-4">')
      end
    end
  end

  describe 'controller behavior' do
    it 'inherits from ApplicationController' do
      expect(HomeController.superclass).to eq(ApplicationController)
    end

    it 'responds to index action' do
      expect(HomeController.new).to respond_to(:index)
    end
  end

  describe 'view rendering' do
    it 'uses the correct layout' do
      get root_path
      expect(response).to render_template('layouts/application')
    end

    context 'with different request formats' do
      it 'handles HTML requests by default' do
        get root_path
        expect(response.content_type).to include('text/html')
      end
    end
  end
end

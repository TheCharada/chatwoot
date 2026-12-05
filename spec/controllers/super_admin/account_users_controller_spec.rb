require 'rails_helper'

RSpec.describe 'Super Admin Account Users API', type: :request do
  let(:super_admin) { create(:super_admin) }

  describe 'association search' do
    let!(:account) { create(:account, name: 'Unique Lookup Account') }
    let!(:user) { create(:user, name: 'Lookup Person', email: 'lookup-person@example.com') }

    it 'requires Super Admin authentication' do
      get '/super_admin/accounts.json', params: { search: account.name }

      expect(response).not_to have_http_status(:ok)
    end

    it 'returns matching accounts with the picker response format' do
      sign_in(super_admin, scope: :super_admin)
      get '/super_admin/accounts.json', params: { search: account.name }

      expect(response).to have_http_status(:ok)
      expect(response.parsed_body['resources']).to include(
        'id' => account.id, 'dashboard_display_name' => AccountDashboard.new.display_resource(account)
      )
    end

    it 'finds users by email without loading all users' do
      sign_in(super_admin, scope: :super_admin)
      get '/super_admin/users.json', params: { search: user.email }

      expect(response).to have_http_status(:ok)
      expect(response.parsed_body['resources']).to include(
        'id' => user.id, 'dashboard_display_name' => UserDashboard.new.display_resource(user), 'email' => user.email
      )
    end
  end

  describe 'GET /super_admin/account_users/new' do
    context 'when it is an unauthenticated super admin' do
      it 'returns unauthorized' do
        get '/super_admin/account_users/new'
        expect(response).to have_http_status(:redirect)
      end
    end

    context 'when it is an authenticated super admin' do
      it 'shows the account user create page' do
        sign_in(super_admin, scope: :super_admin)
        get '/super_admin/account_users/new'
        expect(response).to have_http_status(:success)
      end
    end
  end
end

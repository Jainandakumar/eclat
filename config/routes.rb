Rails.application.routes.draw do
  # For details on the DSL available within this file, see https://guides.rubyonrails.org/routing.html
  get "up" => "rails/health#show", as: :rails_health_check
  devise_for :users, controllers: { registrations: 'registrations' }

	root to: 'home#index'

	resources :buyers do

		member do
			get :pending_buyer_comments, :pending_buyer_approval, :buyer_approved_items, :reminder_mail
			post :update_pending_buyer_comments, :update_pending_buyer_approval, :update_buyer_approved_items
		end

		resources :couriers do

   		member do
				get :sample_type_items
				patch :approve_status
			end

   		resources :items do

				collection do
					get :delete_multiple_items, :edit_delivery_items
					post :save_items, :update_delivery_items
				end
   		end
		end

		member do 
			get :get_teams
		end

		resources :teams do
			resources :team_members
		end
	end

	post :staff, to: 'users#create', as: :create_staff
	resources :users
	resources :sample_types

	get :reports, to: 'reports#index'
	get :download_report, to: 'reports#download_report'
	post :send_reminder_mail, to: 'items#send_reminder_mail'
	get :all_couriers, to: 'couriers#all_couriers'
	get :new_courier, to: 'couriers#new_courier'
	post :save_courier, to: 'couriers#save_courier'
	get :undelivered_couriers, to: 'couriers#undelivered_couriers'
	post :update_courier_delivery_dates, to: 'couriers#update_courier_delivery_dates'
	get :pending_comments, to: 'home#pending_comments'
	get :pending_approval, to: 'home#pending_approval'
	post :export_pending_approval, to: 'home#export_pending_approval', defaults: { format: :xlsx }
	get :approved_items, to: 'home#approved_items'
end

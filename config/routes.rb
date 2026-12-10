Rails.application.routes.draw do
  # Namespace para Portal
  namespace :portal do
    get "/login", to: "authentication#login"
    post "/new_login", to: "authentication#new_login"
    get "/signup", to: "authentication#signup"
    post "/signup", to: "authentication#user_request"
    get "/validating_user", to: "authentication#validating_user"
    post "/signup_create", to: "authentication#signup_create"
    put "/logout", to: "authentication#logout"

    get "/home", to: "home#index"

    # Productos y canjes
    get "/productos", to: "products#index"
    get "/mis_productos", to: "products#my_products"
    post "/productos/canjear/:product_id", to: "products#canjear_producto", as: :canjear_producto

    # Usuarios
    patch "/users/update", to: "users#update"
    get "/users/edit_password", to: "users#edit_password"
    resource :profile, only: [:show, :update]
    resources :addresses, only: [:show,:update,:destroy]
      
    # Carrito y compras
    # resource :cart, only: [:show] do
    #   post 'add/:id', to: 'carts#add', as: 'add'
    #   post 'increase/:id', to: 'carts#increase', as: 'increase'
    #   post 'decrease/:id', to: 'carts#decrease', as: 'decrease'
    #   delete 'remove/:id', to: 'carts#remove', as: 'remove'
    #   post 'apply_discount_code', to: 'carts#apply_discount_code', as: 'apply_discount_code'
    # end

    resource :cart, only: [:show] do
      post :checkout, to: 'carts#create_order'
    end

    #purchases
    get "/purchases", to: "purchases#index"

    resources :purchases, only: [:index, :show] do
      member do
        get :download_ticket
      end
      post :upload_proof
    end

    # Checkout
    get "checkout", to: "carts#checkout", as: 'checkout'
    post "checkout", to: "carts#create_purchase", as: 'create_purchase'

    # Compras
    resources :purchases, only: [:index, :show] do
      get "schedule_appointment", to: "purchases#schedule_appointment"
      post "confirm_appointment", to: "purchases#confirm_appointment"
      get "estado_entrega", to: "purchases#delivery_status_real_time"
      get "refresh_delivery_status", to: "purchases#refresh_delivery_status"
    end

    root "landing#index"
  end

  # Namespace para Admin
  namespace :admin do

    # Home
    get "/home", to: "home#index"

    # Autenticación Admin
    get "/login", to: "authentication#login"
    post "/new_login", to: "authentication#new_login"
    get "/signup", to: "authentication#signup"
    post "/signup", to: "authentication#user_request"
    get "/validating_user", to: "authentication#validating_user"
    post "/signup_create", to: "authentication#signup_create"
    put "/logout", to: "authentication#logout"

    #USUARIOS
    resources :users, only: [:index, :edit, :destroy, :new]
    post "/users/create", to: "users#create"
    patch "/users/update", to: "users#update"
    get "/users/edit_password", to: "users#edit_password"
    patch "/users/:id/update_password", to: "users#update_password", as: "user_update_password"

    #EMPLEADOS
    resources :empleados do
      resources :asistencias, only: [:index] do
        collection do
          post :actualizar_semana
        end
      end

      resources :movimientos_planilla, only: [:index, :new, :create, :destroy]
    end

    #PLANILLAS
    resources :planillas do
      member do
        post :procesar # Botón para disparar planilla.generar_planilla!
      end
      resources :boletas_de_pago, only: [:show]
    end

    # Devoluciones
    resources :devoluciones, only: [:index, :new, :create, :show, :edit, :update, :destroy] do
      member do
        patch :autorizar_devolucion
        get :generate_pdf
      end
      collection do
        get :generate_report
        get :api_sale_details
        get :api_available_sales
      end
    end

    #ROLES
    resources :roles, except: [:show]

    #CONFIGURACION PLANILLA
    resource :configuracion_planilla, only: [:show, :edit, :update], controller: 'configuracion_planillas'

    #COTIZACIONES
    resources :cotizaciones do
      member do
        get :pdf
        get :datos_pdf
        get :descargar_pdf
      end
    end

    #CLIENTES
    resources :clients do
      resources :client_cars, except: [:index]
    end

    #CARROS DE LOS CLIENTES
    resources :client_cars, only: [] do
      resources :service_orders, except: [:index]
    end

    #MANTENIMIENTOS DE VEHICULOS
    # Ruta independiente para listar todas las órdenes de trabajo / facturas si se desea
    resources :service_orders do
      member do
        get :print_pdf
        get :print_ticket_pdf
      end
    end

    #PROVEEDORES
    resources :suppliers do
      member do
        get :invoices # Para ver rápido las facturas de este proveedor
      end
    end

    #FACTURAS DE PROVEEDOR
    resources :supplier_invoices do
      member do
        get :history
      end
      resources :supplier_payments, only: [:create, :destroy] # Para agregar/eliminar abonos
    end

    #TIPOS DE CARRO
    resources :car_types

    #MENSAJERO
    resources :delivery_drivers, only: [:index, :new, :create, :edit, :update]

    # PRODUCTOS
    get "/productos", to: "products#index"
    get "/productos/new", to: "products#new"
    post "/productos/create", to: "products#create"
    get "/productos/:product_id/canjes", to: "products#product_sales", as: :product_sales
    get "/productos/:product_id/edit", to: "products#edit", as: :edit_product
    put "/productos/update", to: "products#update"
    delete "/productos/destroy", to: "products#destroy", as: :destroy_product
    patch "/productos/mark_as_delivered", to: "products#mark_as_delivered"
    get 'products/search', to: 'products#search'
    get 'products/catalogo', to: 'products#catalogo'

    # INVENTARIO
    get "/productos/inventario", to: "products#inventory", as: :inventory_admin_products
    get "/productos/devueltos", to: "products#devueltos", as: :admin_returned_products

    #MARCAS
    resources :marcas, only: [:index, :new, :create, :edit, :update, :destroy]

    #CATEGORIES
    resources :categories, only: [:index, :new, :create, :edit, :update, :destroy]

    #PRODUCT HISTORIES
    resources :product_histories, only: [:index, :show, :destroy], path: "productos/historial"
 
    resources :customer_lists

    resources :email_themes
    resources :email_templates do
      member do
        post :send_to_active_clients
        post :send_broadcast
      end
    end

    #Cajas
    get "/cajas", to: "cajas#index"
    get "/cajas/new", to: "cajas#new"
    post "/cajas/create", to: "cajas#create"
    get "/cajas/edit", to: "cajas#edit"
    patch "/cajas/update", to: "cajas#update"

    # Cajeros
    get "/cajeros", to: "cajeros#index"
    get "/cajeros/new", to: "cajeros#new"
    post "/cajeros/create", to: "cajeros#create"
    get "/cajeros/edit", to: "cajeros#edit"
    patch "/cajeros/update", to: "cajeros#update"

    # 🔹 Reportes
    get 'reports', to: 'reports#index', as: :admin_reports
    get 'reports/top_products', to: 'reports#top_products', as: :top_products_admin_reports
    get 'reports/top_brands', to: 'reports#top_brands', as: :top_brands_admin_reports
    get 'reports/best_seller', to: 'reports#best_seller', as: :best_seller_admin_reports
    get 'reports/seller_details', to: 'reports#seller_details', as: :seller_details_admin_reports

    # 🔹 Configuraciones del sitio
    resource :site_configuration, only: [:show, :edit, :update] do
      post :mass_mail
      post :upload_slide
      delete :destroy_slide
      patch :reorder_slides
    end
    
    # Ventas
    resources :sales, only: [:index, :new, :create] do
      # Rutas para acciones globales o colecciones de ventas (GET /sales/...)
      collection do
        get :detalle_venta
        get :generate_pdf, as: :generar_comprobante
        get :generate_ticket, as: :generar_ticket
        get :search_by_code, as: :search_by_code
        get :search_clients, as: :search_clients
        get :movimientos_caja
        get :consultar_movimientos
      end

      # Rutas que pertenecen a una venta específica (GET /sales/:id/...)
      member do
        get :available_products
        get :detalle_movimiento
        get :descargar_comprobante
      end
    end

    resources :online_sales, only: [:index, :show] do
      member do
        patch :update_status
        patch :acknowledge
      end
    end

    resources :sale_reports, only: [:index] do
      collection do
        get :sales_data # Endpoint AJAX para procesar los filtros y devolver JSON
        get :export_excel
      end
    end
  end

  namespace :api do
    namespace :v1 do
      get 'storefront/landing', to: 'storefront#landing'
      resources :products, only: [:index, :show]
      resources :orders, only: [:create]
    end
  end

  # Health check y landing
  get "up", to: "rails/health#show", as: :rails_health_check
  get 'landing/index', to: 'landing#index', as: 'landing_index'
  
  # Cambiamos la ruta raíz para que haga un redirect permanente/temporal al login de admin
  root to: redirect('/landing/index')
end

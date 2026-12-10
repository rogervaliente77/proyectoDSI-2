class Admin::SiteConfigurationsController < Admin::ApplicationController
  layout 'dashboard'
  before_action :set_config

  def show
    # Crea los 3 pasos en la BD si aún no existen (evita IDs fantasma en el form)
    if @config.how_to_buy_steps.empty?
      [
        { step_number: "01", title: "Elige tus favoritos", description: "Navega el catálogo por tipo y agrégalos al carrito.", position: 0 },
        { step_number: "02", title: "Confirma tu pedido", description: "Te contactamos por WhatsApp para coordinar pago y entrega.", position: 1 },
        { step_number: "03", title: "Recibe y luce bonita", description: "Entregas en San Salvador y envíos a todo el país.", position: 2 }
      ].each { |step| @config.how_to_buy_steps.create(step) }
    end
  end

  def update
    updated_params = config_params
    updated_params.delete(:app_password_sender) if updated_params[:app_password_sender].blank?

    # Subida opcional del logo si se adjuntó un nuevo archivo
    if params[:site_configuration][:logo_file].present?
      Cloudinary::Uploader.destroy(@config.logo_public_id) if @config.logo_public_id.present?
      uploaded_logo = Cloudinary::Uploader.upload(params[:site_configuration][:logo_file], folder: "pretty_bows/brand")
      updated_params[:logo_url] = uploaded_logo['secure_url']
      updated_params[:logo_public_id] = uploaded_logo['public_id']
    end

    if @config.update(updated_params)
      redirect_to admin_site_configuration_path, notice: "Configuración de Pretty Bows SV actualizada correctamente."
    else
      flash.now[:alert] = "Error al actualizar la configuración."
      render :show, status: :unprocessable_entity
    end
  end

  def upload_slide
    if params[:slide_image].present? && HeaderSlide::SLOTS.include?(params[:slot])
      uploaded = Cloudinary::Uploader.upload(params[:slide_image], folder: "pretty_bows/hero_#{params[:slot]}")
      next_position = @config.header_slides.where(slot: params[:slot]).count

      @config.header_slides.create!(
        slot: params[:slot],
        image_url: uploaded['secure_url'],
        public_id: uploaded['public_id'],
        position: next_position,
        alt_text: params[:alt_text]
      )
      redirect_to admin_site_configuration_path, notice: "Foto agregada al slider correctamente."
    else
      redirect_to admin_site_configuration_path, alert: "Selecciona una imagen y una ubicación válida."
    end
  end

  def destroy_slide
    slide = @config.header_slides.find(params[:slide_id])
    Cloudinary::Uploader.destroy(slide.public_id) if slide.public_id.present?
    if slide.destroy
      redirect_to admin_site_configuration_path, notice: "Imagen eliminada correctamente."
    else
      redirect_to admin_site_configuration_path, alert: "No se pudo eliminar la imagen."
    end
  end

  def reorder_slides
    positions = params[:positions]
    if positions.present?
      positions.each_with_index do |id, index|
        @config.header_slides.find(id).update(position: index)
      end
      render json: { status: 'success' }, status: :ok
    else
      render json: { status: 'error' }, status: :bad_request
    end
  end

  private

  def set_config
    @config = SiteConfiguration.first_or_create
  end

  def config_params
    params.require(:site_configuration).permit(
      :session_timeout, :currency_symbol, :timezone,
      :email_sender, :app_password_sender,
      :company_name, :logo_url, :logo_public_id,
      :phone, :company_email, :city, :delivery_info,
      :wsp_number, :wsp_order_template, :fb_url, :inst_url, :tiktok_url,
      :hero_badge, :hero_title_part1, :hero_title_highlight, :hero_title_part2,
      :hero_description, :hero_primary_btn_text, :hero_secondary_btn_text,
      :categories_title_part1, :categories_title_highlight, :categories_description,
      :new_arrivals_title,
      :steps_title_part1, :steps_title_highlight,
      :newsletter_title_part1, :newsletter_title_highlight, :newsletter_description,
      :footer_tagline, :footer_services_list,
      :company_bank_account_name, :company_bank_account_type,
      :company_bank_account, :company_bank_account_holder,
      header_slides_attributes: [:id, :slot, :image_url, :public_id, :position, :alt_text, :_destroy],
      how_to_buy_steps_attributes: [:id, :step_number, :title, :description, :position, :_destroy]
    )
  end
end
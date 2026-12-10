# app/models/site_configuration.rb
class SiteConfiguration
  include Mongoid::Document
  include Mongoid::Timestamps

  embeds_many :header_slides, cascade_callbacks: true
  embeds_many :how_to_buy_steps, cascade_callbacks: true

  accepts_nested_attributes_for :header_slides, allow_destroy: true
  accepts_nested_attributes_for :how_to_buy_steps, allow_destroy: true

  # --- Ajustes del Sistema ---
  field :session_timeout, type: Integer, default: 60 # minutos
  field :currency_symbol, type: String, default: "$"
  field :timezone, type: String, default: "America/El_Salvador"

  # --- Correo SMTP ---
  field :email_sender, type: String
  field :app_password_sender, type: String

  # --- Identidad y Contacto (Pretty Bows SV) ---
  field :company_name, type: String, default: "Pretty Bows SV"
  field :logo_url, type: String
  field :logo_public_id, type: String
  field :phone, type: String
  field :company_email, type: String
  field :city, type: String, default: "San Salvador, El Salvador"
  field :delivery_info, type: String # Zonas y tiempos de entrega

  # --- Redes Sociales y WhatsApp ---
  field :wsp_number, type: String, default: "50300000000"
  field :wsp_order_template, type: String, default: '¡Hola Pretty Bows SV! Acabo de realizar el pedido #{{order_code}} desde la web.'
  field :fb_url, type: String
  field :inst_url, type: String
  field :tiktok_url, type: String

  # --- Sección Hero (Portada) ---
  field :hero_badge, type: String, default: "Nueva colección"
  field :hero_title_part1, type: String, default: "Un moño cambia"
  field :hero_title_highlight, type: String, default: "todo" # Sale en cursiva rosada <em>
  field :hero_title_part2, type: String, default: "el look."
  field :hero_description, type: String, default: "Accesorios para el cabello, corbatines y ropa con un toque coqueto. Diseños propios y pedidos personalizados."
  field :hero_primary_btn_text, type: String, default: "Comprar ahora"
  field :hero_secondary_btn_text, type: String, default: "Ver categorías"

  # --- Sección Catálogo por Tipo ---
  field :categories_title_part1, type: String, default: "Explora por"
  field :categories_title_highlight, type: String, default: "tipo"
  field :categories_description, type: String, default: "Todo lo que necesitas para el cabello, el uniforme y tu clóset."

  # --- Sección Novedades (Recién llegados) ---
  field :new_arrivals_title, type: String, default: "Recién llegados"

  # --- Sección Cómo Comprar ---
  field :steps_title_part1, type: String, default: "Comprar es"
  field :steps_title_highlight, type: String, default: "fácil"

  # --- Sección Newsletter ---
  field :newsletter_title_part1, type: String, default: "Entérate primero de lo"
  field :newsletter_title_highlight, type: String, default: "nuevo"
  field :newsletter_description, type: String, default: "Lanzamientos, promociones y colecciones de temporada."

  # --- Footer y Legales ---
  field :footer_tagline, type: String, default: "Moños • Colas • Scrunchies • Accesorios. Ropa y más."
  field :footer_services_list, type: String, default: "Costura y arreglos\nPedidos personalizados\nMayoreo\nEnvíos"

  # --- Cuenta Bancaria para Transferencias ---
  field :company_bank_account_name, type: String
  field :company_bank_account_type, type: String
  field :company_bank_account, type: String
  field :company_bank_account_holder, type: String

  def self.current_session_timeout
    (first&.session_timeout || 60).minutes
  end
end
class HeaderSlide
  include Mongoid::Document
  include Mongoid::Timestamps

  SLOTS = %w[tall top_right bottom_right].freeze

  field :slot, type: String, default: "tall" # 'tall' (izq), 'top_right' (arriba der), 'bottom_right' (abajo der)
  field :image_url, type: String
  field :public_id, type: String
  field :position, type: Integer, default: 0
  field :alt_text, type: String

  embedded_in :site_configuration

  validates :slot, inclusion: { in: SLOTS }
  before_destroy :destroy_cloudinary_image

  default_scope -> { order_by(position: :asc) }

  private

  def destroy_cloudinary_image
    return if public_id.blank?
    Cloudinary::Uploader.destroy(public_id)
  rescue StandardError => e
    Rails.logger.error("Error Cloudinary #{public_id}: #{e.message}")
  end
end
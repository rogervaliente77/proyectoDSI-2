module Api
  module V1
    class StorefrontController < ActionController::Base
      skip_before_action :verify_authenticity_token

      def landing
        config = SiteConfiguration.first_or_create
        categories = Category.main_categories.includes(:subcategories)

        # Ajusta según los campos de tu modelo Product
        new_products = Product.where(active: true).order_by(created_at: :desc).limit(8)

        render json: {
          site_config: format_site_config(config),
          hero_sliders: format_hero_sliders(config),
          categories: categories.map { |cat| format_category(cat) },
          new_arrivals: new_products.map { |prod| format_product(prod) },
          how_to_buy_steps: config.how_to_buy_steps.order_by(position: :asc).map do |step|
            {
              step_number: step.step_number,
              title: step.title,
              description: step.description
            }
          end
        }, status: :ok
      end

      private

      def format_site_config(config)
        {
          company_name: config.company_name,
          logo_url: config.logo_url,
          currency_symbol: config.currency_symbol,
          contact: {
            wsp_number: config.wsp_number,
            wsp_order_template: config.wsp_order_template,
            email: config.company_email,
            city: config.city,
            delivery_info: config.delivery_info
          },
          social: {
            instagram: config.inst_url,
            facebook: config.fb_url,
            tiktok: config.tiktok_url
          },
          hero: {
            badge: config.hero_badge,
            title_part1: config.hero_title_part1,
            title_highlight: config.hero_title_highlight,
            title_part2: config.hero_title_part2,
            description: config.hero_description,
            primary_btn_text: config.hero_primary_btn_text,
            secondary_btn_text: config.hero_secondary_btn_text
          },
          sections: {
            categories_title_part1: config.categories_title_part1,
            categories_title_highlight: config.categories_title_highlight,
            categories_description: config.categories_description,
            new_arrivals_title: config.new_arrivals_title,
            steps_title_part1: config.steps_title_part1,
            steps_title_highlight: config.steps_title_highlight,
            newsletter_title_part1: config.newsletter_title_part1,
            newsletter_title_highlight: config.newsletter_title_highlight,
            newsletter_description: config.newsletter_description
          },
          footer: {
            tagline: config.footer_tagline,
            services: config.footer_services_list.to_s.split(/\r?\n/).reject(&:blank?)
          },
          bank_account: {
            bank_name: config.company_bank_account_name,
            account_type: config.company_bank_account_type,
            account_holder: config.company_bank_account_holder,
            account_number: config.company_bank_account
          }
        }
      end

      def format_hero_sliders(config)
        slides = config.header_slides.to_a
        %w[tall top_right bottom_right].index_with do |slot_key|
          slides.select { |s| s.slot == slot_key }.map do |s|
            {
              id: s.id.to_s,
              image_url: s.image_url,
              alt_text: s.alt_text,
              position: s.position
            }
          end
        end
      end

      def format_category(cat)
        {
          id: cat.id.to_s,
          name: cat.name,
          description: cat.description,
          image_url: cat.image_url,
          is_featured: cat.respond_to?(:is_featured) ? cat.is_featured : false,
          show_in_navbar: cat.respond_to?(:show_in_navbar) ? cat.show_in_navbar : true,
          subcategories: cat.subcategories.map do |sub|
            {
              id: sub.id.to_s,
              name: sub.name,
              image_url: sub.image_url
            }
          end
        }
      end

      def format_product(prod)
        {
          id: prod.id.to_s,
          name: prod.name,
          meta: prod.try(:variant_meta) || prod.try(:description),
          price: prod.price.to_f,
          stock: prod.try(:stock).to_i,
          image_url: prod.try(:image_url),
          category: prod.category ? { id: prod.category.id.to_s, name: prod.category.name } : nil
        }
      end
    end
  end
end
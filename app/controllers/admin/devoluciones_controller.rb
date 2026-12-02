# app/controllers/admin/devoluciones_controller.rb
module Admin
  class DevolucionesController < ApplicationController
    before_action :set_devolucion, only: %i[edit update destroy autorizar_devolucion generate_pdf]
    before_action :check_pending_devoluciones
    layout 'dashboard'

    def index
      @devoluciones = Devolucion.all.order_by(created_at: :desc)

      if params[:start_date].present? && params[:end_date].present?
        start_date = DateTime.parse(params[:start_date]).beginning_of_day
        end_date   = DateTime.parse(params[:end_date]).end_of_day
        @devoluciones = @devoluciones.where(:fecha_devolucion.gte => start_date, :fecha_devolucion.lte => end_date)
      end
    end

    def generate_report
      start_date = params[:start_date].present? ? DateTime.parse(params[:start_date]).beginning_of_day : nil
      end_date   = params[:end_date].present? ? DateTime.parse(params[:end_date]).end_of_day : nil

      devoluciones = Devolucion.all
      devoluciones = devoluciones.where(:fecha_devolucion.gte => start_date, :fecha_devolucion.lte => end_date) if start_date && end_date

      pdf = DevolucionesReportPdf.new(devoluciones, start_date, end_date).generate

      send_data pdf,
                filename: "reporte_devoluciones_#{Time.now.strftime('%Y%m%d')}.pdf",
                type: "application/pdf",
                disposition: "inline"
    end

    def generate_pdf
      pdf = DevolucionPdf.new(@devolucion).generate

      send_data pdf,
                filename: "devolucion_#{@devolucion.id}.pdf",
                type: 'application/pdf',
                disposition: 'inline'
    end
    
    def new
      @devolucion = Devolucion.new
    end

    def create
      @devolucion = Devolucion.new(devolucion_params)
      @devolucion.fecha_devolucion ||= Time.current
      procesar_detalles_devolucion

      if @devolucion.save
        redirect_to admin_devoluciones_path, notice: "Devolución registrada exitosamente."
      else
        redirect_to admin_devoluciones_path, alert: "Error al registrar la devolución: #{@devolucion.errors.full_messages.join(', ')}"
      end
    end

    def edit
      @productos = []
      (@devolucion.sale_devolucion_detalle || []).each do |detalle|
        product = Product.find_by(id: detalle["product_id"])
        next unless product

        @productos << {
          product: product,
          cantidad: detalle["cantidad"].to_i,
          precio_unitario: detalle["precio_unitario"].to_f,
          descuento: detalle["descuento"].to_f,
          precio_con_descuento: detalle["precio_con_descuento"].to_f,
          condicion: detalle["condicion"] || "buen_estado"
        }
      end
    end

    def update
      if devolucion_params[:sale_devolucion_detalle]
        @devolucion.sale_devolucion_detalle = devolucion_params[:sale_devolucion_detalle]
        procesar_detalles_devolucion
      end

      if @devolucion.update(devolucion_params.except(:sale_devolucion_detalle))
        @devolucion.calcular_total
        @devolucion.save
        redirect_to admin_devoluciones_path, notice: "Devolución actualizada con éxito."
      else
        flash[:alert] = @devolucion.errors.full_messages.join(", ")
        render :edit, status: :unprocessable_entity
      end
    end

    def destroy
      if @devolucion.destroy
        redirect_to admin_devoluciones_path, notice: "Devolución eliminada exitosamente", status: :see_other
      else
        redirect_to admin_devoluciones_path, alert: "No se pudo eliminar la devolución", status: :unprocessable_entity
      end
    end

    # Autorizar devolución: ajusta inventarios (normal vs defectuoso) y crea kardex
    # Autorizar devolución: ajusta inventarios (normal vs defectuoso), crea kardex y registra movimiento de caja
    def autorizar_devolucion
      if !@devolucion.is_authorized
        @devolucion.sale_devolucion_detalle.each do |detalle|
          qty = detalle["cantidad"].to_i
          next if qty <= 0

          product = Product.find_by(id: detalle["product_id"])
          next unless product

          condicion = detalle["condicion"] || "buen_estado"
          precio_unitario = detalle["precio_con_descuento"].to_f

          # 1. Crear registro de ReturnedProduct
          ReturnedProduct.create!(
            product: product,
            sale: @devolucion.sale,
            devolucion: @devolucion,
            quantity: qty,
            unit_price: precio_unitario,
            discount: detalle["descuento"].to_f,
            condicion: condicion,
            returned_at: Time.current
          )

          # 2. Stock en inventario de devueltos (ReturnedProduct) para este producto y condición
          total_devuelto_actual = ReturnedProduct.where(product_id: product.id, condicion: condicion).sum(:quantity).to_i
          devuelto_stock_before = [total_devuelto_actual - qty, 0].max
          devuelto_current_stock = total_devuelto_actual

          # 3. Mantener el stock vendible sin inflar con devoluciones (o ajusta según tu regla)
          product.skip_history_callbacks = true
          product.defective_quantity = product.defective_quantity.to_i + qty if condicion == "defectuoso"
          product.save!

          # 4. Registrar en el Kardex (ProductHistory) con respecto al inventario de devueltos
          concepto = "Ingreso a inventario de devueltos (#{condicion == 'defectuoso' ? 'Producto Defectuoso' : 'Buen Estado'}) - Orden #{@devolucion.sale&.code}"

          ProductHistory.create!(
            product_id: product.id,
            name: product.name,
            description: product.description,
            code: product.code,
            quantity: qty,
            price: precio_unitario,
            discount: detalle["descuento"].to_f,
            cash_in: 0,
            sale_id: @devolucion.sale_id,
            movement_type: "1", # 1 = Ingreso
            concepto: concepto,
            stock_before: devuelto_stock_before,
            current_stock: devuelto_current_stock,
            user_id: current_user.id
          )
        end

        # 4. Registrar en los logs de la venta
        sale = @devolucion.sale
        if sale.present?
          comment = "Devolución #{@devolucion.tipo_devolucion.capitalize} Autorizada por $#{'%.2f' % @devolucion.total_a_devolver}"
          sale.update_status_with_log(sale.status, current_user.id, comment, sale.payment_status)
        end

        # 5. Marcar como autorizada y guardar antes de registrar el movimiento de caja
        @devolucion.is_authorized = true
        @devolucion.authorized_at = Time.current
        @devolucion.save!

        registrar_movimiento_caja_devolucion(@devolucion)

        notice_msg = "Devolución autorizada correctamente. Inventario, Kardex y movimiento de caja actualizados."
      else
        @devolucion.is_authorized = false
        @devolucion.authorized_at = nil
        @devolucion.save!

        notice_msg = "Devolución marcada como no autorizada."
      end

      redirect_to admin_devoluciones_path, notice: notice_msg, status: :see_other
    end

    def api_sale_details
      sale = Sale.find(params[:sale_id])
      if sale
        render json: {
          client_name: sale.client_name || 'Público General',
          products: sale.product_sales.map { |ps|
            {
              product_id: ps.product_id.to_s,
              name: ps.product&.name || 'Producto',
              max_quantity: ps.quantity,
              unit_price: ps.unit_price.to_f,
              discount: ps.discount.to_f,
              discount_porcentage: ps.discount_porcentage.to_f,
              subtotal: ps.subtotal.to_f
            }
          }
        }
      else
        render json: { error: "Venta no encontrada" }, status: :not_found
      end
    rescue Mongoid::Errors::DocumentNotFound
      render json: { error: "Venta no encontrada" }, status: :not_found
    end

    # Endpoint AJAX para obtener ventas frescas sin devoluciones al abrir el modal
    def api_available_sales
      sale_ids_con_dev = Devolucion.pluck(:sale_id)
      ventas = Sale.where(:id.nin => sale_ids_con_dev).order_by(created_at: :desc).limit(50)

      render json: ventas.map { |s|
        {
          id: s.id.to_s,
          code: s.code,
          client_name: s.client_name || 'Público General',
          created_at: s.created_at.strftime('%d/%m/%Y %H:%M')
        }
      }
    end

    private

    def set_devolucion
      @devolucion = Devolucion.find(params[:id])
    rescue Mongoid::Errors::DocumentNotFound
      redirect_to admin_devoluciones_path, alert: "Devolución no encontrada"
    end

    def procesar_detalles_devolucion
      sale_product_sales = if @devolucion.sale.present?
                             @devolucion.sale.product_sales.to_a
                           elsif @devolucion.sale_id.present?
                             ProductSale.where(sale_id: @devolucion.sale_id).to_a
                           else
                             []
                           end

      ps_by_product_id = sale_product_sales.index_by { |ps| ps.product_id.to_s }

      detalles = (@devolucion.sale_devolucion_detalle || []).map do |detalle|
        p_id = detalle["product_id"].to_s
        product = Product.find_by(id: p_id)
        next unless product

        qty = detalle["cantidad"].to_i
        next if qty <= 0

        ps = ps_by_product_id[p_id]

        if ps
          precio = (ps.unit_price || product.price || 0).to_f
          ps_qty = (ps.quantity || 0).to_f

          # Si existe subtotal en ProductSale y cantidad > 0, el precio neto unitario cobrado es subtotal / quantity
          if ps.respond_to?(:subtotal) && !ps.subtotal.nil? && ps_qty > 0
            precio_desc = (ps.subtotal.to_f / ps_qty).round(2)
            desc = (precio - precio_desc).round(2)
          elsif ps.respond_to?(:discount_porcentage) && ps.discount_porcentage.to_f > 0
            desc = ps.discount_porcentage.to_f
            precio_desc = (precio * (1 - desc / 100.0)).round(2)
          else
            desc = (ps.respond_to?(:discount) ? ps.discount.to_f : 0.0)
            precio_desc = (precio - desc).round(2)
          end
        else
          precio = product.price.to_f
          desc = product.discount.to_f
          precio_desc = (precio * (1 - desc / 100.0)).round(2)
        end

        {
          "product_id" => product.id.to_s,
          "cantidad" => qty,
          "precio_unitario" => precio,
          "descuento" => desc,
          "precio_con_descuento" => precio_desc,
          "condicion" => detalle["condicion"].presence || "buen_estado"
        }
      end.compact

      @devolucion.sale_devolucion_detalle = detalles
      @devolucion.calcular_total
    end

    def devolucion_params
      params.require(:devolucion).permit(
        :client_id,
        :client_name,
        :fecha_devolucion,
        :comments_devolucion,
        :caja_id,
        :cajero_id,
        :sale_id,
        sale_devolucion_detalle: [:product_id, :cantidad, :condicion]
      )
    end

    def registrar_movimiento_caja_devolucion(devolucion)
      return if HeadMovimientoCaja.where(origen_tipo: 'Devolucion', origen_id: devolucion.id).exists?

      sale = devolucion.sale
      monto = (devolucion.total_a_devolver || 0.0).to_f
      condicion = sale&.condicion_tributaria.presence || sale&.tipo_impuesto.presence || 'gravado'

      cliente_db = if devolucion.respond_to?(:client) && devolucion.client_id.present?
                     devolucion.client
                   elsif sale&.respond_to?(:client) && sale.client_id.present?
                     sale.client
                   end

      comprobante_ref = sale&.code.present? ? "DEV-#{sale.code}" : "DEV-#{devolucion.id.to_s.last(6).upcase}"

      head = HeadMovimientoCaja.new(
        comprobante_codigo: comprobante_ref,
        origen_tipo: 'Devolucion',
        origen_id: devolucion.id,
        fecha: devolucion.authorized_at || devolucion.fecha_devolucion || Time.current,
        sucursal_id: devolucion.try(:sucursal_id) || sale&.sucursal_id,
        caja_id: devolucion.try(:caja_id) || sale&.caja_id,
        cajero_id: devolucion.try(:cajero_id) || sale&.cajero_id,
        tipo_documento_dte_id: sale&.tipo_documento_dte_id,
        user_id: current_user&.id || sale&.user_id,
        sale_id: devolucion.sale_id,
        monto_total: monto,
        client_id: cliente_db&.id || devolucion.try(:client_id) || sale&.try(:client_id),
        client_name: devolucion.client_name.presence || sale&.client_name || cliente_db&.try(:name),
        tipo_documento_cliente: cliente_db&.try(:tipo_documento_id),
        num_documento_cliente: cliente_db&.try(:num_documento),
        nrc_cliente: cliente_db&.try(:nrc),
        email_cliente: cliente_db&.try(:email),
        telefono_cliente: cliente_db&.try(:telefono),
        direccion_cliente: cliente_db&.try(:direccion)
      )

      case condicion
      when 'exento'
        head.total_exento = monto
      when 'no_sujeta'
        head.total_no_sujeta = monto
      else
        head.total_gravado = monto
      end

      head.save!

      (devolucion.sale_devolucion_detalle || []).each do |detalle|
        h_det = detalle.respond_to?(:to_h) ? detalle.to_h : detalle
        p_id = h_det['product_id'] || h_det[:product_id]
        next if p_id.blank?

        product = Product.find_by(id: p_id)
        qty = (h_det['cantidad'] || h_det[:cantidad] || 0).to_f
        next if qty <= 0

        precio_unit = (h_det['precio_unitario'] || h_det[:precio_unitario] || product&.price || 0).to_f
        desc_val = (h_det['descuento'] || h_det[:descuento] || 0).to_f
        precio_con_desc = h_det['precio_con_descuento'] || h_det[:precio_con_descuento]

        subtotal_det = if !precio_con_desc.nil?
                         (precio_con_desc.to_f * qty).round(2)
                       else
                         ((precio_unit - desc_val) * qty).round(2)
                       end

        tipo_item = product.respond_to?(:tipo_producto) && product.tipo_producto == 'servicio' ? 'servicio' : 'producto'

        DetMovimientoCaja.create!(
          head_movimiento_caja_id: head.id,
          product_id: product&.id || p_id,
          item_nombre: product&.name || 'Producto',
          tipo_item: tipo_item,
          cantidad: qty,
          precio_unitario: precio_unit,
          descuento: desc_val,
          condicion_tributaria: condicion,
          subtotal: subtotal_det
        )
      end
    end

    def check_pending_devoluciones
      if current_user && current_user.role && ["admin", "super_admin"].include?(current_user.role.name)
        @pending_devoluciones_count = Devolucion.where(is_authorized: false).count
      else
        @pending_devoluciones_count = 0
      end
    end
  end
end
class HowToBuyStep
  include Mongoid::Document
  embedded_in :site_configuration

  field :step_number, type: String # "01", "02", "03"
  field :title, type: String
  field :description, type: String
  field :position, type: Integer, default: 0
end
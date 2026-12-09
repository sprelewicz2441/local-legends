module Api
  module V1
    module Admin
      class MetaController < BaseController
        def show
          render json: {
            cities: City.order(:name).map { { slug: _1.slug, name: _1.name } },
            topics: Topic.order(:id).map { _1.slice(:slug, :name, :icon, :category_group) },
            generation_enabled: ENV["ANTHROPIC_API_KEY"].present? || ENV["ANTHROPIC_AUTH_TOKEN"].present?,
            model: Questions::Generator::MODEL
          }
        end
      end
    end
  end
end

module Api
  module V1
    class CitiesController < ApplicationController
      def show
        city = City.active.find_by!(slug: params[:slug])
        render json: { slug: city.slug, name: city.name, theme: city.theme,
                       topics: Topic.order(:id).map { |t| t.slice(:slug, :name, :icon, :category_group) } }
      end
    end
  end
end

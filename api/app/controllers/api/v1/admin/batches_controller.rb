module Api
  module V1
    module Admin
      class BatchesController < BaseController
        STALE_AFTER = 15.minutes

        def index
          GenerationBatch.where(status: "running").where(created_at: ...STALE_AFTER.ago)
                         .update_all(status: "failed", error: "Interrupted (server restarted or timed out)")
          render json: { batches: GenerationBatch.includes(:city).order(id: :desc).limit(30).map { batch_json(_1) } }
        end

        def show = render(json: batch_json(GenerationBatch.find(params[:id])))

        def create
          unless ENV["ANTHROPIC_API_KEY"].present? || ENV["ANTHROPIC_AUTH_TOKEN"].present?
            return render json: { error: "missing_api_key", message: "ANTHROPIC_API_KEY is not set on the server" }, status: :unprocessable_content
          end
          city = City.find_by!(slug: params[:city_slug])
          batch = Questions::BatchRunner.start!(city: city, topic_slugs: Array(params[:topic_slugs]), count: params[:count].presence || 20,
                                                difficulty: params[:difficulty].presence_in(%w[1 2 3]))
          render json: batch_json(batch), status: :created
        rescue ArgumentError => e
          render json: { error: "invalid", message: e.message }, status: :unprocessable_content
        end

        private

        def batch_json(b)
          { id: b.id, city_slug: b.city.slug, topic_slugs: b.topic_slugs, requested_count: b.requested_count, difficulty: b.difficulty,
            model: b.model, status: b.status, error: b.error, created_count: b.created_count, skipped_count: b.skipped_count,
            notes: b.notes, draft_count: b.questions.where(status: "draft").count, created_at: b.created_at }
        end
      end
    end
  end
end

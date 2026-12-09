module Api
  module V1
    module Admin
      # Admin API: every endpoint needs `Authorization: Bearer <token>` from POST /admin/session.
      class BaseController < ApplicationController
        before_action :authenticate_admin!

        private

        def authenticate_admin!
          token = request.authorization.to_s.delete_prefix("Bearer ").strip
          @admin = token.present? ? AdminUser.find_by_token_for(:api, token) : nil
          render json: { error: "unauthorized", message: "Please sign in" }, status: :unauthorized unless @admin
        end

        def question_json(q)
          { id: q.id, city_slug: q.city.slug, prompt: q.prompt, correct_answer: q.correct_answer, wrong_answers: q.wrong_answers,
            explanation: q.explanation, source_url: q.source_url, source_verified: q.source_verified, status: q.status,
            difficulty: q.difficulty, generated_by: q.generated_by, batch_id: q.batch_id, topics: q.topics.map(&:slug),
            times_served: q.times_served, percent_correct: q.percent_correct, avg_answer_ms: q.avg_answer_ms, flags: q.flags,
            reviewed_at: q.reviewed_at, created_at: q.created_at }
        end
      end
    end
  end
end

module Api
  module V1
    module Admin
      class QuestionsController < BaseController
        PER_PAGE = 50
        SORTS = {
          "newest" => { id: :desc }, "oldest" => { id: :asc },
          "pct_asc" => Arel.sql("(times_correct::float / NULLIF(times_served, 0)) ASC NULLS LAST"),
          "pct_desc" => Arel.sql("(times_correct::float / NULLIF(times_served, 0)) DESC NULLS LAST"),
          "served" => { times_served: :desc }
        }.freeze

        # Mirrors Question#flags in SQL so filtering and pagination agree.
        FLAGGED_SQL = <<~SQL.squish.freeze
          times_served >= ? AND (
            times_correct * 1.0 / times_served < 0.25 OR times_correct * 1.0 / times_served > 0.95 OR
            (difficulty = 3 AND times_correct * 1.0 / times_served > 0.85) OR
            (difficulty = 1 AND times_correct * 1.0 / times_served < 0.5))
        SQL

        def index
          scope = Question.includes(:topics, :city)
          scope = scope.where(status: params[:status]) if Question::STATUSES.include?(params[:status])
          scope = scope.where(city: City.find_by(slug: params[:city])) if params[:city].present?
          scope = scope.with_any_topic(Topic.where(slug: params[:topic])) if params[:topic].present?
          scope = scope.where(batch_id: params[:batch_id]) if params[:batch_id].present?
          scope = scope.where(difficulty: params[:difficulty]) if params[:difficulty].present?
          scope = scope.where("prompt ILIKE ?", "%#{Question.sanitize_sql_like(params[:q])}%") if params[:q].present?
          scope = scope.where(FLAGGED_SQL, Question::FLAG_MIN_SERVED) if params[:flagged] == "1"
          total = scope.count
          page = [params[:page].to_i, 1].max
          rows = scope.order(SORTS.fetch(params[:sort], SORTS["newest"])).offset((page - 1) * PER_PAGE).limit(PER_PAGE).to_a
          render json: { questions: rows.map { question_json(_1) }, total: total, page: page, per_page: PER_PAGE,
                         counts: Question.group(:status).count }
        end

        def show = render(json: question_json(find_question))

        def update
          q = find_question
          q.assign_attributes(update_params)
          q.source_verified = false if q.source_url_changed?
          q.topics = Topic.where(slug: params[:topic_slugs]) if params.key?(:topic_slugs)
          save_and_render(q)
        end

        def approve = transition("approved")
        def reject = transition("rejected")
        def reset = transition("draft")

        private

        def find_question = Question.includes(:topics, :city).find(params[:id])

        def update_params
          p = params.permit(:prompt, :correct_answer, :explanation, :source_url, :difficulty, wrong_answers: [])
          p[:source_url] = nil if p.key?(:source_url) && p[:source_url].blank?
          p
        end

        def transition(status)
          q = find_question
          q.status = status
          q.reviewed_at = status == "draft" ? nil : Time.current
          save_and_render(q)
        end

        def save_and_render(q)
          if q.save
            render json: question_json(q)
          else
            render json: { error: "invalid", message: q.errors.full_messages.to_sentence }, status: :unprocessable_content
          end
        end
      end
    end
  end
end

# Shapes a Challenge for one viewer. Before a round is settled you never see the other player's score or answers.
module ChallengePresenter
  module_function

  def full(challenge, viewer)
    c = challenge
    participant = c.participant?(viewer)
    base = {
      token: c.token, status: c.status, city_slug: c.city.slug, format: c.format, rounds_total: c.rounds_total,
      questions_per_round: c.questions_per_round, difficulty: c.difficulty, topic_slugs: c.topic_slugs, turn_hours: c.turn_hours,
      time_limit_seconds: c.time_limit_seconds, wins_needed: c.wins_needed, creator: person(c.creator), opponent: c.opponent && person(c.opponent),
      winner: c.winner && person(c.winner), created_at: c.created_at, finished_at: c.finished_at,
      you: role(c, viewer), can_accept: can_accept?(c, viewer), invited_you: !!(viewer && c.invited_user_id == viewer.id)
    }
    return base unless participant
    me = viewer
    them = c.other_player(me)
    base.merge(
      your_wins: c.wins_for(me), their_wins: them ? c.wins_for(them) : 0,
      invited_email: c.creator_id == me.id && c.invited_user_id.nil? ? c.invited_email : nil,
      invited_name: c.creator_id == me.id ? c.invited_user&.display_name : nil,
      can_nudge: c.status == "active" && (c.last_nudged_at.nil? || c.last_nudged_at < Challenge::NUDGE_EVERY.ago),
      my_turn: my_turn?(c, me), rounds: rounds(c, me, them)
    )
  end

  def summary(challenge, viewer)
    full(challenge, viewer).slice(:token, :status, :city_slug, :format, :time_limit_seconds, :rounds_total, :questions_per_round,
                                  :creator, :opponent, :winner, :you, :your_wins, :their_wins, :my_turn, :invited_you, :invited_name,
                                  :created_at, :finished_at)
  end

  def person(u) = { id: u.id, name: u.display_name }
  def role(c, viewer) = viewer.nil? ? nil : (c.creator_id == viewer.id ? "creator" : (c.opponent_id == viewer.id ? "opponent" : nil))
  def can_accept?(c, viewer)
    c.status == "open" && viewer.present? && viewer.id != c.creator_id && (c.invited_user_id.nil? || c.invited_user_id == viewer.id)
  end

  def my_turn?(c, me)
    return false unless %w[open active].include?(c.status)
    return false if c.status == "open" && c.opponent_id.nil? && c.creator_id != me.id
    round = c.rounds.find { _1.status == "open" } or return false
    !round.runs.any? { _1.user_id == me.id && _1.finished? }
  end

  def rounds(c, me, them)
    c.rounds.includes(:runs).map do |r|
      mine = r.runs.find { _1.user_id == me.id }
      theirs = them && r.runs.find { _1.user_id == them.id }
      done = r.status == "done"
      { number: r.number, status: r.status, deadline_at: r.deadline_at, winner_id: r.winner_id,
        you_done: !!mine&.finished?, you_started: !mine.nil?, they_done: !!theirs&.finished?,
        your_score: mine&.score, their_score: done ? theirs&.score : nil, your_correct: mine&.finished? ? mine.correct_count : nil,
        their_correct: done ? theirs&.correct_count : nil, total: r.question_ids.size }
    end
  end
end

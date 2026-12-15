# An asynchronous head-to-head match, Words-with-Friends style: both players answer the same questions on their own
# time, round by round. Best-of-N rounds (first to a majority wins), with a tiebreak round if it ends level.
class Challenge < ApplicationRecord
  STATUSES = %w[open active finished cancelled expired].freeze
  FORMATS = %w[rounds timed].freeze
  ROUND_CHOICES = [1, 3, 5].freeze
  QUESTION_CHOICES = (3..15)
  OPEN_EXPIRY = 7.days
  NUDGE_EVERY = 6.hours
  MAX_TIEBREAKS = 2

  belongs_to :city
  belongs_to :creator, class_name: "User"
  belongs_to :opponent, class_name: "User", optional: true
  belongs_to :winner, class_name: "User", optional: true
  belongs_to :invited_user, class_name: "User", optional: true
  has_many :rounds, -> { order(:number) }, class_name: "ChallengeRound", dependent: :destroy

  has_secure_token :token
  validates :status, inclusion: { in: STATUSES }
  validates :rounds_total, inclusion: { in: ROUND_CHOICES }
  validates :format, inclusion: { in: FORMATS }
  validates :questions_per_round, inclusion: { in: QUESTION_CHOICES }, unless: :timed?
  validates :time_limit_seconds, inclusion: { in: Run::TIME_CHOICES }, if: :timed?

  scope :open_or_active, -> { where(status: %w[open active]) }

  # `params`: rounds_total, questions_per_round, difficulty, topic_slugs, format ("rounds"|"timed"), time_limit_seconds,
  # and either friend_id (someone in the creator's friends) or invite_email.
  def self.build_for(creator:, city:, params:, visitor: {})
    topics = Array(params[:topic_slugs]).map(&:to_s) & Topic.pluck(:slug)
    difficulty = Game::Room::DIFFICULTY_LEVELS.key?(params[:difficulty].to_s) ? params[:difficulty].to_s : "mixed"
    friend = nil
    if params[:friend_id].present?
      friend = creator.friends.find_by(id: params[:friend_id]) or raise Game::Error.new(:not_friend, "That person isn't in your friends list")
    end
    timed = params[:format].to_s == "timed"
    new(creator: creator, city: city, topic_slugs: topics, difficulty: difficulty, creator_visitor: visitor.to_h,
        format: timed ? "timed" : "rounds", time_limit_seconds: timed ? params[:time_limit_seconds].to_i : nil,
        rounds_total: params[:rounds_total].to_i.nonzero? || 3, questions_per_round: params[:questions_per_round].to_i.nonzero? || 5,
        invited_user: friend, invited_email: friend ? friend.email : params[:invite_email].to_s.strip.downcase.presence)
  end

  # Saves the match and deals round 1 (the creator can start playing immediately).
  def open!
    transaction do
      save!
      deal_round!(1)
    end
    Metrics::RunRecorder.challenge_created(self)
    ChallengeMailer.invite(self).deliver_later if invited_email
    self
  end

  def participant?(user) = user && (creator_id == user.id || opponent_id == user.id)
  def other_player(user) = user.id == creator_id ? opponent : creator
  def wins_needed = rounds_total / 2 + 1
  def timed? = format == "timed"
  def pool_size = timed? ? Run::TIMED_POOL : questions_per_round
  def settings
    base = { "topic_slugs" => topic_slugs, "difficulty" => difficulty, "count" => pool_size }
    timed? ? base.merge("format" => "timed", "time_limit_s" => time_limit_seconds) : base
  end
  def wins_for(user) = user.id == creator_id ? creator_wins : opponent_wins
  def current_round = rounds.where(status: "open").order(:number).first || rounds.last

  def accept!(user, visitor: {}, now: Time.current)
    with_lock do
      sync!(now: now)
      raise Game::Error.new(:own_challenge, "You can't accept your own challenge") if user.id == creator_id
      raise Game::Error.new(:not_invited, "This challenge was sent to someone else") if invited_user_id && invited_user_id != user.id
      raise Game::Error.new(:already_taken, "Someone already accepted this challenge") if opponent_id && opponent_id != user.id
      raise Game::Error.new(:not_open, "This challenge is no longer open") unless status == "open" || opponent_id == user.id
      return self if opponent_id == user.id
      update!(opponent: user, status: "active", accepted_at: now, opponent_visitor: visitor.to_h)
      rounds.each { _1.update!(deadline_at: now + turn_hours.hours) }
    end
    Friendship.link!(creator, opponent) # playing together makes you friends
    Metrics::RunRecorder.challenge_accepted(self)
    ChallengeMailer.accepted(self).deliver_later
    self
  end

  def cancel!(user)
    raise Game::Error.new(:not_allowed, "Only the creator can cancel") unless user.id == creator_id
    raise Game::Error.new(:not_open, "Only a challenge that hasn't been accepted can be cancelled") unless status == "open"
    update!(status: "cancelled")
  end

  # The player's run for a round (starting it the first time).
  def start_turn!(user, round_number, visitor: {}, now: Time.current)
    raise Game::Error.new(:not_allowed, "You are not in this challenge") unless participant?(user)
    with_lock do
      sync!(now: now)
      raise Game::Error.new(:waiting_for_opponent, "Waiting for a friend to accept") if status == "open" && user.id != creator_id
      raise Game::Error.new(:not_active, "This challenge is over") unless %w[open active].include?(status)
      round = rounds.find_by(number: round_number) or raise Game::Error.new(:no_such_round, "No such round")
      raise Game::Error.new(:round_closed, "That round is over") unless round.status == "open"
      run = round.runs.find_by(user: user)
      run || Run.begin!(city: city, kind: "challenge", settings: settings, user: user, challenge_round: round,
                        question_ids: round.question_ids, visitor: visitor, now: now)
    end
  end

  # Applies missed deadlines (forfeits) and expires stale open challenges. Safe to call on any read.
  def sync!(now: Time.current)
    if status == "open" && created_at < now - OPEN_EXPIRY
      update!(status: "expired")
    elsif status == "active"
      settle_timed_runs!(now)
      overdue = rounds.where(status: "open").where("deadline_at < ?", now).to_a
      overdue.each { |r| r.resolve!(now: now, forfeit: true) }
      reload if overdue.any? # rounds changed this record's win tally and status behind our back
    end
    self
  end

  # A timed run whose clock has run out is over even if its player never came back to the page, so finish it now
  # (that settles the round) rather than leaving the other player waiting on someone who can't play any more.
  def settle_timed_runs!(now)
    stale = Run.where(challenge_round_id: rounds.select(:id), phase: "question").where("ends_at < ?", now - (Run::GRACE_MS / 1000.0).seconds).to_a
    stale.each { |run| run.with_lock { run.sync!(now: now) } }
    reload if stale.any?
  end

  def nudge!(user, now: Time.current)
    raise Game::Error.new(:not_allowed, "You are not in this challenge") unless participant?(user)
    other = other_player(user)
    raise Game::Error.new(:not_active, "Nobody to nudge yet") unless status == "active" && other
    raise Game::Error.new(:too_soon, "You already nudged them recently") if last_nudged_at && last_nudged_at > now - NUDGE_EVERY
    update!(last_nudged_at: now)
    ChallengeMailer.nudge(self, user, other).deliver_later
  end

  # Called by a round once it has a result.
  def round_resolved!(round, now:)
    if round.winner_id
      round.winner_id == creator_id ? increment!(:creator_wins) : increment!(:opponent_wins)
    end
    played = rounds.where(status: "done").count
    leader = if creator_wins > opponent_wins then creator elsif opponent_wins > creator_wins then opponent end
    if [creator_wins, opponent_wins].max >= wins_needed
      finish!(leader, now)
    elsif played < rounds_total
      deal_round!(played + 1, now: now)
    elsif leader.nil? && played < rounds_total + MAX_TIEBREAKS
      deal_round!(played + 1, now: now) # level after the planned rounds: tiebreak
    else
      finish!(leader, now)
    end
  end

  def deal_round!(number, now: nil)
    used = rounds.flat_map(&:question_ids)
    ids = Run.draw_questions(city, settings, exclude: used)
    ids = Run.draw_questions(city, settings) if ids.size < [ pool_size, 20 ].min # ran out of fresh ones: allow repeats
    raise Game::Error.new(:no_questions, "No approved questions match those settings") if ids.empty?
    deadline = opponent_id ? (now || Time.current) + turn_hours.hours : nil
    rounds.create!(number: number, question_ids: ids, deadline_at: deadline)
  end

  private

  def finish!(leader, now)
    update!(status: "finished", winner: leader, finished_at: now)
    Metrics::RunRecorder.challenge_finished(self)
    ChallengeMailer.match_over(self).deliver_later
  end
end

class ChallengeRound < ApplicationRecord
  belongs_to :challenge
  belongs_to :winner, class_name: "User", optional: true
  has_many :runs, dependent: :destroy

  # A player finished their questions. Settle the round if both have, otherwise tell the other player it's their turn.
  def run_finished!(run, now: Time.current)
    challenge.with_lock do
      reload
      next unless status == "open"
      if runs.finished.count >= 2
        resolve!(now: now)
      else
        other = challenge.other_player(run.user)
        ChallengeMailer.your_turn(challenge, self, other, run.user).deliver_later if other
      end
    end
  end

  # Decides the round. With `forfeit`, a player who hasn't finished by the deadline loses it.
  def resolve!(now: Time.current, forfeit: false)
    challenge.with_lock do
      reload
      next unless status == "open"
      finished = runs.finished.includes(:user).index_by(&:user_id)
      players = [challenge.creator, challenge.opponent].compact
      mine = finished[challenge.creator_id]
      theirs = finished[challenge.opponent_id]
      winner = if mine && theirs
                 pick_winner(mine, theirs)
               elsif forfeit && (mine || theirs)
                 (mine || theirs).user
               end
      next if !forfeit && players.size == 2 && !(mine && theirs) # still waiting on somebody
      update!(status: "done", winner: winner, resolved_at: now)
      challenge.round_resolved!(self, now: now)
      ChallengeMailer.round_result(challenge, self).deliver_later unless challenge.status == "finished"
    end
  end

  def scores = runs.finished.pluck(:user_id, :score).to_h

  private

  # Higher score wins; a tie goes to whoever answered faster overall; still level is a drawn round.
  def pick_winner(a, b)
    order = [a.score, -a.total_ms] <=> [b.score, -b.total_ms]
    return a.user if order == 1
    return b.user if order == -1
    nil
  end
end

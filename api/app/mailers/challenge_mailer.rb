class ChallengeMailer < ApplicationMailer
  # To the friend someone invited by email.
  def invite(challenge)
    @challenge = challenge
    @link = link(challenge)
    mail(to: challenge.invited_email, subject: "#{challenge.creator.display_name} challenged you to Local Legends")
  end

  def accepted(challenge)
    @challenge = challenge
    @link = link(challenge)
    mail(to: challenge.creator.email, subject: "#{challenge.opponent.display_name} accepted your challenge")
  end

  # The other player just finished their turn in a round you haven't played yet.
  def your_turn(challenge, round, to, from)
    @challenge, @round, @from = challenge, round, from
    @link = link(challenge)
    mail(to: to.email, subject: "Your turn: #{from.display_name} played round #{round.number}")
  end

  def round_result(challenge, round)
    @challenge, @round = challenge, round
    @scores = round.scores
    @link = link(challenge)
    mail(to: [challenge.creator.email, challenge.opponent.email], subject: "Round #{round.number} is done. Round #{round.number + 1} is ready")
  end

  def match_over(challenge)
    @challenge = challenge
    @link = link(challenge)
    mail(to: [challenge.creator.email, challenge.opponent.email],
         subject: challenge.winner ? "#{challenge.winner.display_name} won the match" : "The match ended level")
  end

  def nudge(challenge, from, to)
    @challenge, @from = challenge, from
    @link = link(challenge)
    mail(to: to.email, subject: "#{from.display_name} is waiting for your turn")
  end

  private

  def link(challenge) = "#{app_url}/#{challenge.city.slug}/c/#{challenge.token}"
end

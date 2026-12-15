module PlayerHelpers
  def make_user(email = "ann@example.com", name: nil)
    User.create!(email: email, display_name: name || email.split("@").first.capitalize)
  end

  def auth(user) = { "Authorization" => "Bearer #{user.generate_token_for(:session)}" }

  # Plays a whole run through the API: answers every question right or wrong, with the given "thinking time".
  def play_run(run_json, headers, correct: true, think: 2.seconds)
    run = run_json
    token = { "X-Run-Token" => run["token"] }
    loop do
      break if run["phase"] == "finished"
      q = Question.find_by!(prompt: run["prompt"])
      choice = correct ? q.correct_answer : q.wrong_answers.first
      travel(think)
      post "/api/v1/runs/#{run['id']}/answer", params: { choice: choice }, headers: token, as: :json
      run = response.parsed_body
      post "/api/v1/runs/#{run['id']}/next", headers: token, as: :json
      run = response.parsed_body
    end
    run
  end
end
RSpec.configure { |c| c.include PlayerHelpers }

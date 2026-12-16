module Game
  # One background thread per active room: ticks the state machine and drives dev bots.
  # Single-process by design (one Render web instance). If the process restarts, the
  # thread is revived the next time anyone connects to the room (see PartyChannel).
  class Runner
    TICK = 0.15
    @threads = {}
    @mutex = Mutex.new

    def self.ensure_running(code)
      return unless Rails.configuration.x.game_runner_autostart
      @mutex.synchronize do
        return if @threads[code]&.alive?
        @threads[code] = Thread.new { new(code).run }
      end
    end

    def initialize(code)
      @code = code
      @bot_index = -1
    end

    def run
      loop do
        sleep TICK
        finished = false
        Rails.application.executor.wrap do
          room = Room.find(@code)
          room.advance!
          s = room.state
          schedule_bots(room, s) if s["phase"] == "question" && s["index"] != @bot_index
          finished = s["phase"] == "final"
        end
        break if finished
      rescue Error => e
        break if e.code == :room_not_found
      rescue StandardError => e
        Rails.logger.error("[Game::Runner #{@code}] #{e.class}: #{e.message}")
      end
    end

    private

    def schedule_bots(room, s)
      @bot_index = s["index"]
      q = s["questions"][s["index"]]
      limit_s = (s["deadline_at"] - s["question_started_at"]) / 1000.0
      s["players"].each_value.select { _1["bot"] }.each do |bot|
        choice = rand < bot["bot_accuracy"].to_f ? q["correct"] : (q["options"] - [q["correct"]]).sample
        delay = limit_s * (0.1 + rand * 0.75)
        Thread.new do
          sleep delay
          Rails.application.executor.wrap { room.answer!(bot["id"], choice) }
        rescue Error
          nil
        end
      end
    end
  end
end

module Game
  module Clock
    def self.now_ms = Process.clock_gettime(Process::CLOCK_REALTIME, :millisecond)
  end
end

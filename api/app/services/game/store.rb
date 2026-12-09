module Game
  # Redis persistence for one room's state (a JSON hash), with a short lock for read-modify-write.
  class Store
    TTL = 6 * 60 * 60
    LOCK_MS = 3000

    def self.redis = (@redis ||= Redis.new(url: Rails.configuration.x.redis_url))
    def self.key(code) = "room:#{code}"

    def self.create(code, state)
      redis.set(key(code), state.to_json, nx: true, ex: TTL) ? state : nil
    end

    def self.load(code)
      raw = redis.get(key(code))
      raw && JSON.parse(raw)
    end

    # Yields the state; whatever the block leaves in it is saved. Raises if the room is gone.
    def self.update(code)
      with_lock(code) do
        state = load(code) or raise Error.new(:room_not_found, "Room not found")
        yield state
        redis.set(key(code), state.to_json, ex: TTL)
        state
      end
    end

    def self.with_lock(code)
      lock_key = "lock:#{code}"
      token = SecureRandom.hex(6)
      deadline = Process.clock_gettime(Process::CLOCK_MONOTONIC) + 3
      until redis.set(lock_key, token, nx: true, px: LOCK_MS)
        raise Error.new(:busy, "Room is busy, try again") if Process.clock_gettime(Process::CLOCK_MONOTONIC) > deadline
        sleep 0.01
      end
      begin
        yield
      ensure
        redis.del(lock_key) if redis.get(lock_key) == token
      end
    end
  end
end

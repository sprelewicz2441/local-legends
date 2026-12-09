module Game
  class Error < StandardError
    attr_reader :code

    def initialize(code, message = nil)
      @code = code
      super(message || code.to_s.tr("_", " "))
    end
  end
end

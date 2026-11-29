module Learning
  # In-memory pool: a test double for the DB pool and the substrate of the simulation.
  class MemoryPool
    include PoolPort

    def initialize(candidates)
      @by_rc = Hash.new { |h, k| h[k] = [] }
      candidates.each { |c| c.rc_codes.each { |code| @by_rc[code] << c } }
      @by_rc.default_proc = nil
    end

    def candidates(rc_code) = @by_rc.fetch(rc_code, [])

    def all = @all ||= @by_rc.values.flatten.uniq(&:id)

    def trigger_candidates(trigger_key) = all.select { |c| c.trigger_key == trigger_key }
  end
end

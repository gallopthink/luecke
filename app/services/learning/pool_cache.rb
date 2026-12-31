module Learning
  # Answers about the whole sentence pool that take seconds to compute (a LIKE scan per declension cell, the sentences per verb) and only
  # change when the pool changes. They were kept for 10-30 minutes in a constant, so the first round after that time, or after every code
  # reload in development, waited 5-9 seconds (owner, 2026-12-31: "sometimes the answer hangs for a long time, why?"). Now they are kept
  # until the pool itself changes, in a store that survives code reloads.
  module PoolCache
    module_function

    def store = (Rails.application.config.x.pool_cache ||= Concurrent::Map.new)

    # changes when a sentence is added (the newest id, an index read), and every 6 hours at the latest; sentences retired or moved by a
    # migration clear the store (config/initializers/auto_migrate.rb). Counting the active sentences took 1.6 s, too slow to ask each time.
    def stamp
      [ ::Exercise.maximum(:id), Time.now.to_i / 21_600 ]
    end

    def fetch(key)
      return yield if Rails.env.test?

      s = stamp
      hit = store[key]
      return hit[1] if hit && hit[0] == s

      value = yield
      store.clear if store.size > 500 # per-learner entries (one a day) must not pile up
      store[key] = [ s, value ]
      value
    end

    def clear! = store.clear
  end
end

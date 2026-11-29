module Learning
  module Simulation
    # Synthetic exercise pool over a catalog: per RC `per_rc` exercises spread over the RC's frames (frame counts from
    # frame_coverage.yaml, capped), 30 head lemmas, 8 domains (3 work-related), 3 registers, tiers 1..5.
    module PoolBuilder
      DOMAINS = %w[arbeit_team arbeit_buero arbeit_meeting alltag familie reisen essen freizeit].freeze
      REGISTERS = %w[informal neutral formal].freeze

      module_function

      def build(catalog, per_rc: 60, max_frames: 24, coverage: FrameCoverage.shipped, seed: 1)
        rng = Random.new(seed)
        siblings = catalog.to_h { |i| [ i.code, catalog.siblings(i.code).map(&:code) ] }
        cands = []
        catalog.each do |info|
          frames = (coverage.frames(info.code) || 12).clamp(2, max_frames)
          per_rc.times do |i|
            id = "#{info.code}##{i}"
            extra = rng.rand < 0.15 && !siblings[info.code].empty? ? [ siblings[info.code].sample(random: rng) ] : []
            cands << Candidate.build(id: id, primary_rc: info.code, rc_codes: [ info.code ] + extra, frame_id: "fr.#{info.code}.#{i % frames}",
                                     head_lemma: "n#{(i * 7 + rng.rand(5)) % 30}", domain: DOMAINS[rng.rand(DOMAINS.size)],
                                     register: REGISTERS[rng.rand(REGISTERS.size)], tier: 1 + (i % 5), cefr: info.cefr,
                                     work: false).then { |c| c.with(work: c.domain.start_with?("arbeit")) }
          end
        end
        MemoryPool.new(cands)
      end
    end
  end
end

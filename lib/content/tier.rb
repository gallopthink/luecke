module Content
  # Difficulty tier 1..5 (docs/02-architecture.md 6.4, assumption A-19). Pure.
  module Tier
    FRAME_BAND = { "A1" => 0, "A2" => 0, "B1" => 1, "B2" => 1, "C1" => 2, "C2" => 2 }.freeze

    module_function

    def compute(chip_count:, trap:, frame_cefr:)
      band = FRAME_BAND.fetch(frame_cefr)
      (1 + [ 2, [ 0, chip_count - 2 ].max ].min + (trap ? 1 : 0) + band).clamp(1, 5)
    end
  end
end

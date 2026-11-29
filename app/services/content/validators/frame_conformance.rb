module Content
  module Validators
    # 2. A conforming candidate keeps its frame id; otherwise it gets the derived family id llm:<kind>:<id>:<case> (13.4).
    class FrameConformance
      NAME = "frame_conformance".freeze

      def call(c, ctx)
        frame = c.frame_id && ctx.registry.frames.find(c.frame_id)
        kind = c.number_cue.is_a?(Hash) ? c.number_cue["kind"] : nil
        item = { "gap" => c.gap, "trigger" => c.trigger, "cue_kind" => kind }
        if frame && (ctx.source == :seed || Grammar::FrameConformance.conforms?(item, frame, ctx.lexicon))
          ctx.derived[:frame_id] = frame.id
          ctx.derived[:frame_cefr] = frame.cefr
          ctx.derived[:frame_locked] = frame.case_locked ? true : false
          return Validators.pass(NAME, conforming: true)
        end

        family = "llm:#{c.trigger['kind']}:#{c.trigger['id']}:#{c.gap['case']}"
        ctx.derived[:frame_id] = family[0, 80]
        ctx.derived[:frame_cefr] = c.cefr
        ctx.derived[:frame_locked] = false
        Validators.pass(NAME, conforming: false, family: family)
      end
    end
  end
end

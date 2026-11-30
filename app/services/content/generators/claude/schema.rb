module Content
  module Generators
    class Claude
      # Tool definitions (JSON schema) for the forced tool calls.
      module Schema
        GAP = {
          type: "object",
          properties: {
            type: { type: "string", enum: %w[np pron] },
            case: { type: "string", enum: %w[nom akk dat gen] },
            number: { type: "string", enum: %w[sg pl] },
            det: { type: "object", properties: { type: { type: "string", enum: %w[def indef neg poss dem none] }, lemma: { type: "string" } }, required: [ "type" ] },
            adj: { type: "array", items: { type: "string" }, description: "adjective base forms (lemmas), in sentence order" },
            noun: { type: "string", description: "noun lemma id, singular" },
            pron_type: { type: "string", enum: %w[personal reflexive relative demonstrative possessive interrogative indefinite] },
            person: { type: "string" }, gn: { type: "string" }, lemma: { type: "string" }
          },
          required: %w[type case]
        }.freeze

        module_function

        def tool
          {
            name: "submit_sentences", description: "Submit the gap-fill sentences.",
            input_schema: {
              type: "object",
              properties: { sentences: { type: "array", items: item_schema } },
              required: [ "sentences" ]
            }
          }
        end

        def item_schema
          {
            type: "object",
            properties: {
              frame_id: { type: "string" }, sentence_before: { type: "string" }, sentence_after: { type: "string" }, gap: GAP,
              answer: { type: "string", description: "the full text that fills the gap, e.g. 'dem neuen Kollegen'" },
              trigger: { type: "object", properties: { kind: { type: "string" }, id: { type: "string" }, text_de: { type: "string" } }, required: %w[kind id text_de] },
              number_cue: { type: "object", properties: { kind: { type: "string" }, text: { type: "string" }, forces: { type: "string", enum: %w[sg pl] } } },
              lemmas: { type: "array", items: { type: "string" } }, domain: { type: "string" }, register: { type: "string" }, cefr: { type: "string" }
            },
            required: %w[frame_id sentence_before sentence_after gap answer trigger lemmas]
          }
        end

        def verifier_tool
          {
            name: "submit_verdict", description: "Submit the verdict on one gap-fill sentence.",
            input_schema: {
              type: "object",
              properties: {
                grammatical: { type: "boolean" }, natural: { type: "boolean" }, unambiguous: { type: "boolean" },
                other_valid_answers: { type: "array", items: { type: "string" } }, level_ok: { type: "boolean" }, issues: { type: "array", items: { type: "string" } }
              },
              required: %w[grammatical natural unambiguous other_valid_answers level_ok issues]
            }
          }
        end
      end
    end
  end
end

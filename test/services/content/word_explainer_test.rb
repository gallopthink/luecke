require "test_helper"

# Every wrong (red) word gets its own concrete German explanation: what the learner wrote, what the position needs and why, the ending rule.
class Content::WordExplainerTest < ActiveSupport::TestCase
  include WordExplainerSupport

  BUS = ->(s) { s.np("nom", "sg", "neg", [ "rot" ], "Bus") }

  # [name, gap, typed, trigger, { slot => [substrings that must all appear in that slot's text] }]
  def golden
    [
      [ "dat m: den for dem", np("dat", "sg", "def", [], "Mann"), "den Mann", "verb:helfen", { 0 => [ "„den“ ist Akkusativ maskulin", "„helfen“ verlangt immer den Dativ", "Dativ maskulin: „dem“" ] } ],
      [ "dat f: die for der", np("dat", "sg", "def", [], "Frau"), "die Frau", "verb:helfen", { 0 => [ "„die“ ist Nominativ feminin", "Dativ feminin: „der“" ] } ],
      [ "nom m: die for der (gender)", np("nom", "sg", "def", [], "Mann"), "die Mann", "construction:subjekt", { 0 => [ "„die“ ist Nominativ feminin", "„Mann“ ist maskulin", "Nominativ maskulin: „der“" ] } ],
      [ "akk m: der for den", np("akk", "sg", "def", [], "Mann"), "der Mann", "verb:besuchen", { 0 => [ "„der“ ist Nominativ maskulin", "„besuchen“ verlangt immer den Akkusativ", "Akkusativ maskulin: „den“" ] } ],
      [ "gen m: dem + bare noun", np("gen", "sg", "def", [], "Mann"), "dem Mann", "construction:genitivattribut",
        { 0 => [ "„dem“ ist Dativ maskulin", "Genitiv maskulin: „des“" ], 1 => [ "„Mann“ ist Nominativ Singular", "-s oder -es", "„Mannes“" ] } ],
      [ "dat pl: die for den", np("dat", "pl", "def", [], "Kind"), "die Kindern", "verb:helfen", { 0 => [ "„die“ ist Nominativ Plural", "Dativ Plural: „den“" ] } ],
      [ "dat pl noun without -n", np("dat", "pl", "def", [], "Kind"), "den Kinder", "verb:helfen", { 1 => [ "„Kinder“ ist Nominativ Plural", "Im Dativ Plural kommt -n dazu: „Kindern“" ] } ],
      [ "dat n indef: einen for einem", np("dat", "sg", "indef", [], "Kind"), "einen Kind", "verb:helfen", { 0 => [ "„einen“ ist Akkusativ maskulin", "„Kind“ ist neutral", "Dativ neutral: „einem“" ] } ],
      [ "akk f indef: ein for eine", np("akk", "sg", "indef", [], "Frau"), "ein Frau", "verb:besuchen", { 0 => [ "Nominativ maskulin", "„Frau“ ist feminin", "Akkusativ feminin: „eine“" ] } ],
      [ "nom m neg: kein vs keinen (bug case)", np("nom", "sg", "neg", [ "rot" ], "Bus"), "keinen rot Bus", "construction:subjekt",
        { 0 => [ "„keinen“ ist Akkusativ maskulin", "Hier ist es das Subjekt: Nominativ", "Nominativ maskulin: „kein“ (ohne Endung)" ],
          1 => [ "„rot“ hat keine Endung", "Mit „kein“ steht im Nominativ Singular maskulin -er, neutral -es, feminin -e", "„kein roter Bus“", "Hier (Nominativ maskulin): -er", "„kein“ hat hier keine Endung", "„roter“" ] } ],
      [ "nom m neg: missing ending only", np("nom", "sg", "neg", [ "rot" ], "Bus"), "kein rot Bus", "construction:subjekt", { 1 => [ "„rot“ hat keine Endung", "-er", "„roter“" ] } ],
      [ "nom m neg: weak -e for mixed -er", np("nom", "sg", "neg", [ "rot" ], "Bus"), "kein rote Bus", "construction:subjekt",
        { 1 => [ "„rote“ hat die Endung -e", "Nominativ/Akkusativ feminin", "keine Endung", "-er", "„roter“" ] } ],
      [ "nom m neg: -en for -er", np("nom", "sg", "neg", [ "rot" ], "Bus"), "kein roten Bus", "construction:subjekt",
        { 1 => [ "„roten“ hat die Endung -en", "Akkusativ maskulin", "-er", "„roter“" ] } ],
      [ "nom m neg: wrong article word", np("nom", "sg", "neg", [ "rot" ], "Bus"), "die roter Bus", "construction:subjekt",
        { 0 => [ "„die“ ist ein anderes Wort (bestimmter Artikel)", "Hier braucht man „kein“ (Negativartikel)", "Nominativ maskulin: „kein“" ] } ],
      [ "nom n neg: -er for -es", np("nom", "sg", "neg", [ "alt" ], "Buch"), "kein alter Buch", "construction:subjekt", { 1 => [ "„alter“ hat die Endung -er", "Nominativ maskulin", "(Nominativ neutral)", "-es", "„altes“" ] } ],
      [ "nom n neg: -e for -es", np("nom", "sg", "neg", [ "alt" ], "Buch"), "kein alte Buch", "construction:subjekt", { 1 => [ "„alte“ hat die Endung -e", "-es", "„altes“" ] } ],
      [ "akk m poss: nominative forms", np("akk", "sg", "poss", [ "neu" ], "Laptop", lemma: "mein"), "mein neuer Laptop", "verb:kaufen",
        { 0 => [ "„mein“ ist Nominativ maskulin", "„kaufen“ verlangt immer den Akkusativ", "Akkusativ maskulin: „meinen“" ],
          1 => [ "„neuer“ hat die Endung -er", "Mit „meinen“ steht im Akkusativ Singular maskulin -en, neutral -es, feminin -e", "„meinen neuen Bus“", "Hier (Akkusativ maskulin): -en, nicht -er", "„neuen“" ] } ],
      [ "dat n weak: -e for -en", np("dat", "sg", "def", [ "klein" ], "Kind"), "dem kleine Kind", "verb:helfen", { 1 => [ "„kleine“ hat die Endung -e", "Mit „dem“ steht im Dativ immer -en", "„dem kleinen Bus“", "Hier (Dativ neutral): -en, nicht -e", "„kleinen“" ] } ],
      [ "dat n weak: -em for -en", np("dat", "sg", "def", [ "klein" ], "Kind"), "dem kleinem Kind", "verb:helfen", { 1 => [ "„kleinem“ hat die Endung -em", "Dativ neutral", "-en", "„kleinen“" ] } ],
      [ "nom n weak: -en for -e", np("nom", "sg", "def", [ "klein" ], "Kind"), "das kleinen Kind", "construction:subjekt", { 1 => [ "„kleinen“ hat die Endung -en", "Hier (Nominativ neutral): -e", "„kleine“" ] } ],
      [ "nom m weak: -en for -e", np("nom", "sg", "def", [ "neu" ], "Chef"), "der neuen Chef", "construction:subjekt", { 1 => [ "„neuen“ hat die Endung -en", "steht im Nominativ Singular immer -e", "Hier (Nominativ maskulin): -e" ] } ],
      [ "akk m weak: -e for -en", np("akk", "sg", "def", [ "neu" ], "Chef"), "den neue Chef", "verb:fragen", { 1 => [ "„neue“ hat die Endung -e", "Akkusativ Singular -e bei feminin und neutral, aber -en bei maskulin", "Hier (Akkusativ maskulin): -en, nicht -e", "„neuen“" ] } ],
      [ "dat pl weak: -e for -en", np("dat", "pl", "def", [ "neu" ], "Kollege"), "den neue Kollegen", "verb:helfen", { 1 => [ "„neue“ hat die Endung -e", "Dativ Plural", "„neuen“" ] } ],
      [ "weak: bare adjective", np("nom", "sg", "def", [ "klein" ], "Mann"), "der klein Mann", "construction:subjekt", { 1 => [ "„klein“ hat keine Endung", "Hier (Nominativ maskulin): -e", "„kleine“" ] } ],
      [ "mixed dat: -er for -en", np("dat", "sg", "indef", [ "alt" ], "Mann"), "einem alter Mann", "verb:helfen", { 1 => [ "„alter“ hat die Endung -er", "Mit „einem“ steht im Dativ immer -en", "Hier (Dativ maskulin): -en, nicht -er", "„alten“" ] } ],
      [ "strong dat m: -er for -em", np("dat", "sg", "none", [ "gut" ], "Kaffee"), "guter Kaffee", "prep:mit", { 0 => [ "„guter“ hat die Endung -er", "Ohne Artikel hat das Adjektiv die Endung des Artikels", "Dativ maskulin = -em, wie bei „dem“", "„gutem“" ] } ],
      [ "strong dat m: -e for -em", np("dat", "sg", "none", [ "gut" ], "Kaffee"), "gute Kaffee", "prep:mit", { 0 => [ "„gute“ hat die Endung -e", "Nominativ/Akkusativ feminin/Plural", "-em", "„gutem“" ] } ],
      [ "strong dat m: bare adjective", np("dat", "sg", "none", [ "gut" ], "Kaffee"), "gut Kaffee", "prep:mit", { 0 => [ "„gut“ hat keine Endung", "-em", "„gutem“" ] } ],
      [ "strong nom pl: -en for -e", np("nom", "pl", "none", [ "neu" ], "Kollege"), "neuen Kollegen", "construction:subjekt", { 0 => [ "„neuen“ hat die Endung -en", "Nominativ Plural = -e", "„neue“" ] } ],
      [ "gen s missing (Tag)", np("gen", "sg", "def", [], "Tag"), "des Tag", "construction:genitivattribut", { 1 => [ "„Tag“ ist Nominativ Singular", "-s oder -es", "„Tages“" ] } ],
      [ "n-declension akk", np("akk", "sg", "def", [], "Kunde"), "den Kunde", "verb:anrufen", { 1 => [ "„Kunde“ ist Nominativ Singular", "n-Deklination", "„Kunden“" ] } ],
      [ "n-declension dat", np("dat", "sg", "def", [], "Kollege"), "dem Kollege", "verb:helfen", { 1 => [ "n-Deklination", "„Kollegen“" ] } ],
      [ "plural of n-declension", np("nom", "pl", "def", [], "Kollege"), "die Kollege", "construction:subjekt", { 1 => [ "„Kollege“ ist Nominativ Singular", "im Plural", "„Kollegen“ (-n)" ] } ],
      [ "plural with umlaut", np("nom", "pl", "def", [], "Garten"), "die Garten", "construction:subjekt", { 1 => [ "Plural von „Garten“: „Gärten“ (Umlaut)" ] } ],
      [ "plural with umlaut and -e", np("nom", "pl", "def", [], "Schrank"), "die Schrank", "construction:subjekt", { 1 => [ "„Schränke“ (Umlaut und -e)" ] } ],
      [ "singular for plural noun", np("akk", "sg", "def", [], "Fehler"), "den Fehlern", "verb:finden", { 1 => [ "Dativ Plural", "„Fehler“" ] } ],
      [ "dieser: nominative for dative", np("dat", "sg", "dem", [], "Chef", lemma: "dieser"), "dieser Chef", "verb:helfen", { 0 => [ "„dieser“ ist Nominativ maskulin", "Dativ maskulin: „diesem“" ] } ],
      [ "dieser: accusative for nominative", np("nom", "sg", "dem", [], "Chef", lemma: "dieser"), "diesen Chef", "construction:subjekt", { 0 => [ "„diesen“ ist Akkusativ maskulin", "Hier ist es das Subjekt: Nominativ", "Nominativ maskulin: „dieser“" ] } ],
      [ "sein predicate", np("nom", "sg", "indef", [], "Chef"), "einen Chef", "construction:sein_praedikat", { 0 => [ "„einen“ ist Akkusativ maskulin", "Nach „sein“ steht der Nominativ", "„ein“ (ohne Endung)" ] } ],
      [ "preposition trigger", np("dat", "sg", "def", [], "Auto"), "des Auto", "prep:mit", { 0 => [ "„des“ ist Genitiv", "„mit“ verlangt immer den Dativ", "Dativ neutral: „dem“" ] } ],
      [ "personal pron: dative for accusative", pron("personal", "akk", person: "3sg_m"), "ihm", "verb:besuchen",
        { 0 => [ "Zu „er“ passt „ihn“ (Akkusativ).", "„ihm“ ist Dativ.", "„besuchen“ verlangt immer den Akkusativ" ] } ],
      [ "personal pron: accusative for dative", pron("personal", "dat", person: "3sg_m"), "ihn", "verb:helfen",
        { 0 => [ "Zu „er“ passt „ihm“ (Dativ).", "„ihn“ ist Akkusativ.", "„helfen“ verlangt immer den Dativ" ] } ],
      [ "personal pron: mich for mir", pron("personal", "dat", person: "1sg"), "mich", "verb:helfen", { 0 => [ "Zu „ich“ passt „mir“ (Dativ).", "„mich“ ist Akkusativ." ] } ],
      [ "personal pron: nominative du for dich", pron("personal", "akk", person: "2sg"), "du", "verb:besuchen", { 0 => [ "Zu „du“ passt „dich“ (Akkusativ).", "„du“ ist Nominativ.", "„besuchen“ verlangt immer den Akkusativ" ] } ],
      [ "personal pron: other person (dir for mir)", pron("personal", "dat", person: "1sg"), "dir", "verb:helfen", { 0 => [ "Zu „ich“ passt „mir“ (Dativ).", "„dir“ gehört zu „du“, nicht zu „ich“." ] } ],
      [ "personal pron: ihr (dat f) for euch", pron("personal", "akk", person: "2pl"), "ihr", "verb:besuchen", { 0 => [ "Zu „ihr“ passt „euch“ (Akkusativ)." ] } ],
      [ "personal pron: Ihnen for Sie (formal)", pron("personal", "akk", person: "formal"), "Ihnen", "verb:besuchen", { 0 => [ "Zu „Sie“ passt „Sie“ (Akkusativ).", "„Ihnen“ ist Dativ." ] } ],
      [ "reflexive: sich for mich", pron("reflexive", "akk", person: "1sg"), "sich", "verb:sich_anmelden",
        { 0 => [ "Zu „ich“ passt „mich“ (Akkusativ).", "„sich“ gehört zu „er“, „sie“, „es“, „Sie“ oder „man“, nicht zu „ich“.", "Bei „sich anmelden“ steht das Reflexivpronomen im Akkusativ." ] } ],
      [ "reflexive: mir for mich", pron("reflexive", "akk", person: "1sg"), "mir", "verb:sich_anmelden", { 0 => [ "Zu „ich“ passt „mich“ (Akkusativ).", "„mir“ ist Dativ.", "Bei „sich anmelden“ steht das Reflexivpronomen im Akkusativ." ] } ],
      [ "reflexive: mich for mir (dative)", pron("reflexive", "dat", person: "1sg"), "mich", "verb:sich_merken", { 0 => [ "Zu „ich“ passt „mir“ (Dativ).", "„mich“ ist Akkusativ.", "Bei „sich merken“ steht das Reflexivpronomen im Dativ." ] } ],
      [ "reflexive: mich for sich (3sg_n team)", pron("reflexive", "akk", person: "3sg_n"), "mich", "verb:sich_treffen", { 0 => [ "Zu „es“ passt „sich“ (Akkusativ).", "„mich“ gehört zu „ich“, nicht zu „es“.", "Bei „sich treffen“" ] } ],
      [ "reflexive: dich for uns", pron("reflexive", "akk", person: "1pl"), "dich", "verb:sich_treffen", { 0 => [ "Zu „wir“ passt „uns“ (Akkusativ).", "„dich“ gehört zu „du“, nicht zu „wir“." ] } ],
      [ "reflexive: ihn for sich", pron("reflexive", "akk", person: "3sg_m"), "ihn", "verb:sich_freuen", { 0 => [ "Zu „er“ passt „sich“ (Akkusativ).", "„ihn“ ist nicht reflexiv." ] } ],
      [ "personal: sich for ihn", pron("personal", "akk", person: "3sg_m"), "sich", "verb:besuchen", { 0 => [ "Zu „er“ passt „ihn“ (Akkusativ).", "„sich“ ist reflexiv." ] } ],
      [ "reflexive: not a form", pron("reflexive", "akk", person: "2sg"), "dichh", "verb:sich_beeilen", { 0 => [ "„dichh“ gibt es nicht.", "Zu „du“ passt „dich“ (Akkusativ)." ] } ],
      [ "relative: nominative for accusative", pron("relative", "akk", gn: "m"), "der", "construction:relativsatz", { 0 => [ "„der“ ist Relativpronomen, Nominativ maskulin", "Akkusativ maskulin: „den“" ] } ],
      [ "relative: die for der (dative f)", pron("relative", "dat", gn: "f"), "die", "construction:relativsatz", { 0 => [ "Relativpronomen, Nominativ feminin", "Dativ feminin: „der“" ] } ]
    ]
  end

  test "golden table: every wrong word gets its own explanation naming what was written, what is needed and the ending rule" do
    assert_operator golden.size, :>=, 40
    golden.each do |name, gap, typed, trigger, wanted|
      r = explain_wrong(gap, typed, trigger: trigger)
      assert_equal :incorrect, r[:verdict].result, "#{name}: #{typed.inspect} must be wrong"
      by_slot = r[:explanations].to_h { |e| [ e.slot, e ] }
      wrong_slots = r[:diagnosis][:errors].map { |e| e[:slot] }
      assert_equal wrong_slots.sort, by_slot.keys.sort, "#{name}: one explanation per red word"
      wanted.each do |slot, parts|
        e = by_slot.fetch(slot) { flunk "#{name}: no explanation for slot #{slot}" }
        assert_equal :computed, e.source, "#{name}: slot #{slot} fell back: #{e.text}"
        parts.each { |part| assert_includes e.text, part, "#{name} slot #{slot}: #{e.text.inspect}" }
      end
      r[:explanations].each do |e|
        assert_not_includes e.text, "%{", name
        assert_includes e.text, e.expected, "#{name}: the explanation names the right form (#{e.text.inspect})"
      end
    end
  end

  # Owner feedback 2026-10: the adjective explanation must state the actual rule first (one clear sentence with an example per gender), then apply it
  # to this word, then give the corrected form.
  test "adjective explanations: weak declension states the rule, applies it and corrects" do
    text = ->(gap, typed, **kw) { explain_wrong(gap, typed, **kw)[:explanations].find { |e| e.given == typed.split.reject { |w| w == typed.split.first }.first || e.slot == 1 }.text }
    assert_equal "„kaputt“ hat keine Endung. Mit „der“ steht im Nominativ Singular immer -e: „der kaputte Bus“, „die kaputte Lampe“, „das kaputte Handy“. Hier (Nominativ maskulin): -e. Richtig: „kaputte“.",
                 text.(np("nom", "sg", "def", [ "kaputt" ], "Bus"), "der kaputt Bus")
    assert_equal "„roten“ hat die Endung -en. Mit „die“ steht im Nominativ Singular immer -e: „der rote Bus“, „die rote Lampe“, „das rote Handy“. Hier (Nominativ feminin): -e, nicht -en. Richtig: „rote“.",
                 text.(np("nom", "sg", "def", [ "rot" ], "Lampe"), "die roten Lampe")
    assert_equal "„neue“ hat die Endung -e. Mit „den“ steht im Akkusativ Singular -e bei feminin und neutral, aber -en bei maskulin: „den neuen Bus“, „die neue Lampe“, „das neue Handy“. Hier (Akkusativ maskulin): -en, nicht -e. Richtig: „neuen“.",
                 text.(np("akk", "sg", "def", [ "neu" ], "Chef"), "den neue Chef", trigger: "verb:fragen")
    assert_equal "„neue“ hat die Endung -e. Mit „den“ steht im Plural immer -en (Nominativ, Akkusativ, Dativ, Genitiv): „die neuen Lampen“, „den neuen Lampen“. Hier (Dativ Plural): -en, nicht -e. Richtig: „neuen“.",
                 text.(np("dat", "pl", "def", [ "neu" ], "Kollege"), "den neue Kollegen", trigger: "verb:helfen")
  end

  test "adjective explanations: mixed and strong declension" do
    r = explain_wrong(np("akk", "sg", "poss", [ "neu" ], "Chef", lemma: "mein"), "meinen neuer Chef", trigger: "verb:fragen")
    assert_includes r[:explanations].last.text, "Mit „meinen“ steht im Akkusativ Singular maskulin -en, neutral -es, feminin -e: „meinen neuen Bus“, „mein neues Handy“, „meine neue Lampe“. Hier (Akkusativ maskulin): -en, nicht -er. Richtig: „neuen“."
    r = explain_wrong(np("dat", "sg", "none", [ "gut" ], "Kaffee"), "gut Kaffee", trigger: "prep:mit")
    assert_equal "„gut“ hat keine Endung. Ohne Artikel hat das Adjektiv die Endung des Artikels: Dativ maskulin = -em, wie bei „dem“: „gutem Kaffee“. Richtig: „gutem“.", r[:explanations].first.text
    r = explain_wrong(np("gen", "sg", "none", [ "gut" ], "Kaffee"), "guter Kaffees", trigger: "construction:genitivattribut")
    assert_includes r[:explanations].first.text, "Im Genitiv maskulin und neutral steht -en, denn das Nomen hat schon -s"
  end

  test "every adjective explanation starts with the rule: it names the case and the ending before the correction" do
    [ [ "weak", "nom", "sg", "def", "klein", "Mann", "der klein Mann" ], [ "weak", "dat", "sg", "def", "klein", "Kind", "dem kleine Kind" ], [ "mixed", "nom", "sg", "indef", "alt", "Mann", "ein alt Mann" ],
      [ "mixed", "dat", "sg", "indef", "alt", "Mann", "einem alter Mann" ], [ "strong", "nom", "pl", "none", "neu", "Kollege", "neuen Kollegen" ] ].each do |decl, kase, num, det, adj, noun, typed|
      e = explain_wrong(np(kase, num, det, [ adj ], noun), typed)[:explanations].find { |x| x.expected.start_with?(adj) }
      assert_equal :computed, e.source, typed
      rule_at = e.text.index(/Mit „|Im Plural|Ohne Artikel/)
      fix_at = e.text.index("Richtig:")
      assert rule_at && fix_at && rule_at < fix_at, "#{decl}: rule before the correction in #{e.text.inspect}"
      assert_match(/-e(n|r|s|m)?\b/, e.text[rule_at...fix_at], decl)
    end
  end

  test "the bug case: both red words are explained, not only the first" do
    r = explain_wrong(np("nom", "sg", "neg", [ "rot" ], "Bus"), "keinen rot Bus")
    assert_equal [ 0, 1 ], r[:explanations].map(&:slot)
    assert_equal [ "keinen", "rot" ], r[:explanations].map(&:given)
    assert_equal [ "kein", "roter" ], r[:explanations].map(&:expected)
    assert_equal "„keinen“ ist Akkusativ maskulin (auch: Dativ Plural). Hier ist es das Subjekt: Nominativ. Nominativ maskulin: „kein“ (ohne Endung).", r[:explanations][0].text
    assert_equal "„rot“ hat keine Endung. Mit „kein“ steht im Nominativ Singular maskulin -er, neutral -es, feminin -e: „kein roter Bus“, „kein rotes Handy“, „keine rote Lampe“. Hier (Nominativ maskulin): -er. „kein“ hat hier keine Endung. Das Adjektiv zeigt sie. Richtig: „roter“.",
                 r[:explanations][1].text
    assert_equal 2, r[:note].explanations.size
    assert_equal r[:explanations].map(&:to_h), r[:note].to_h[:explanations]
  end

  test "ambiguous forms say so: a form that fits several cells names them" do
    r = explain_wrong(np("nom", "sg", "def", [], "Mann"), "die Mann")
    assert_includes r[:explanations][0].text, "(auch: Nominativ Plural oder Akkusativ feminin/Plural)"
    r = explain_wrong(np("dat", "sg", "none", [ "gut" ], "Kaffee"), "gute Kaffee", trigger: "prep:mit")
    assert_includes r[:explanations][0].text, "Nominativ/Akkusativ feminin/Plural"
  end

  test "words that are not forms of the lemma get a plain statement and the rule" do
    r = explain_wrong(np("nom", "sg", "neg", [ "rot" ], "Bus"), "zzz rot Bus")
    assert_includes r[:explanations][0].text, "„zzz“ ist keine Form von „kein“"
    assert_includes r[:explanations][0].text, "Nominativ maskulin: „kein“"
  end

  test "word order and word count errors are not blamed on a word" do
    r = explain_wrong(np("nom", "sg", "neg", [ "rot" ], "Bus"), "roter kein Bus")
    assert_empty r[:explanations]
    r = explain_wrong(np("nom", "sg", "neg", [ "rot" ], "Bus"), "kein Bus")
    assert_empty r[:explanations]
  end

  test "A1 learners get the shorter wording without the list of other readings" do
    r = explain_wrong(np("nom", "sg", "neg", [ "rot" ], "Bus"), "keinen rot Bus", level: "A1")
    assert_equal "„keinen“ ist Akkusativ maskulin. Hier ist es das Subjekt: Nominativ. Nominativ maskulin: „kein“ (ohne Endung).", r[:explanations][0].text
    r = explain_wrong(np("nom", "sg", "neg", [ "rot" ], "Bus"), "kein roten Bus", level: "A1")
    assert_not_includes r[:explanations][0].text, "steht -en bei"
  end

  test "a failure inside the explainer falls back to a safe sentence per word" do
    ex = exercise_double(np("nom", "sg", "neg", [ "rot" ], "Bus"))
    err = { slot: 1, given: "rot", expected: "roter", role: "other", expected_lemma: "rot", given_analyses: [] }
    out = Content::WordExplainer.call(exercise: ex, errors: [ err ])
    assert_equal :fallback, out.first.source
    assert_equal "„rot“ stimmt hier nicht. Richtig: „roter“.", out.first.text
  end

  test "sweep over all seed sentences: one typical wrong answer per slot, at least 95 percent get a computed explanation" do
    inflector = registry.inflector
    total = 0
    computed = 0
    fallbacks = []
    registry.seeds.all.each do |seed|
      base = inflector.inflect(seed.gap, trap: false)
      expected = base.variants.first.split
      next unless expected.size == base.tokens.size

      spec = Grammar::GapSpec.parse(seed.gap)
      trigger = "#{seed.trigger['kind']}:#{seed.trigger['id']}"
      base.tokens.each_with_index do |token, i|
        wrongs = typical_wrongs(inflector, spec, token, i, expected[i])
        wrongs.first(2).each do |wrong|
          typed = expected.dup.tap { |t| t[i] = wrong }.join(" ")
          r = explain_wrong(seed.gap, typed, trigger: trigger, level: seed.cefr)
          next unless r[:diagnosis][:attributable] && r[:diagnosis][:errors].any?

          assert_equal r[:diagnosis][:errors].size, r[:explanations].size, "#{seed.id} #{typed}"
          r[:explanations].each do |e|
            total += 1
            e.fallback? ? fallbacks << "#{seed.id} #{typed.inspect}: #{e.text}" : computed += 1
          end
        end
      end
    end
    rate = 100.0 * computed / total
    puts "\n[word explanations] computed #{computed}/#{total} = #{rate.round(1)}% (fallbacks: #{fallbacks.size})"
    assert_operator total, :>=, 1500
    assert_operator rate, :>=, 95.0, fallbacks.first(10).join("\n")
  end

  private

  # The same slot in another case, the other number, and for adjectives and nouns the bare lemma.
  def typical_wrongs(inflector, spec, token, index, expected_form)
    with = ->(**ch) { spec.with(**ch) rescue nil } # e.g. nominative "jemand" is no gap
    variants = (Grammar::Data::CASES - [ spec.kase ]).filter_map { |c| with.call(case: c) }
    variants << with.call(number: spec.number == "pl" ? "sg" : "pl") if spec.np?
    variants.compact!
    forms = variants.filter_map do |variant|
      inflector.inflect(variant, trap: false).tokens[index]&.forms&.first
    rescue Grammar::InflectionError
      nil
    end
    forms << token.lemma if %i[adj noun].include?(token.role)
    forms.uniq.reject { |f| Content::TextNormalizer.fold(f) == Content::TextNormalizer.fold(expected_form) }
  end
end

"""Rule cards (German). Emitted to data/grammar/rulecards/<ID>.yml by build_rulecards.py."""
CARDS = []
def card(id, covers, title, variants, patterns):
    CARDS.append(dict(id=id, covers=covers, title_de=title, variants=variants, error_patterns=patterns))
def V(cefr, rule, mistake, hook, table=None, examples=None):
    d = dict(cefr_min=cefr, rule_de=rule)
    if table: d["table"] = dict(headers=table[0], rows=table[1:])
    if examples: d["examples"] = [dict(de=e) for e in examples]
    d["mistake_de"] = mistake; d["hook_de"] = hook
    return d
def P(id, expected, given, note, cause):
    return dict(id=id, when=dict(expected=expected, given=given), note_de=note, cause_de=cause)
CASE_NOTE = ("„{given}“ gehört zum {case_given_de}. {trigger_de} Hier braucht man den {case_expected_de}: „{expected}“ ({gn_de}).")
def case_patterns(wc, exp_case, extra=None):
    out = []
    names = dict(nom="Nominativ", akk="Akkusativ", dat="Dativ", gen="Genitiv")
    for g in ("nom", "akk", "dat", "gen"):
        if g == exp_case: continue
        out.append(P(f"{g}_for_{exp_case}", dict(word_class=wc, case=exp_case, **(extra or {})), dict(word_class=wc, case=g, **(extra or {})), CASE_NOTE, f"{names[g]} statt {names[exp_case]}"))
    out.append(P(f"wrong_gender_{exp_case}", dict(word_class=wc, case=exp_case, **(extra or {})), dict(word_class=wc, case=exp_case, **(extra or {})),
                 "Der Kasus stimmt: " + names[exp_case] + ". Aber das Wort „{word}“ ist {gn_de}. Dann ist es „{expected}“.", "Genus verwechselt"))
    return out

# ------------------------------------------------------------------ ART.NOM
card("ART.NOM", ["ART.NOM.*"], "Der Nominativ: Artikel", [
 V("A1", "Wer oder was macht etwas? Dieses Wort steht im Nominativ. Der Nominativ ist die Grundform.",
   "Fehler: Den Mann arbeitet hier. Richtig: Der Mann arbeitet hier.", "Wer? Was? Dann: der, die, das.",
   table=[["", "bestimmt", "unbestimmt"], ["maskulin", "der Mann", "ein Mann"], ["feminin", "die Frau", "eine Frau"], ["neutral", "das Kind", "ein Kind"], ["Plural", "die Kinder", "Kinder (ohne Artikel)"]],
   examples=["**Der Mann** arbeitet hier.", "**Die Frau** ist nett."]),
 V("A2", "Das Subjekt steht im Nominativ. Auch nach „sein“, „werden“ und „bleiben“ steht der Nominativ. „Dieser“, „jeder“ und „welcher“ haben die Endungen -er, -e, -es, -e.",
   "Fehler: Er ist einen Experten. Richtig: Er ist ein Experte (nach „sein“ steht der Nominativ).", "sein, werden, bleiben: kein Akkusativ.",
   table=[["", "der-Wort", "ein-Wort", "dieser-Wort"], ["maskulin", "der Chef", "ein Chef", "dieser Chef"], ["feminin", "die Chefin", "eine Chefin", "diese Chefin"], ["neutral", "das Team", "ein Team", "dieses Team"], ["Plural", "die Chefs", "keine Chefs", "diese Chefs"]],
   examples=["**Dieser Kollege** ist neu im Team.", "Das ist **kein Problem**.", "**Welcher Termin** passt dir?"]),
], case_patterns("art", "nom"))

# ------------------------------------------------------------------ ART.AKK
card("ART.AKK", ["ART.AKK.*"], "Der Akkusativ: Artikel", [
 V("A1", "Wen oder was? Dieses Wort steht oft nach dem Verb. Nur das Maskulin ändert sich: der wird den, ein wird einen.",
   "Fehler: Ich sehe der Mann. Richtig: Ich sehe den Mann.", "Wen? Was? Nur maskulin: den, einen.",
   table=[["", "Nominativ", "Akkusativ"], ["maskulin", "der Mann", "den Mann"], ["maskulin", "ein Mann", "einen Mann"], ["feminin", "die Frau", "die Frau"], ["neutral", "das Kind", "das Kind"], ["Plural", "die Kinder", "die Kinder"]],
   examples=["Ich sehe **den Mann**.", "Wir kaufen **einen Tisch**."]),
 V("A2", "Der Akkusativ steht nach vielen Verben (haben, sehen, brauchen, kaufen, suchen) und nach den Präpositionen durch, für, gegen, ohne und um. Nur das Maskulin ändert sich: der wird den, ein wird einen, kein wird keinen, mein wird meinen, dieser wird diesen.",
   "Fehler: Ich suche ein Mitarbeiter. Richtig: Ich suche einen Mitarbeiter.", "durch, für, gegen, ohne, um: immer Akkusativ.",
   table=[["", "Nominativ", "Akkusativ"], ["maskulin", "der / ein / mein Chef", "den / einen / meinen Chef"], ["feminin", "die / eine / meine Chefin", "die / eine / meine Chefin"], ["neutral", "das / ein / mein Team", "das / ein / mein Team"], ["Plural", "die / – / meine Chefs", "die / – / meine Chefs"]],
   examples=["Wir brauchen **einen Termin**.", "Das Geschenk ist für **meinen Chef**.", "Ohne **diesen Vertrag** geht es nicht."]),
 V("B1", "Auch „es gibt“ und viele Zeitangaben haben den Akkusativ. Die Wechselpräpositionen (an, auf, in, vor, hinter, neben, über, unter, zwischen) verlangen bei der Frage „Wohin?“ den Akkusativ.",
   "Fehler: Ich lege den Bericht auf dem Tisch. Richtig: auf den Tisch (Wohin? Dann Akkusativ).", "Wohin? Akkusativ. Wo? Dativ.",
   examples=["Es gibt **einen Aufzug** im Gebäude.", "Wir treffen uns **jeden Montag**.", "Ich lege den Bericht auf **den Tisch**."]),
], case_patterns("art", "akk"))

# ------------------------------------------------------------------ ART.DAT
card("ART.DAT", ["ART.DAT.*"], "Der Dativ: Artikel", [
 V("A1", "Wem gebe ich etwas? Wem helfe ich? Die Person steht im Dativ. Der Artikel ändert sich: der wird dem, die wird der, das wird dem.",
   "Fehler: Ich helfe den Mann. Richtig: Ich helfe dem Mann.", "Wem? Dann: dem, der, dem, den.",
   table=[["", "Nominativ", "Dativ"], ["maskulin", "der Mann", "dem Mann"], ["maskulin", "ein Mann", "einem Mann"], ["feminin", "die Frau", "der Frau"], ["feminin", "eine Frau", "einer Frau"], ["neutral", "das Kind", "dem Kind"], ["Plural", "die Kinder", "den Kindern"]],
   examples=["Ich gebe **dem Mann** ein Buch.", "Ich helfe **der Frau**."]),
 V("A2", "Der Dativ steht nach Verben wie helfen, danken, gehören, gefallen, schmecken, geben, schicken und zeigen. Er steht auch nach den Präpositionen aus, bei, mit, nach, seit, von und zu. Im Plural endet auch das Nomen meistens auf -n.",
   "Fehler: Wir sprechen mit den Chef. Richtig: Wir sprechen mit dem Chef.", "aus, bei, mit, nach, seit, von, zu: immer Dativ.",
   table=[["", "Nominativ", "Dativ"], ["maskulin", "der / ein / mein Chef", "dem / einem / meinem Chef"], ["feminin", "die / eine / meine Chefin", "der / einer / meiner Chefin"], ["neutral", "das / ein / mein Team", "dem / einem / meinem Team"], ["Plural", "die / – / meine Chefs", "den / – / meinen Chefs"]],
   examples=["Die Jacke gehört **meiner Kollegin**.", "Wir fahren mit **dem Zug**.", "Der Vorschlag gefällt **dem Team**."]),
 V("B1", "Die Wechselpräpositionen (an, auf, in, vor, hinter, neben, über, unter, zwischen) verlangen bei der Frage „Wo?“ den Dativ. Bei „Wohin?“ steht der Akkusativ.",
   "Fehler: Das Buch liegt auf den Tisch. Richtig: auf dem Tisch (Wo? Dann Dativ).", "Wo? Dativ. Wohin? Akkusativ.",
   examples=["Das Buch liegt auf **dem Tisch**.", "Wir arbeiten in **der Küche**.", "Der Drucker steht neben **dem Schrank**."]),
], case_patterns("art", "dat"))

# ------------------------------------------------------------------ ART.GEN
def art_gen_patterns():
    out = []
    for q in case_patterns("art", "gen"):
        if q["id"] == "dat_for_gen":
            q = dict(q, note_de="Du hast „{given}“ geschrieben. Das ist Dativ. {trigger_de} Viele sagen hier den Dativ, aber der Genitiv ist richtig: „{expected}“ ({gn_de}).",
                     cause_de="Dativ statt Genitiv (gesprochene Sprache)")
        out.append(q)
    return out
card("ART.GEN", ["ART.GEN.*"], "Der Genitiv: Artikel", [
 V("A1", "Wem gehört etwas? Das zeigt der Genitiv. Der Artikel ändert sich: der wird des, die wird der, das wird des. Im Plural steht auch der.",
   "Fehler: das Auto der Chef. Richtig: das Auto des Chefs.", "Wem gehört das? des (m, n), der (f, Plural).",
   table=[["", "Nominativ", "Genitiv"], ["maskulin", "der Mann", "des Mannes"], ["feminin", "die Frau", "der Frau"], ["neutral", "das Kind", "des Kindes"], ["Plural", "die Kinder", "der Kinder"]],
   examples=["Das ist das Auto **des Chefs**.", "Die Tasche **der Frau** ist rot."]),
 V("B1", "Der Genitiv zeigt Besitz oder Zugehörigkeit: die Farbe des Autos. Er steht auch nach den Präpositionen wegen, trotz, während und statt. In der gesprochenen Sprache hört man nach wegen und trotz oft den Dativ (wegen dem Wetter); in geschriebenen und formalen Texten gilt der Genitiv. Der Artikel ist des (maskulin, neutral) und der (feminin, Plural). Maskuline und neutrale Nomen bekommen meistens -s oder -es.",
   "Fehler: Wegen dem Wetter bleiben wir zu Hause. Richtig: Wegen des Wetters bleiben wir zu Hause.", "des (m, n) und der (f, Plural), dazu oft -s am Nomen.",
   table=[["", "bestimmt", "unbestimmt", "dieser-Wort"], ["maskulin", "des Chefs", "eines Chefs", "dieses Chefs"], ["feminin", "der Chefin", "einer Chefin", "dieser Chefin"], ["neutral", "des Teams", "eines Teams", "dieses Teams"], ["Plural", "der Chefs", "keiner Chefs", "dieser Chefs"]],
   examples=["Die Farbe **des Autos** gefällt mir nicht.", "Wegen **der Verspätung** beginnt die Besprechung später.", "Trotz **des Regens** gehen wir spazieren."]),
 V("B2", "Weitere Präpositionen mit Genitiv: aufgrund, innerhalb, außerhalb, angesichts, anlässlich, infolge, mithilfe, mittels, zugunsten, hinsichtlich, bezüglich, binnen. In der gesprochenen Sprache hört man nach „wegen“ und „trotz“ oft den Dativ. In geschriebenen und formalen Texten gilt der Genitiv.",
   "Fehler: Aufgrund dem Stau kommen wir später. Richtig: Aufgrund des Staus kommen wir später.", "Formale Präposition? Dann meistens Genitiv.",
   examples=["**Innerhalb der Frist** muss der Antrag eingehen.", "**Angesichts der hohen Nachfrage** steigen die Preise.", "Bezüglich **des Datenschutzes** bitten wir um Ihre Einwilligung."]),
], art_gen_patterns())

# ------------------------------------------------------------------ ADJ.WEAK
ADJ_NOTES = [
 P("strong_for_weak", dict(word_class="adj", decl="weak"), dict(word_class="adj", decl="strong"),
   "„{given}“ hat die Endung für ein Adjektiv ohne Artikel. Hier steht aber ein Artikel vor dem Adjektiv. Richtig: „{expected}“.", "Starke statt schwache Endung"),
 P("e_for_en", dict(word_class="adj", ending="en"), dict(word_class="adj", ending="e"),
   "Du hast die Endung -e geschrieben. -e steht nur im Nominativ Singular und im Akkusativ feminin/neutral. Hier ({case_expected_de}, {gn_de}) braucht das Adjektiv -en: „{expected}“.", "-e statt -en"),
 P("en_for_e", dict(word_class="adj", ending="e"), dict(word_class="adj", ending="en"),
   "Du hast die Endung -en geschrieben. Im Nominativ Singular und im Akkusativ feminin/neutral steht immer -e. Hier ({case_expected_de}, {gn_de}): „{expected}“.", "-en statt -e"),
 P("bare_adj", dict(word_class="adj"), dict(word_class="adj", typed="bare_adjective"),
   "Das Adjektiv braucht eine Endung. Richtig: „{expected}“ ({case_expected_de}, {gn_de}).", "Endung fehlt"),
]
card("ADJ.WEAK", ["ADJ.*.WEAK"], "Adjektivendungen nach der, die, das", [
 V("A1", "Das Adjektiv steht zwischen Artikel und Nomen. Es bekommt eine Endung. Nach „der, die, das“ ist die Endung -e oder -en.",
   "Fehler: der klein Mann. Richtig: der kleine Mann.", "Nach der, die, das: -e oder -en.",
   table=[["", "Nominativ", "Akkusativ", "Dativ"], ["maskulin", "der kleine Mann", "den kleinen Mann", "dem kleinen Mann"], ["feminin", "die kleine Frau", "die kleine Frau", "der kleinen Frau"], ["neutral", "das kleine Kind", "das kleine Kind", "dem kleinen Kind"], ["Plural", "die kleinen Kinder", "die kleinen Kinder", "den kleinen Kindern"]],
   examples=["Der **kleine** Mann arbeitet hier.", "Ich sehe den **kleinen** Mann."]),
 V("A2", "Nach dem bestimmten Artikel (der, die, das, dieser, jeder, welcher) steht -e im Nominativ Singular und im Akkusativ feminin und neutral. Alle anderen Formen haben -en. Das sind nur fünf Stellen mit -e.",
   "Fehler: Wir kaufen den neue Drucker. Richtig: Wir kaufen den neuen Drucker.", "Nur fünf Stellen mit -e: Nominativ (m, f, n), Akkusativ (f, n). Sonst -en.",
   table=[["", "maskulin", "feminin", "neutral", "Plural"], ["Nominativ", "der neue Drucker", "die neue Software", "das neue Handy", "die neuen Geräte"], ["Akkusativ", "den neuen Drucker", "die neue Software", "das neue Handy", "die neuen Geräte"], ["Dativ", "dem neuen Drucker", "der neuen Software", "dem neuen Handy", "den neuen Geräten"], ["Genitiv", "des neuen Druckers", "der neuen Software", "des neuen Handys", "der neuen Geräte"]],
   examples=["Wir testen **die neue** Software.", "Sie arbeitet mit **dem neuen** Programm.", "Das ist der Plan **des jungen** Teams."]),
 V("B1", "Nach Possessivartikeln (mein, dein, sein ...) und nach „kein“ im Plural gilt dieselbe Regel wie nach „die“: meine neuen Kollegen, keine guten Ideen. Mehrere Adjektive hintereinander bekommen dieselbe Endung: der neue, große Bildschirm.",
   "Fehler: mit meinen neue Kollegen. Richtig: mit meinen neuen Kollegen.", "Mehrere Adjektive: alle mit derselben Endung.",
   examples=["Ich helfe **meinen neuen** Kollegen.", "Wir besuchen **den neuen, großen** Standort.", "Sie freut sich über **keine schlechten** Nachrichten."]),
], ADJ_NOTES)

# ------------------------------------------------------------------ ADJ.MIXED
card("ADJ.MIXED", ["ADJ.*.MIXED"], "Adjektivendungen nach ein, kein, mein", [
 V("A1", "Nach „ein“ hat der Artikel im Maskulin und Neutral keine Endung: ein Mann, ein Kind. Dann zeigt das Adjektiv die Endung: ein kleiner Mann, ein kleines Kind.",
   "Fehler: ein neue Auto. Richtig: ein neues Auto.", "ein + m: -er. ein + n: -es.",
   table=[["", "Nominativ", "Akkusativ"], ["maskulin", "ein kleiner Mann", "einen kleinen Mann"], ["feminin", "eine kleine Frau", "eine kleine Frau"], ["neutral", "ein kleines Kind", "ein kleines Kind"]],
   examples=["Das ist **ein neuer** Computer.", "Wir kaufen **ein neues** Auto."]),
 V("B1", "Das gilt auch für „kein“ und für „mein, dein, sein, ihr, unser, euer, Ihr“. Nur im Nominativ maskulin (-er) und im Nominativ und Akkusativ neutral (-es) zeigt das Adjektiv die Endung. Sonst gelten dieselben Endungen wie nach „der, die, das“: -e oder -en.",
   "Fehler: Das ist mein neu Laptop. Richtig: Das ist mein neuer Laptop.", "Kein Ende am Artikel? Dann zeigt das Adjektiv: -er, -es.",
   examples=["Das ist **kein guter** Vorschlag.", "Dort steht **unser altes** Büro.", "Ich habe **meinen alten** Laptop dabei."]),
], [
 P("weak_for_mixed", dict(word_class="adj", decl="mixed"), dict(word_class="adj", decl="weak"),
   "Nach „ein“, „kein“ oder „mein“ hat der Artikel hier keine Endung. Dann zeigt das Adjektiv das Genus. Wie bei „der“: -er (ein freundlicher Kollege). Wie bei „das“: -es (ein neues Handy). Richtig: „{expected}“.", "-e statt -er/-es"),
 P("bare_adj_mixed", dict(word_class="adj", decl="mixed"), dict(word_class="adj", typed="bare_adjective"),
   "Das Adjektiv braucht eine Endung. Richtig: „{expected}“ ({case_expected_de}, {gn_de}).", "Endung fehlt"),
 P("strong_for_mixed", dict(word_class="adj", decl="mixed"), dict(word_class="adj", decl="strong"),
   "„{given}“ passt zu einem Adjektiv ohne Artikel. Hier steht ein Artikel vor dem Adjektiv. Richtig: „{expected}“.", "Falsche Endung"),
])

# ------------------------------------------------------------------ ADJ.STRONG
card("ADJ.STRONG", ["ADJ.*.STRONG"], "Adjektivendungen ohne Artikel", [
 V("A1", "Manchmal steht kein Artikel vor dem Adjektiv. Dann zeigt das Adjektiv selbst die Endung. Beispiele: guter Kaffee, gute Milch, gutes Brot.",
   "Fehler: Ich trinke kalt Wasser. Richtig: Ich trinke kaltes Wasser.", "Kein Artikel? Dann hat das Adjektiv die Endung.",
   table=[["", "Nominativ"], ["maskulin", "frischer Kaffee"], ["feminin", "frische Milch"], ["neutral", "frisches Brot"], ["Plural", "frische Brötchen"]],
   examples=["Ich esse **frisches** Obst.", "Wir trinken **heißen** Tee."]),
 V("B1", "Ohne Artikel trägt das Adjektiv die Endung des Artikels: -er, -e, -es, -em, -er, -en. Nur im Genitiv Singular (maskulin, neutral) steht -en, denn das Nomen hat schon -s.",
   "Fehler: mit warm Milch. Richtig: mit warmer Milch.", "Ohne Artikel wie der Artikel: -er, -e, -es, -em, -en.",
   table=[["", "maskulin", "feminin", "neutral", "Plural"], ["Nominativ", "guter Kaffee", "gute Milch", "gutes Brot", "gute Brötchen"], ["Akkusativ", "guten Kaffee", "gute Milch", "gutes Brot", "gute Brötchen"], ["Dativ", "gutem Kaffee", "guter Milch", "gutem Brot", "guten Brötchen"], ["Genitiv", "guten Kaffees", "guter Milch", "guten Brotes", "guter Brötchen"]],
   examples=["Bei **starkem** Fieber bleibe ich zu Hause.", "Wir suchen **motivierte** Mitarbeiter.", "Trotz **großer** Unterstützung verliert die Partei."]),
 V("B2", "Auch nach Wörtern ohne Endung steht die starke Endung: nach Zahlen und Mengen (zwei, drei, viele, wenige, einige, mehrere, etwas, genug) und nach Mengenangaben (ein Glas kaltes Wasser, eine Tasse heißer Tee). Nach „alle“ und „beide“ gilt die schwache Endung: alle neuen Kunden.",
   "Fehler: viele neuen Kunden. Richtig: viele neue Kunden.", "viele, einige, mehrere, wenige: starke Endung. alle, beide: schwache Endung.",
   examples=["Wir haben **viele neue** Kunden.", "Es gibt **mehrere große** Projekte.", "Im Meeting waren **einige junge** Kolleginnen."]),
], [
 P("weak_for_strong", dict(word_class="adj", decl="strong"), dict(word_class="adj", decl="weak"),
   "Hier steht kein Artikel. Dann zeigt das Adjektiv den Kasus: „{expected}“ ({case_expected_de}, {gn_de}).", "Schwache statt starke Endung"),
 P("bare_adj_strong", dict(word_class="adj", decl="strong"), dict(word_class="adj", typed="bare_adjective"),
   "Das Adjektiv braucht eine Endung. Richtig: „{expected}“ ({case_expected_de}, {gn_de}).", "Endung fehlt"),
 P("wrong_strong_ending", dict(word_class="adj", decl="strong"), dict(word_class="adj", decl="strong"),
   "Das Adjektiv ohne Artikel hat die Endung wie der Artikel. Hier: {case_expected_de}, {gn_de}. Richtig: „{expected}“.", "Falsche starke Endung"),
])

# ------------------------------------------------------------------ PRON.PERS.NOM
def pron_case_patterns(pt, exp_case, given_cases):
    names = dict(nom="Nominativ", akk="Akkusativ", dat="Dativ", gen="Genitiv")
    out = []
    for g in given_cases:
        out.append(P(f"{g}_for_{exp_case}", dict(word_class="pron", pron_type=pt, case=exp_case), dict(word_class="pron", case=g),
                     "„{given}“ gehört zum {case_given_de}. {trigger_de} Hier braucht man den {case_expected_de}: „{expected}“.", f"{names[g]} statt {names[exp_case]}"))
    out.append(P(f"wrong_form_{exp_case}", dict(word_class="pron", pron_type=pt, case=exp_case), dict(word_class="pron", pron_type=pt, case=exp_case),
                 "Der Kasus stimmt. Aber das Wort „{lemma}“ braucht hier die Form „{expected}“.", "Falsche Person"))
    return out
card("PRON.PERS.NOM", ["PRON.PERS.NOM.*"], "Personalpronomen im Nominativ", [
 V("A1", "Wer macht etwas? Diese Wörter sind: ich, du, er, sie, es, wir, ihr, sie. „Sie“ groß geschrieben ist höflich.",
   "Fehler: Mich arbeite im Büro. Richtig: Ich arbeite im Büro.", "ich, du, er/sie/es, wir, ihr, sie, Sie.",
   table=[["", "Singular", "Plural"], ["1. Person", "ich", "wir"], ["2. Person", "du", "ihr"], ["3. Person", "er / sie / es", "sie"], ["höflich", "Sie", "Sie"]],
   examples=["**Ich** arbeite im Büro.", "**Wir** wohnen in Köln."]),
 V("A2", "Das Pronomen steht für ein Nomen. Das Genus entscheidet: der Drucker ist er, die Software ist sie, das Programm ist es. „Sie“ kann drei Dinge sein: sie (eine Frau), sie (mehrere) oder Sie (höflich). Das Verb zeigt den Unterschied: sie arbeitet, sie arbeiten, Sie arbeiten.",
   "Fehler: Der Drucker ist neu. Sie funktioniert gut. Richtig: Er funktioniert gut.", "der → er, die → sie, das → es, die (Plural) → sie.",
   examples=["Der Drucker ist neu. **Er** funktioniert gut.", "Die Kollegin ist krank. **Sie** bleibt zu Hause.", "Frau Weber, arbeiten **Sie** heute im Büro?"]),
], pron_case_patterns("personal", "nom", ["akk", "dat"]))

# ------------------------------------------------------------------ PRON.PERS.AKK
card("PRON.PERS.AKK", ["PRON.PERS.AKK.*"], "Personalpronomen im Akkusativ", [
 V("A1", "Wen oder was? Das Pronomen im Akkusativ ist das Objekt. Nur bei ich, du, er, wir und ihr ändert sich das Wort.",
   "Fehler: Ich sehe er. Richtig: Ich sehe ihn.", "mich, dich, ihn, sie, es, uns, euch, sie, Sie.",
   table=[["Nominativ", "Akkusativ"], ["ich", "mich"], ["du", "dich"], ["er", "ihn"], ["sie", "sie"], ["es", "es"], ["wir", "uns"], ["ihr", "euch"], ["sie (Plural)", "sie"], ["Sie", "Sie"]],
   examples=["Der Chef ruft **mich** an.", "Ich sehe **ihn**."]),
 V("A2", "Das Pronomen im Akkusativ ersetzt ein Nomen im Akkusativ: Ich kenne den Kollegen. Ich kenne ihn. Das Genus des Nomens entscheidet: der Drucker → ihn, die Rechnung → sie, das Angebot → es.",
   "Fehler: Wir brauchen den Drucker. Wir brauchen es. Richtig: Wir brauchen ihn.", "den → ihn, die → sie, das → es, die (Plural) → sie.",
   examples=["Wir brauchen den Drucker. Wir brauchen **ihn**.", "Ich kenne die neue Kollegin. Ich kenne **sie**.", "Wir rufen **Sie** morgen an, Frau Weber."]),
], pron_case_patterns("personal", "akk", ["nom", "dat"]))

# ------------------------------------------------------------------ PRON.PERS.DAT
card("PRON.PERS.DAT", ["PRON.PERS.DAT.*"], "Personalpronomen im Dativ", [
 V("A1", "Wem gebe ich etwas? Wem helfe ich? Die Person steht im Dativ.",
   "Fehler: Ich helfe ihn. Richtig: Ich helfe ihm.", "mir, dir, ihm, ihr, ihm, uns, euch, ihnen, Ihnen.",
   table=[["Nominativ", "Dativ"], ["ich", "mir"], ["du", "dir"], ["er", "ihm"], ["sie", "ihr"], ["es", "ihm"], ["wir", "uns"], ["ihr", "euch"], ["sie (Plural)", "ihnen"], ["Sie", "Ihnen"]],
   examples=["Kannst du **mir** helfen?", "Ich gebe **ihm** das Buch."]),
 V("A2", "Der Dativ steht nach Verben wie helfen, danken, gehören, gefallen, schmecken, passen, antworten und gratulieren. Auch bei geben, schicken und zeigen steht die Person im Dativ. „Uns“ und „euch“ sind im Akkusativ und im Dativ gleich.",
   "Fehler: Das Essen schmeckt mich gut. Richtig: Das Essen schmeckt mir gut.", "Bei helfen, danken, gehören, gefallen, schmecken: immer Dativ.",
   examples=["Die Jacke gehört **ihr**.", "Das Essen schmeckt **uns** gut.", "Wir danken **Ihnen** für die Hilfe."]),
], pron_case_patterns("personal", "dat", ["nom", "akk"]))

# ------------------------------------------------------------------ PRON.PERS.GEN
card("PRON.PERS.GEN", ["PRON.PERS.GEN.*"], "Personalpronomen im Genitiv", [
 V("A1", "Diese Formen sind sehr selten. Du brauchst sie noch nicht.",
   "Du siehst diese Formen später.", "Später lernen: meiner, deiner, seiner, ihrer.",
   table=[["Nominativ", "Genitiv"], ["ich", "meiner"], ["du", "deiner"], ["er", "seiner"], ["sie", "ihrer"], ["es", "seiner"], ["wir", "unser"], ["ihr", "euer"], ["sie (Plural)", "ihrer"], ["Sie", "Ihrer"]]),
 V("C1", "Der Genitiv der Personalpronomen steht nur nach wenigen Verben, zum Beispiel gedenken und bedürfen. Er klingt formal oder veraltet. Im Alltag sagt man: Wir denken an ihn. Das Team braucht dich.",
   "Fehler: Das Team bedarf dich. Richtig: Das Team bedarf deiner.", "gedenken, bedürfen: Genitiv (seiner, ihrer, deiner).",
   examples=["Wir gedenken **seiner** mit Respekt.", "Das Team bedarf **deiner**.", "Der Verein gedenkt **ihrer** jedes Jahr."]),
], pron_case_patterns("personal", "gen", ["akk", "dat"]))


# ------------------------------------------------------------------ WO.NEBENSATZ / WO.HAUPTSATZ (word order; the whole clause is right or wrong,
# so the patterns are never matched by a word: the feedback shows the right order and the card's rule)
WO_P = [P("order_wrong", dict(word_class="syntax"), dict(word_class="syntax"), "Die Wörter stehen nicht richtig. Richtig: „{expected}“.", "Falsche Wortstellung")]
card("WO.NEBENSATZ", ["WO.NS.*"], "Nebensatz: Das Verb steht am Ende", [
 V("A1", "Nach „weil“, „dass“ und „wenn“ steht das Verb am Ende. Ich bin müde, weil ich krank bin.",
   "Fehler: …, weil ich bin krank. Richtig: …, weil ich krank bin.", "weil, dass, wenn: das Verb am Ende.",
   examples=["Ich glaube, dass das richtig **ist**.", "Ich trinke Kaffee, wenn ich müde **bin**."]),
 V("B1", "Ein Nebensatz beginnt mit einer Konjunktion (dass, weil, wenn, ob, obwohl, bis, damit, sobald) oder mit einem Fragewort (warum, wie, wann, wo, was, wer). Das konjugierte Verb steht ganz am Ende. Gibt es zwei Verben (Modalverb, Perfekt, Passiv), steht das konjugierte Verb nach dem Infinitiv oder Partizip: …, dass wir das ändern müssen. …, weil er gelöscht wurde. Auch der Relativsatz ist ein Nebensatz: der Kollege, der morgen kommt.",
   "Fehler: Ich weiß nicht, warum benutzen wir das. Richtig: Ich weiß nicht, warum wir das benutzen.", "Nebensatz: Subjekt gleich nach dem Einleitewort, das konjugierte Verb ganz hinten.",
   table=[["Einleitung", "Subjekt", "Mitte", "Verb(en) am Ende"], ["weil", "ich", "krank", "bin"], ["warum", "wir", "das überhaupt", "benutzen"], ["dass", "wir", "das", "ändern müssen"], ["ob", "der Student", "", "eingebucht wurde"]],
   examples=["Ich weiß nicht, warum wir das überhaupt **benutzen**.", "Er sagt, dass er den Termin vergessen **hat**.", "Wir prüfen, ob der Student eingebucht **wurde**."]),
], WO_P)
card("WO.HAUPTSATZ", ["WO.V2.*", "WO.KLAMMER"], "Hauptsatz: Das Verb an zweiter Stelle", [
 V("A1", "Das Verb steht immer auf Platz zwei. Heute trinke ich Kaffee. Das Subjekt kommt dann nach dem Verb.",
   "Fehler: Heute ich trinke Kaffee. Richtig: Heute trinke ich Kaffee.", "Das Verb ist immer auf Platz zwei.",
   examples=["Heute **trinke** ich Kaffee.", "Morgen **arbeite** ich."]),
 V("B1", "Das konjugierte Verb steht an zweiter Stelle, auch nach einem ganzen Nebensatz am Anfang: Wenn es regnet, bleiben wir zu Hause. Der zweite Teil des Verbs steht ganz am Ende (Satzklammer): die Vorsilbe (Ich rufe dich an), der Infinitiv nach einem Modalverb (Wir müssen die Schicht verschieben) oder das Partizip im Perfekt (Wir haben den Auftrag storniert).",
   "Fehler: Wenn es regnet, wir bleiben zu Hause. Richtig: Wenn es regnet, bleiben wir zu Hause.", "Verb auf Platz 2, Vorsilbe, Infinitiv, Partizip ans Ende.",
   table=[["Platz 1", "Verb (Platz 2)", "Mitte", "Ende"], ["Wenn es regnet,", "bleiben", "wir zu Hause", ""], ["Wir", "fangen", "morgen", "an"], ["Wir", "müssen", "die Schicht", "verschieben"], ["Wir", "haben", "den Auftrag", "storniert"]],
   examples=["Wenn es regnet, **bleiben** wir zu Hause.", "Wir **fangen** morgen **an**.", "Wir **haben** den Auftrag **storniert**."]),
], WO_P)

card("WO.FRAGE", ["WO.FRAGE.*"], "Fragen: Wo steht das Verb?", [
 V("A1", "Frage ohne „wann“, „wo“, „was“: Das Verb steht auf Platz 1. Frage mit „wann“, „wo“, „was“: Das Verb steht auf Platz 2. Der zweite Teil vom Verb steht am Ende.",
   "Fehler: Wann du kommst? Richtig: Wann kommst du?", "Frage: Verb auf Platz 1, nach „wann“ auf Platz 2.",
   table=[["Platz 1", "Verb", "Mitte", "Ende"], ["", "Kommst", "du morgen", ""], ["Wann", "kommst", "du", ""], ["Wann", "fängt", "der Kurs", "an"], ["", "Hast", "du das Ticket", "gebucht"]],
   examples=["**Kommst** du morgen?", "Wann **kommst** du?", "Was **machst** du am Wochenende?"]),
], WO_P)
card("WO.MITTELFELD", ["WO.NICHT", "WO.MF.*"], "Die Mitte des Satzes: nicht, Pronomen, Zeit vor Ort", [
 V("A1", "„nicht“ steht spät im Satz. Es steht nach „ihn“, „es“ und nach „heute“. Es steht vor dem zweiten Verb und vor „in Köln“.",
   "Fehler: Ich kann nicht heute kommen. Richtig: Ich kann heute nicht kommen.", "nicht: nach „ihn“ und „heute“, vor dem Ende.",
   examples=["Ich mag ihn **nicht**.", "Ich kann heute **nicht** kommen.", "Wir fahren **nicht** nach Berlin."]),
 V("A2", "„nicht“ verneint den ganzen Satz und steht möglichst weit hinten: nach dem Objekt (Ich kenne ihn nicht) und nach der Zeitangabe, aber vor dem zweiten Verbteil (Ich kann heute nicht kommen) und vor Präposition + Nomen, Adjektiv oder Ort (Ich wohne nicht in Köln. Das ist nicht schlimm).",
   "Fehler: Ich kann nicht heute kommen. Richtig: Ich kann heute nicht kommen.", "nicht: nach Objekt und Zeit, vor dem Ende des Satzes.",
   examples=["Ich kenne ihn **nicht**.", "Ich wohne **nicht** in Köln.", "Das ist **nicht** schlimm."]),
 V("B1", "In der Mitte des Satzes gilt: Pronomen kommen zuerst (Ich gebe es dir), Akkusativ-Pronomen vor Dativ-Pronomen. Zwei Nomen: Dativ vor Akkusativ (Ich gebe dem Kunden die Rechnung). Angaben: Zeit, dann Grund oder Art, dann Ort (Ich fahre morgen mit dem Zug nach Berlin).",
   "Fehler: Ich gebe dir es morgen. Richtig: Ich gebe es dir morgen.", "Pronomen zuerst; Zeit – Art – Ort.",
   table=[["Verb", "Pronomen", "Zeit", "Art", "Ort", "Ende"], ["fahre", "", "morgen", "mit dem Zug", "nach Berlin", ""], ["gebe", "es dir", "morgen", "", "", ""], ["habe", "ihn", "gestern", "zufällig", "im Büro", "gesehen"]],
   examples=["Ich gebe **es dir** morgen.", "Wir fahren **morgen mit dem Zug nach Berlin**.", "Ich habe **ihn gestern im Büro** gesehen."]),
], WO_P)
card("WO.INFINITIV", ["WO.INF.*"], "Infinitiv: zu + Infinitiv, zwei Infinitive am Ende", [
 V("A1", "Mit „zu“ steht das Verb ganz am Ende. Ich habe keine Lust, heute zu kochen.",
   "Fehler: Ich habe keine Lust, zu kochen heute. Richtig: Ich habe keine Lust, heute zu kochen.", "zu + Verb: ganz am Ende.",
   examples=["Ich habe keine Lust, heute **zu kochen**.", "Es ist schön, hier **zu sein**."]),
 V("B1", "Nach Ausdrücken wie „Ich habe keine Lust“, „Es ist wichtig“, „Ich versuche“ steht zu + Infinitiv ganz am Ende: Es ist wichtig, pünktlich zu sein. Bei trennbaren Verben steht „zu“ in der Mitte: anzurufen. „um … zu“ sagt das Ziel: Ich lerne Deutsch, um in Köln zu arbeiten.",
   "Fehler: Ich habe keine Lust, zu kochen heute. Richtig: Ich habe keine Lust, heute zu kochen.", "zu + Infinitiv ganz ans Ende.",
   examples=["Ich habe keine Lust, heute **zu kochen**.", "Vergiss nicht, mich **anzurufen**.", "Ich spare, **um** ein Auto **zu kaufen**."]),
 V("B2", "Perfekt mit Modalverb: Statt des Partizips steht der Infinitiv des Modalverbs, zwei Infinitive am Ende (Ich habe nicht kommen können). Im Nebensatz steht „haben“ dann vor den beiden Infinitiven: …, dass er hat warten müssen.",
   "Fehler: Ich habe nicht kommen gekonnt. Richtig: Ich habe nicht kommen können.", "haben … Infinitiv + Modalverb-Infinitiv.",
   examples=["Ich habe nicht **kommen können**.", "Wir haben lange **warten müssen**.", "Es tut mir leid, dass ich **habe absagen müssen**."]),
], WO_P)

# ------------------------------------------------------------------ PREP.* (choosing the preposition; the article after it keeps its own card)
PREP_P = [P("prep_wrong", dict(word_class="prep"), dict(word_class="prep"), "Hier passt „{expected}“, nicht „{given}“.", "Falsche Präposition")]
card("PREP.ORT", ["PREP.ORT.*"], "Wo? Wohin? Woher?", [
 V("A1", "Wo bist du? Wohin gehst du? Woher kommst du? Jede Frage hat andere Wörter: „zu Hause“, „nach Hause“, „von zu Hause“.",
   "Fehler: Ich gehe zu Hause. Richtig: Ich gehe nach Hause.", "„zu Hause“ (wo), „nach Hause“ (wohin), „von zu Hause“ (woher).",
   table=[["", "Wo?", "Wohin?", "Woher?"], ["Haus", "zu Hause", "nach Hause", "von zu Hause"], ["Arzt", "beim Arzt", "zum Arzt", "vom Arzt"], ["Stadt / Land", "in Köln", "nach Köln", "aus Köln"], ["Kino", "im Kino", "ins Kino", "aus dem Kino"], ["Party", "auf der Party", "auf die Party", "von der Party"]],
   examples=["Ich bin **zu** Hause.", "Ich gehe **zum** Arzt.", "Sie kommt **aus** Spanien."]),
 V("A2", "Wo? (Ort): in, an, auf, bei + Dativ; zu Hause. Wohin? (Ziel): nach bei Städten, Ländern ohne Artikel und „nach Hause“; zu bei Personen und Orten wie Arzt, Bank, Bahnhof; in, an, auf + Akkusativ. Woher? aus (Stadt, Land, Gebäude), von (Person, Ort, Arbeit, zu Hause).",
   "Fehler: Ich fahre in Spanien. Richtig: Ich fahre nach Spanien.", "nach Köln, zum Arzt, in die Schweiz; aus Köln, vom Arzt.",
   table=[["", "Wo?", "Wohin?", "Woher?"], ["Land mit Artikel", "in der Schweiz", "in die Schweiz", "aus der Schweiz"], ["Geschäft", "beim Bäcker", "zum Bäcker", "vom Bäcker"], ["Strand / Meer", "am Strand", "ans Meer", "vom Strand"]],
   examples=["Wir fahren **in die** Schweiz.", "Er kommt gerade **vom** Bäcker.", "Ich arbeite heute **von zu** Hause."]),
], PREP_P)
card("PREP.ZEIT", ["PREP.ZEIT.*"], "Zeit: am, im, um, seit, vor, in …", [
 V("A1", "Für Tage sagt man „am“, für Monate „im“, für die Uhrzeit „um“.",
   "Fehler: im Montag. Richtig: am Montag.", "„am“ Tag, „im“ Monat, „um“ die Uhrzeit.",
   examples=["**Am** Montag beginnt der Kurs.", "**Im** Juli fahren wir weg.", "Der Zug fährt **um** acht Uhr."]),
 V("A2", "seit: begann in der Vergangenheit, dauert noch an (seit einem Jahr). vor: Zeitpunkt in der Vergangenheit (vor zwei Wochen). in: Zeitpunkt in der Zukunft (in einer Stunde). ab: von jetzt an (ab Montag). bis: Ende (bis Freitag). nach: danach (nach dem Essen). für: geplante Dauer (für zwei Wochen). Feste: zu Weihnachten. Aber: in der Nacht.",
   "Fehler: Ich wohne hier für drei Jahre. Richtig: Ich wohne hier seit drei Jahren.", "seit = es dauert noch; vor = schon vorbei; in = kommt noch.",
   examples=["Ich wohne **seit** drei Jahren in Köln.", "Er ist **vor** einer Woche angekommen.", "Wir sind **in** zehn Minuten da."]),
], PREP_P)
card("PREP.VERB", ["PREP.VERB.*"], "Verb + feste Präposition", [
 V("A1", "Viele Verben haben immer die gleiche Präposition. Lerne das Verb und die Präposition zusammen.",
   "Fehler: Ich warte für den Bus. Richtig: Ich warte auf den Bus.", "Verb und Präposition zusammen lernen: „warten auf“, „denken an“.",
   examples=["Ich warte **auf** den Bus.", "Wir freuen uns **auf** den Urlaub."]),
 V("A2", "Man lernt die Präposition zusammen mit dem Verb: warten auf + Akkusativ, denken an + Akkusativ, sich freuen auf (Zukunft) / über (jetzt, Vergangenheit), sich interessieren für, sich kümmern um, träumen von, teilnehmen an + Dativ, Angst haben vor, fragen nach.",
   "Fehler: Ich warte für den Bus. Richtig: Ich warte auf den Bus.", "Verb und Präposition zusammen lernen: warten auf, denken an, träumen von.",
   table=[["mit Akkusativ", "mit Dativ"], ["warten auf", "träumen von"], ["denken an", "teilnehmen an"], ["sich freuen auf / über", "Angst haben vor"], ["sich interessieren für", "fragen nach"], ["sich kümmern um", "sprechen mit"], ["sich ärgern über", "abhängen von"]],
   examples=["Ich warte **auf** den Bus.", "Sie träumt **von** einem Haus am Meer.", "Wir freuen uns **auf** den Urlaub."]),
], PREP_P)
card("PREP.PRONADV", ["PREP.DA"], "da- und wo-Wörter", [
 V("A1", "Für eine Sache sagt man oft „darauf“, „daran“ oder „dafür“. Für eine Person sagt man „auf ihn“.",
   "Fehler: Ich freue mich auf es. Richtig: Ich freue mich „darauf“.", "Sache: „darauf“. Person: „auf ihn“.",
   examples=["Ich warte **auf ihn**.", "Ich warte **auf den** Bus."]),
 V("B1", "Statt Präposition + Sache sagt man da + Präposition (darauf, daran, dafür, damit); beginnt die Präposition mit einem Vokal, steht ein r dazwischen (darauf, darüber). Fragen nach einer Sache: wo(r) + Präposition (Worauf wartest du?). Bei Personen bleiben Präposition + Pronomen: Ich warte auf ihn.",
   "Fehler: Ich freue mich auf es. Richtig: Ich freue mich darauf.", "Sache: darauf / worauf; Person: auf ihn / auf wen.",
   examples=["Ich freue mich **darauf**.", "**Worüber** sprecht ihr?", "Denk bitte **daran**!"]),
], PREP_P)

# ------------------------------------------------------------------ VERB.WERDEN
FORM_DE = dict(praes="Präsens", praet="Präteritum", konj2="Konjunktiv II", part_voll="das Partizip von „werden“ als Vollverb", part_passiv="das Partizip im Passiv")
def werden_patterns():
    out = []
    forms = ["praes", "praet", "konj2", "part_voll", "part_passiv"]
    for exp in forms:
        for giv in forms:
            if exp == giv and exp in ("part_voll", "part_passiv"): continue
            if exp == giv:
                out.append(P(f"person_for_{exp}", dict(word_class="verb", verb_form=exp), dict(word_class="verb", verb_form=giv),
                             "„{given}“ ist eine richtige Form von „werden“, passt aber nicht zum Subjekt. Hier braucht man „{expected}“.", "Falsche Person"))
            else:
                out.append(P(f"{giv}_for_{exp}", dict(word_class="verb", verb_form=exp), dict(word_class="verb", verb_form=giv),
                             "„{given}“ ist {form_given_de}. Hier braucht man aber {form_expected_de}: „{expected}“.", f"{FORM_DE[giv]} statt {FORM_DE[exp]}"))
    return out
card("VERB.WERDEN", ["VERB.WERDEN.*"], "werden: wird, wurde, würde, geworden, worden", [
 V("A1", "Mit „werden“ sagt man: etwas ändert sich. Ich werde müde. Er wird groß. Die Formen: ich werde, du wirst, er wird, wir werden, ihr werdet, sie werden.",
   "Fehler: Er werdet müde. Richtig: Er wird müde.", "ich werde, du wirst, er wird.",
   table=[["", "werden"], ["ich", "werde"], ["du", "wirst"], ["er / sie / es", "wird"], ["wir", "werden"], ["ihr", "werdet"], ["sie / Sie", "werden"]],
   examples=["Ich **werde** müde.", "Es **wird** kalt."]),
 V("A2", "Gegenwart: ich werde, er wird. Vergangenheit (Präteritum): ich wurde, wir wurden. Für das Perfekt mit „sein“ braucht man „geworden“: Er ist müde geworden. Nach „werden“ steht der Nominativ.",
   "Fehler: Gestern wird es kalt. Richtig: Gestern wurde es kalt.", "gestern, damals, letztes Jahr: wurde, wurden. Perfekt: ist … geworden.",
   table=[["", "Präsens", "Präteritum", "Perfekt"], ["ich", "werde", "wurde", "bin … geworden"], ["du", "wirst", "wurdest", "bist … geworden"], ["er / sie / es", "wird", "wurde", "ist … geworden"], ["wir / sie / Sie", "werden", "wurden", "sind … geworden"], ["ihr", "werdet", "wurdet", "seid … geworden"]],
   examples=["Gestern **wurde** es plötzlich kalt.", "Mein Sohn ist groß **geworden**.", "Morgen **werde** ich dreißig."]),
 V("B1", "Konjunktiv II: ich würde, du würdest, wir würden. Man sagt damit einen Wunsch, eine Bitte oder eine Möglichkeit, meistens nach „wenn … hätte/wäre“ oder „an deiner Stelle“. Im Passiv steht im Perfekt „worden“ (nicht „geworden“): Das Haus ist gebaut worden. „Geworden“ ist das Vollverb: Er ist Arzt geworden.",
   "Fehler: Das Haus ist gebaut geworden. Richtig: Das Haus ist gebaut worden.", "würde = Möglichkeit, wurde = Vergangenheit; mit Partizip II (gebaut) steht worden, ohne Partizip II steht geworden.",
   table=[["", "Form", "Wann?", "Beispiel"], ["Präteritum", "wurde, wurden", "Vergangenheit", "Gestern wurde es kalt."], ["Konjunktiv II", "würde, würden", "Wunsch, Möglichkeit", "Ich würde gern reisen."], ["Perfekt (Vollverb)", "geworden", "ist … geworden", "Es ist kalt geworden."], ["Perfekt (Passiv)", "worden", "Partizip II + worden", "Es ist gebaut worden."]],
   examples=["Wenn ich Zeit hätte, **würde** ich Sport machen.", "Der Vertrag ist gestern unterschrieben **worden**.", "Sie ist Chefin **geworden**."]),
], werden_patterns())

# ------------------------------------------------------------------ PRON.REFL.AKK
card("PRON.REFL.AKK", ["PRON.REFL.AKK.*"], "Reflexivpronomen im Akkusativ", [
 V("A1", "Einige Verben brauchen ein kleines Wort: mich, dich, sich, uns, euch. Das Wort zeigt auf die Person, die etwas macht.",
   "Fehler: Ich freue dich. Richtig: Ich freue mich.", "ich → mich, du → dich, er/sie/es → sich, wir → uns, ihr → euch.",
   table=[["", "Reflexivpronomen"], ["ich freue", "mich"], ["du freust", "dich"], ["er / sie / es freut", "sich"], ["wir freuen", "uns"], ["ihr freut", "euch"], ["sie / Sie freuen", "sich"]],
   examples=["Ich freue **mich** auf das Wochenende.", "Wir treffen **uns** um zehn Uhr."]),
 V("A2", "Bei reflexiven Verben (sich freuen, sich beeilen, sich treffen, sich anmelden, sich kümmern, sich bewerben) steht das Pronomen im Akkusativ. In der 3. Person und bei „Sie“ heißt es immer „sich“.",
   "Fehler: Der Chef freut ihn über den Erfolg. Richtig: Der Chef freut sich über den Erfolg.", "3. Person und Sie: immer „sich“.",
   examples=["Der Chef freut **sich** über den Erfolg.", "Ich muss **mich** beeilen.", "Haben Sie **sich** schon angemeldet?"]),
 V("B1", "Viele reflexive Verben haben eine feste Präposition: sich freuen auf oder über, sich ärgern über, sich kümmern um, sich bewerben um, sich beschweren über, sich entscheiden für. Das Reflexivpronomen bezieht sich immer auf das Subjekt des Satzes.",
   "Fehler: Du kümmerst mir um die Rechnung. Richtig: Du kümmerst dich um die Rechnung.", "Wer macht es? Wer ist auch das Objekt? Dann: mich, dich, sich.",
   examples=["Die Kunden beschweren **sich** über die Lieferung.", "Ich kümmere **mich** morgen um die Rechnung.", "Ihr solltet **euch** nach der Arbeit entspannen."]),
], [
 P("pers_for_refl", dict(word_class="pron", pron_type="reflexive", case="akk"), dict(word_class="pron", pron_type="personal", case="akk"),
   "„{given}“ ist ein Personalpronomen. Dieses Verb ist reflexiv. Dann braucht man „{expected}“.", "Personalpronomen statt Reflexivpronomen"),
 P("dat_for_refl_akk", dict(word_class="pron", pron_type="reflexive", case="akk"), dict(word_class="pron", pron_type="reflexive", case="dat"),
   "„{given}“ ist Dativ. Bei diesem Verb steht der Akkusativ: „{expected}“.", "Dativ statt Akkusativ"),
 P("wrong_person_refl", dict(word_class="pron", pron_type="reflexive", case="akk"), dict(word_class="pron", pron_type="reflexive", case="akk"),
   "Das Reflexivpronomen muss zum Subjekt passen. Hier braucht man „{expected}“.", "Falsche Person"),
])

# ------------------------------------------------------------------ PRON.REFL.DAT
card("PRON.REFL.DAT", ["PRON.REFL.DAT.*"], "Reflexivpronomen im Dativ", [
 V("A1", "Manchmal steht „mir“ oder „dir“ statt „mich“ oder „dich“. Das ist so, wenn im Satz schon ein Akkusativ steht.",
   "Fehler: Ich kaufe mich ein Buch. Richtig: Ich kaufe mir ein Buch.", "Schon ein Akkusativ im Satz? Dann: mir, dir.",
   table=[["", "Reflexivpronomen im Dativ"], ["ich kaufe", "mir ein Buch"], ["du kaufst", "dir ein Buch"], ["er / sie kauft", "sich ein Buch"], ["wir kaufen", "uns ein Buch"], ["ihr kauft", "euch ein Buch"], ["sie kaufen", "sich ein Buch"]],
   examples=["Ich kaufe **mir** ein Buch.", "Du kaufst **dir** einen Tisch."]),
 V("B1", "Das Reflexivpronomen steht im Dativ, wenn es schon ein Akkusativobjekt gibt: Ich merke mir den Termin. Nur bei „ich“ und „du“ sieht man den Unterschied (mir, dir statt mich, dich). Typische Verben: sich merken, sich kaufen, sich ansehen, sich überlegen, sich wünschen, sich vorstellen, sich notieren, sich gönnen.",
   "Fehler: Ich merke mich den Termin. Richtig: Ich merke mir den Termin.", "Akkusativobjekt da? Dann Dativ: mir, dir.",
   examples=["Ich merke **mir** den Termin.", "Du solltest **dir** den Vertrag ansehen.", "Das Team wünscht **sich** mehr Zeit."]),
], [
 P("akk_for_refl_dat", dict(word_class="pron", pron_type="reflexive", case="dat"), dict(word_class="pron", pron_type="reflexive", case="akk"),
   "„{given}“ ist Akkusativ. Im Satz steht schon ein Akkusativobjekt. Dann steht das Pronomen im Dativ: „{expected}“.", "Akkusativ statt Dativ"),
 P("pers_for_refl_dat", dict(word_class="pron", pron_type="reflexive", case="dat"), dict(word_class="pron", pron_type="personal"),
   "„{given}“ ist ein Personalpronomen. Dieses Verb ist reflexiv. Dann braucht man „{expected}“.", "Personalpronomen statt Reflexivpronomen"),
 P("wrong_person_refl_dat", dict(word_class="pron", pron_type="reflexive", case="dat"), dict(word_class="pron", pron_type="reflexive", case="dat"),
   "Das Reflexivpronomen muss zum Subjekt passen. Hier braucht man „{expected}“.", "Falsche Person"),
])

# ------------------------------------------------------------------ PRON.REL
card("PRON.REL", ["PRON.REL.*"], "Das Relativpronomen", [
 V("A1", "Ein Relativpronomen macht aus zwei Sätzen einen Satz. Das ist der Mann. Der Mann arbeitet hier. Dann sagt man: Das ist der Mann, der hier arbeitet. Das Wort sieht aus wie der Artikel.",
   "Fehler: Das ist die Frau, der hier arbeitet. Richtig: Das ist die Frau, die hier arbeitet.", "Mann → der, Frau → die, Kind → das.",
   table=[["", "Nominativ", "Akkusativ"], ["maskulin", "der", "den"], ["feminin", "die", "die"], ["neutral", "das", "das"], ["Plural", "die", "die"]],
   examples=["Das ist der Mann, **der** hier arbeitet.", "Das ist die Frau, **die** ich kenne."]),
 V("B1", "Das Genus (maskulin, feminin, neutral) und der Numerus kommen vom Bezugswort. Der Kasus kommt vom Verb oder von der Präposition im Relativsatz. Im Dativ Plural heißt das Pronomen „denen“.",
   "Fehler: Der Kollege, den ich helfe, ist neu. Richtig: Der Kollege, dem ich helfe, ist neu (helfen: Dativ).", "Genus vom Bezugswort, Kasus vom Relativsatz.",
   table=[["", "maskulin", "feminin", "neutral", "Plural"], ["Nominativ", "der", "die", "das", "die"], ["Akkusativ", "den", "die", "das", "die"], ["Dativ", "dem", "der", "dem", "denen"], ["Genitiv", "dessen", "deren", "dessen", "deren"]],
   examples=["Der Kollege, **dem** ich helfe, ist neu.", "Die Kunden, **die** wir gestern besucht haben, sind zufrieden.", "Das Team, mit **dem** ich arbeite, ist super."]),
 V("B2", "Das Relativpronomen im Genitiv (dessen, deren) ersetzt einen Besitzer. Danach steht kein Artikel: der Kunde, dessen Vertrag ausläuft (nicht: dessen der Vertrag). Der Plural und das Femininum haben beide „deren“.",
   "Fehler: Die Kundin, dessen Vertrag ausläuft, ruft an. Richtig: Die Kundin, deren Vertrag ausläuft, ruft an.", "dessen: m, n. deren: f, Plural. Kein Artikel danach.",
   examples=["Der Kunde, **dessen** Vertrag Ende Mai ausläuft, ruft an.", "Die Kollegen, **deren** Büros im Erdgeschoss liegen, hören den Lärm.", "Das Unternehmen, **dessen** Produkte wir kaufen, sitzt in Hamburg."]),
], [
 P("case_for_rel_akk", dict(word_class="pron", pron_type="relative"), dict(word_class="pron", pron_type="relative"),
   "Das Bezugswort ist {gn_de}. Im Relativsatz braucht man den {case_expected_de}. {trigger_de} Richtig: „{expected}“.", "Falscher Kasus oder falsches Genus"),
 P("nom_for_rel_gen", dict(word_class="pron", pron_type="relative", case="gen"), dict(word_class="pron", pron_type="relative", case="nom"),
   "„{given}“ ist Nominativ. Hier zeigt das Wort, wem etwas gehört. Dann braucht man den Genitiv: „{expected}“.", "Nominativ statt Genitiv"),
 P("akk_for_rel_dat", dict(word_class="pron", pron_type="relative", case="dat"), dict(word_class="pron", pron_type="relative", case="akk"),
   "„{given}“ ist Akkusativ. Im Relativsatz steht der Dativ. {trigger_de} Richtig: „{expected}“.", "Akkusativ statt Dativ"),
 P("dat_for_rel_akk", dict(word_class="pron", pron_type="relative", case="akk"), dict(word_class="pron", pron_type="relative", case="dat"),
   "„{given}“ ist Dativ. Im Relativsatz steht der Akkusativ. {trigger_de} Richtig: „{expected}“.", "Dativ statt Akkusativ"),
 P("nom_for_rel_akk", dict(word_class="pron", pron_type="relative", case="akk"), dict(word_class="pron", pron_type="relative", case="nom"),
   "„{given}“ ist Nominativ. Im Relativsatz steht der Akkusativ. {trigger_de} Richtig: „{expected}“.", "Nominativ statt Akkusativ"),
])

# ------------------------------------------------------------------ PRON.POSS
card("PRON.POSS", ["PRON.POSS.*"], "Possessivpronomen ohne Nomen", [
 V("A1", "Manchmal steht das Wort ohne Nomen: Ist das dein Schlüssel? Nein, meiner. Dann hat das Wort die Endung vom Artikel: meiner, meine, meins.",
   "Fehler: Nein, mein liegt im Büro. Richtig: Nein, meiner liegt im Büro.", "Ohne Nomen: meiner, meine, meins.",
   table=[["", "maskulin", "feminin", "neutral", "Plural"], ["Nominativ", "meiner", "meine", "meins", "meine"], ["Akkusativ", "meinen", "meine", "meins", "meine"], ["Dativ", "meinem", "meiner", "meinem", "meinen"]]),
 V("B1", "Das Possessivpronomen steht allein und ersetzt Possessivartikel und Nomen. Es hat die Endungen des bestimmten Artikels: im Nominativ maskulin -er (mein Laptop, meiner) und im Nominativ und Akkusativ neutral -(e)s (mein Handy, meins oder meines). Dasselbe gilt für dein, sein, ihr, unser, euer, Ihr.",
   "Fehler: Mein Laptop ist kaputt. Darf ich deine benutzen? Richtig: Darf ich deinen benutzen? (der Laptop: maskulin, Akkusativ).", "Das Bezugswort bestimmt das Genus. Der Satz bestimmt den Kasus.",
   examples=["Ist das dein Schlüssel? – Nein, **meiner** liegt im Büro.", "Mein Handy ist leer. Kann ich **deins** nehmen?", "Du arbeitest mit deinem Laptop, ich arbeite mit **meinem**."]),
], [
 P("case_poss", dict(word_class="pron", pron_type="possessive"), dict(word_class="pron", pron_type="possessive"),
   "Das Wort steht für ein Nomen. Hier ist es {gn_de} im {case_expected_de}. Richtig: „{expected}“.", "Falsche Endung"),
 P("poss_article_for_pron", dict(word_class="pron", pron_type="possessive"), dict(word_class="art", det_type="poss"),
   "Das Nomen steht nicht im Satz. Dann braucht das Wort die Endung des Artikels: „{expected}“.", "Possessivartikel statt Possessivpronomen"),
])

# ------------------------------------------------------------------ PRON.DEM
card("PRON.DEM", ["PRON.DEM.*"], "Demonstrativpronomen: der, die, das allein", [
 V("A1", "„Der, die, das“ stehen manchmal ohne Nomen. Sie stehen für ein Nomen: Ich kenne den Mann. Den kenne ich. Das Wort sieht aus wie der Artikel.",
   "Fehler: Den Mann? Der kenne ich. Richtig: Den Mann? Den kenne ich.", "Das Wort sieht aus wie der Artikel: der, die, das, den, dem.",
   table=[["", "maskulin", "feminin", "neutral", "Plural"], ["Nominativ", "der", "die", "das", "die"], ["Akkusativ", "den", "die", "das", "die"], ["Dativ", "dem", "der", "dem", "denen"]]),
 V("B1", "Das Demonstrativpronomen zeigt auf eine Person oder Sache, über die man schon spricht. Es hat die Formen des Artikels. Nur im Dativ Plural heißt es „denen“ (nicht „den“).",
   "Fehler: Die Kunden? Mit den arbeite ich gern. Richtig: Die Kunden? Mit denen arbeite ich gern.", "Dativ Plural allein: denen.",
   examples=["Kennst du den neuen Kollegen? – Ja, **der** ist sehr nett.", "Das Angebot? **Das** nehmen wir.", "Das Telefon? Mit **dem** gibt es immer Probleme."]),
 V("B2", "Im Genitiv heißt das Pronomen dessen (maskulin, neutral) oder deren (feminin, Plural). Es zeigt auf das zuletzt genannte Nomen. „Sein“ und „ihr“ zeigen dagegen auf das Subjekt. Beispiel: Der Chef lobt den Kollegen und dessen Arbeit.",
   "Unklar: Der Chef lobt den Kollegen und seine Arbeit (die Arbeit des Chefs). Klar: Der Chef lobt den Kollegen und dessen Arbeit.", "dessen: m, n. deren: f, Plural.",
   examples=["Herr Weber und **dessen** Team sind heute nicht da.", "Frau Weber und **deren** Team sind heute nicht da."]),
], [
 P("case_dem", dict(word_class="pron", pron_type="demonstrative"), dict(word_class="pron", pron_type="demonstrative"),
   "Das Bezugswort ist {gn_de}. Hier braucht man den {case_expected_de}. {trigger_de} Richtig: „{expected}“.", "Falscher Kasus oder falsches Genus"),
 P("art_for_dem", dict(word_class="pron", pron_type="demonstrative"), dict(word_class="art"),
   "„{given}“ passt, wenn danach ein Nomen kommt. Hier steht das Wort aber ohne Nomen. Richtig: „{expected}“.", "Artikelform statt Pronomenform"),
])

# ------------------------------------------------------------------ PRON.INT
card("PRON.INT", ["PRON.INT.*"], "Fragewort wer: wer, wen, wem, wessen", [
 V("A1", "„wer“ ist die Frage nach einer Person. Die Form ändert sich wie beim Artikel: wer (Subjekt, Nominativ), wen (Akkusativ), wem (Dativ). Was braucht das Verb oder die Präposition?",
   "Fehler: Wer siehst du? Richtig: Wen siehst du? („sehen“ braucht den Akkusativ.)", "Wie beim Artikel: der → wer, den → wen, dem → wem.",
   table=[["Kasus", "Frage", "Antwort"], ["Nominativ", "wer", "der Kollege"], ["Akkusativ", "wen", "den Kollegen"], ["Dativ", "wem", "dem Kollegen"]]),
 V("B1", "„wer“ fragt nach dem Subjekt, „wen“ nach dem Akkusativobjekt, „wem“ nach dem Dativobjekt. Nach einer Präposition steht der Kasus der Präposition: für wen, mit wem. Nach dem Besitzer fragt man im Alltag mit „wem“: Wem gehört die Jacke?",
   "Fehler: Mit wen fährst du? Richtig: Mit wem fährst du? („mit“ verlangt immer den Dativ.)", "Antworte im Kopf mit „der/den/dem Kollege(n)“: Die Endung des Artikels ist die Endung des Fragewortes.",
   examples=["**Wer** hat angerufen?", "**Wen** lädst du ein?", "Mit **wem** sprichst du?", "**Wem** gehört die Jacke?"]),
 V("C1", "„wessen“ ist der Genitiv von „wer“ und fragt nach dem Besitzer. Man findet es vor allem in geschriebener, formeller Sprache (Behörden, Nachrichten). Im Alltag sagt man: Wem gehört …?",
   "Fehler: Die Polizei will wissen, wem Auto vor der Einfahrt steht. Richtig: …, wessen Auto vor der Einfahrt steht.", "wessen + Nomen = wem gehört …?",
   examples=["Die Polizei will wissen, **wessen** Auto vor der Einfahrt steht.", "Die Jury entscheidet, **wessen** Film den Preis bekommt."]),
], [
 P("case_int", dict(word_class="pron", pron_type="interrogative"), dict(word_class="pron", pron_type="interrogative"),
   "„{given}“ gehört zum {case_given_de}. {trigger_de} Hier braucht man den {case_expected_de}: „{expected}“.", "Falscher Kasus"),
])

# ------------------------------------------------------------------ PRON.INDEF
card("PRON.INDEF", ["PRON.INDEF.*"], "man, jemand, niemand, einer, keiner", [
 V("A1", "„jemand“ und „niemand“ bekommen im Akkusativ -en und im Dativ -em: Ich kenne jemanden. Ich helfe niemandem. „einer“ und „keiner“ stehen für ein Nomen und haben sein Genus: Hast du einen Stift? Ja, ich habe einen. Nein, ich habe keinen.",
   "Fehler: Hast du ein Ladekabel? Ja, ich habe ein. Richtig: Ja, ich habe eins.", "Ohne Nomen sehen die Formen aus wie der Artikel: einer, eine, eins.",
   table=[["", "maskulin", "feminin", "neutral", "Plural"], ["Nominativ", "einer / keiner", "eine / keine", "eins / keins", "welche / keine"], ["Akkusativ", "einen / keinen", "eine / keine", "eins / keins", "welche / keine"], ["Dativ", "einem / keinem", "einer / keiner", "einem / keinem", "– / keinen"]]),
 V("B1", "„man“ gibt es nur im Nominativ. Im Akkusativ sagt man „einen“, im Dativ „einem“: Das macht einen müde. Das kann einem passieren. Bei „jemand“ und „niemand“ hört man in der gesprochenen Sprache auch die Form ohne Endung (Ich kenne jemand), geschrieben ist -en und -em besser.",
   "Fehler: Das macht man müde. Richtig: Das macht einen müde.", "man → einen → einem.",
   table=[["", "man", "jemand", "niemand"], ["Nominativ", "man", "jemand", "niemand"], ["Akkusativ", "einen", "jemanden", "niemanden"], ["Dativ", "einem", "jemandem", "niemandem"]],
   examples=["Der Lärm macht **einen** verrückt.", "So etwas kann **einem** passieren.", "Ich habe **niemanden** gesehen.", "Hast du **eins**? – Nein, ich habe **keins**."]),
], [
 P("case_indef", dict(word_class="pron", pron_type="indefinite"), dict(word_class="pron", pron_type="indefinite"),
   "Hier braucht man den {case_expected_de}. {trigger_de} Richtig: „{expected}“.", "Falsche Form"),
])

# ------------------------------------------------------------------ NOUN.PL
PL_TXT = "Du hast „{given}“ geschrieben. Das ist der Singular. Hier braucht man den Plural: „{expected}“."
card("NOUN.PL", ["NOUN.PL.*"], "Pluralformen der Nomen", [
 V("A1", "Die meisten Nomen haben im Plural eine Endung: -e, -n, -en, -er oder -s. Einige haben kein Ende. Oft kommt ein Umlaut dazu: ä, ö oder ü. Lerne das Nomen immer mit dem Plural.",
   "Fehler: die Kinders. Richtig: die Kinder.", "Nomen und Plural zusammen lernen: der Tag, die Tage.",
   table=[["Endung", "Singular", "Plural"], ["-e", "der Tag", "die Tage"], ["Umlaut + -e", "der Stuhl", "die Stühle"], ["-er", "das Kind", "die Kinder"], ["Umlaut + -er", "das Buch", "die Bücher"], ["-n", "die Lampe", "die Lampen"], ["-en", "der Student", "die Studenten"], ["-nen", "die Kollegin", "die Kolleginnen"], ["-s", "das Auto", "die Autos"], ["kein Ende", "der Lehrer", "die Lehrer"], ["nur Umlaut", "der Bruder", "die Brüder"], ["Sonderform", "das Museum", "die Museen"]]),
 V("A2", "Faustregeln: Feminine Nomen auf -e haben -n (die Lampe, die Lampen). Feminine Nomen auf -in haben -nen (die Kollegin, die Kolleginnen). Maskuline Nomen auf -er, -el, -en haben meistens kein Ende (der Lehrer, die Lehrer). Viele Wörter aus anderen Sprachen haben -s (das Handy, die Handys). Nomen auf -ung, -heit, -keit und -schaft haben immer -en.",
   "Fehler: die Lampe, die Lampes. Richtig: die Lampe, die Lampen.", "Feminin auf -e → -n. Feminin auf -in → -nen. -ung, -heit, -keit → -en.",
   examples=["Im Büro stehen **die Drucker**.", "Wir haben **zwei Besprechungen** heute.", "Alle **Kolleginnen** sind da."]),
 V("B1", "Sonderformen: Nomen auf -um oder -a bilden oft den Plural auf -en (das Museum, die Museen; das Thema, die Themen; die Firma, die Firmen). Nomen auf -nis haben -nisse (das Ergebnis, die Ergebnisse). Auch das Konto (die Konten), die Praxis (die Praxen) und das Datum (die Daten) sind Ausnahmen.",
   "Fehler: die Themas. Richtig: die Themen.", "-um, -a → -en. -nis → -nisse.",
   examples=["Wir besuchen **die Museen** der Stadt.", "Heute besprechen wir **die Themen** der nächsten Woche.", "Wir prüfen **die Konten** der Firma."]),
 V("B2", "Manche Nomen gibt es nur im Singular (das Obst, das Wissen, der Datenschutz). Andere gibt es nur im Plural (die Eltern, die Leute). Bei einigen Nomen ist der Plural nicht üblich oder hat eine andere Bedeutung (das Geld, die Gelder; die Bank, die Banken oder die Bänke).",
   "Fehler: die Obste. Richtig: das Obst (kein Plural im Alltag).", "Mengenwörter haben meistens keinen Plural.",
   examples=["Wir kaufen **viel Obst**.", "**Die Eltern** kommen am Sonntag.", "**Die Banken** öffnen um neun Uhr."]),
], [
 P("singular_for_plural", dict(word_class="noun", phenomenon="plural_formation"), dict(word_class="noun", typed="singular"), PL_TXT, "Singular statt Plural"),
 P("no_umlaut", dict(word_class="noun", phenomenon="plural_formation"), dict(word_class="noun", typed="plural_without_umlaut"),
   "Beim Plural von „{lemma}“ kommt ein Umlaut dazu: „{expected}“.", "Umlaut vergessen"),
])

# ------------------------------------------------------------------ NOUN.DATPL
card("NOUN.DATPL", ["NOUN.DATPL.*"], "Nomen im Dativ Plural", [
 V("A1", "Im Dativ Plural bekommt das Nomen meistens ein -n: mit den Kindern, bei den Freunden. Hat der Plural schon -n oder -s, dann kommt nichts dazu.",
   "Fehler: mit den Kinder. Richtig: mit den Kindern.", "den + Nomen + n: den Kindern.",
   table=[["Plural", "Dativ Plural"], ["die Kinder", "den Kindern"], ["die Freunde", "den Freunden"], ["die Lehrer", "den Lehrern"], ["die Kollegen", "den Kollegen (schon -n)"], ["die Lampen", "den Lampen (schon -n)"], ["die Autos", "den Autos (-s)"]]),
 V("B1", "Im Dativ Plural endet das Nomen auf -n. Ausnahme: Der Plural endet schon auf -n oder -s: den Frauen, den Autos. Das gilt auch für Wörter mit unregelmäßigem Plural: den Museen, den Themen.",
   "Fehler: Wir sprechen mit den Kollege. Richtig: Wir sprechen mit den Kollegen.", "Dativ Plural: -n, außer nach -n und -s.",
   examples=["Wir sprechen mit **den Kollegen**.", "Die Firma dankt **den Mitarbeiterinnen**.", "Wir fahren mit **den Bussen** zum Flughafen."]),
], [
 P("missing_dat_pl_n", dict(word_class="noun", phenomenon="dat_pl_n"), dict(word_class="noun", typed="plural_without_dat_n"),
   "Im Dativ Plural bekommt das Nomen meistens ein -n: „{expected}“.", "Dativ-Plural-n vergessen"),
 P("singular_dat_pl", dict(word_class="noun", phenomenon="dat_pl_n"), dict(word_class="noun", typed="singular"),
   "Hier steht der Plural: „den“ und das Nomen im Plural mit -n. Richtig: „{expected}“.", "Singular statt Dativ Plural"),
])

# ------------------------------------------------------------------ NOUN.GEN
card("NOUN.GEN", ["NOUN.GEN.*"], "Nomen im Genitiv Singular", [
 V("A1", "Im Genitiv bekommen maskuline und neutrale Nomen oft ein -s oder -es. Beispiele: das Auto des Chefs, das Zimmer des Kindes. Bei feminin und im Plural gibt es kein -s.",
   "Fehler: das Auto des Chef. Richtig: das Auto des Chefs.", "Genitiv: des Chefs, des Kindes.",
   table=[["Nominativ", "Genitiv"], ["der Chef", "des Chefs"], ["das Kind", "des Kindes"], ["das Zimmer", "des Zimmers"], ["die Frau", "der Frau"], ["die Kinder", "der Kinder"]]),
 V("B1", "Nach -s, -ß, -x und -z steht immer -es: des Hauses, des Platzes. Bei einsilbigen Nomen steht oft -es (des Tages, des Mannes). Bei mehrsilbigen Nomen steht meistens -s (des Computers, des Büros). Nomen auf -er, -el und -en bekommen nur -s.",
   "Fehler: die Größe des Hauss. Richtig: die Größe des Hauses.", "-s, -ß, -x, -z: immer -es. Lange Nomen: -s.",
   examples=["Die Größe **des Büros** ist ideal.", "Der Anfang **des Studiums** ist schwer.", "Das Passwort **des Benutzers** ist abgelaufen."]),
 V("B2", "Manche Nomen haben im Genitiv nur eine Form (des Datums, des Praktikums). Bei n-Nomen steht -n oder -en statt -s (des Kunden, des Studenten).",
   "Fehler: der Termin des Kunds. Richtig: der Termin des Kunden (n-Deklination).", "Personen auf -e oder -ent: -n, nicht -s.",
   examples=["Die Angabe **des Datums** fehlt.", "Die Aufgabe **des Praktikanten** ist einfach."]),
], [
 P("gen_without_s", dict(word_class="noun", phenomenon="gen_sg_s"), dict(word_class="noun", typed="gen_without_s"),
   "Im Genitiv bekommt das Nomen hier -s oder -es: „{expected}“.", "Genitiv-s vergessen"),
])

# ------------------------------------------------------------------ NOUN.NDECL
card("NOUN.NDECL", ["NOUN.NDECL.*"], "Die n-Deklination", [
 V("A1", "Wenige maskuline Nomen haben ein -n oder -en. Das ist so in allen Fällen, nur nicht im Nominativ. Beispiel: der Kunde, den Kunden, dem Kunden. Das sind oft Personen.",
   "Fehler: Ich kenne den Kunde. Richtig: Ich kenne den Kunden.", "Nur der Nominativ ohne -n: der Kunde, den Kunden.",
   table=[["Nominativ", "Akkusativ", "Dativ", "Genitiv"], ["der Kunde", "den Kunden", "dem Kunden", "des Kunden"], ["der Student", "den Studenten", "dem Studenten", "des Studenten"], ["der Herr", "den Herrn", "dem Herrn", "des Herrn"], ["der Mensch", "den Menschen", "dem Menschen", "des Menschen"]]),
 V("B1", "Zur n-Deklination gehören maskuline Nomen auf -e (der Kunde, der Kollege, der Experte), Personen auf -ant, -ent, -ist und -oge (der Praktikant, der Student, der Journalist, der Psychologe) und einige andere (der Mensch, der Herr, der Nachbar). Ausnahmen im Genitiv: der Name → des Namens. Der Plural endet ebenfalls auf -n oder -en.",
   "Fehler: Wir helfen dem Praktikant. Richtig: Wir helfen dem Praktikanten.", "Maskulin + Person (oft auf -e, -ent, -ant, -ist): -n/-en.",
   examples=["Wir besuchen morgen **den Kunden** in Köln.", "Ich schicke **dem Kollegen** das Angebot.", "Die Aufgabe **des Praktikanten** ist einfach."]),
 V("B2", "Nicht alle männlichen Personen gehören dazu: der Chef, der Direktor, der Arzt und der Lehrer haben keine n-Deklination. Im Alltag hört man oft die Formen ohne -n. In geschriebenen und formalen Texten gilt die n-Deklination.",
   "Fehler: Ich rufe den Chefen an. Richtig: Ich rufe den Chef an (keine n-Deklination).", "Chef, Arzt, Lehrer: keine n-Deklination.",
   examples=["Ich rufe **den Chef** an.", "Wir fragen **den Arzt**."]),
], [
 P("ndecl_unchanged", dict(word_class="noun", phenomenon="n_declension"), dict(word_class="noun", typed="ndecl_unchanged"),
   "Dieses Nomen hat -n oder -en. Das ist so in allen Fällen, nur nicht im Nominativ: „{expected}“.", "n-Deklination vergessen"),
])

module Learning
  # One rule for the learner, several rule-contexts in the taxonomy (owner feedback 2026-11-30: "ein freundlicher Kollege" and "ein neues Handy" were
  # drilled as unrelated cells). A miss on one member brings the others into the same round (TargetPicker.burst_pick), so the rule is seen from
  # every side. Chosen from the learner's own weakest clusters; every code must exist in the taxonomy (test/lib/learning/rule_families_test.rb).
  module RuleFamilies
    Family = Data.define(:id, :rule_de, :members)

    ALL = [
      Family.new("ein_ohne_endung", "Hat ein/kein/mein keine Endung, zeigt das Adjektiv das Genus: -er (ein freundlicher Kollege), -es (ein neues Handy).",
                 %w[ADJ.NOM.M.MIXED ADJ.NOM.N.MIXED ADJ.AKK.N.MIXED]),
      Family.new("dativ_plural", "Dativ Plural: alles endet auf -n (den, meinen, diesen, neuen Kindern; ihnen; denen).",
                 %w[ART.DAT.PL.DEF ART.DAT.PL.EIN ART.DAT.PL.DEM ADJ.DAT.PL.WEAK ADJ.DAT.PL.STRONG NOUN.DATPL.N PRON.PERS.DAT.3PL PRON.REL.DAT.PL]),
      Family.new("n_deklination", "n-Deklination: außer im Nominativ Singular hat das Nomen immer -n/-en (den, dem, des Kunden).",
                 %w[NOUN.NDECL.AKK NOUN.NDECL.DAT NOUN.NDECL.GEN]),
      Family.new("akkusativ_maskulin", "Nur das Maskulinum ändert sich im Akkusativ: -en/-n (den, einen, diesen, neuen; ihn).",
                 %w[ART.AKK.M.DEF ART.AKK.M.EIN ART.AKK.M.DEM ADJ.AKK.M.WEAK ADJ.AKK.M.STRONG PRON.PERS.AKK.3SG_M]),
      Family.new("akkusativ_neutral", "Neutrum: Akkusativ = Nominativ (das, ein, dieses Handy; ein neues Handy; es).",
                 %w[ART.AKK.N.DEF ART.AKK.N.EIN ART.AKK.N.DEM ADJ.AKK.N.WEAK ADJ.AKK.N.MIXED ADJ.AKK.N.STRONG PRON.PERS.AKK.3SG_N]),
      Family.new("dativ_maskulin_neutral", "Dativ maskulin und neutral: -m (dem, einem, diesem; ihm; mit kaltem Wasser).",
                 %w[ART.DAT.M.DEF ART.DAT.N.DEF ART.DAT.M.EIN ART.DAT.N.EIN ART.DAT.M.DEM ART.DAT.N.DEM ADJ.DAT.M.STRONG ADJ.DAT.N.STRONG
                    PRON.PERS.DAT.3SG_M PRON.PERS.DAT.3SG_N]),
      Family.new("dativ_genitiv_feminin", "Feminin im Dativ und Genitiv: -r (der, einer, dieser Kollegin; ihr).",
                 %w[ART.DAT.F.DEF ART.DAT.F.EIN ART.DAT.F.DEM ART.GEN.F.DEF ART.GEN.F.EIN ART.GEN.F.DEM PRON.PERS.DAT.3SG_F PRON.REL.DAT.F]),
      Family.new("genitiv_maskulin_neutral", "Genitiv maskulin und neutral: -s am Artikel und am Nomen, -en am Adjektiv (des neuen Vertrags).",
                 %w[ART.GEN.M.DEF ART.GEN.N.DEF ART.GEN.M.EIN ART.GEN.N.EIN ART.GEN.M.DEM ART.GEN.N.DEM NOUN.GEN.SG.S ADJ.GEN.M.WEAK ADJ.GEN.N.WEAK]),
      Family.new("adjektiv_en_nach_der", "Nach der/die/das endet das Adjektiv im Plural und im Akkusativ maskulin auf -en (die neuen Kollegen, den neuen Kollegen).",
                 %w[ADJ.NOM.PL.WEAK ADJ.AKK.PL.WEAK ADJ.AKK.M.WEAK]),
      Family.new("reflexiv_mich_mir", "Reflexiv: mich/dich/uns/euch im Akkusativ, mir/dir/uns/euch im Dativ (wenn schon ein Akkusativ im Satz steht).",
                 %w[PRON.REFL.AKK.1SG PRON.REFL.DAT.1SG PRON.REFL.AKK.2SG PRON.REFL.DAT.2SG]),
    ].freeze

    SIBLINGS = ALL.each_with_object(Hash.new { |h, k| h[k] = [] }) { |f, h| f.members.each { |c| h[c] |= f.members - [ c ] } }.tap { |h| h.default_proc = nil }.freeze

    module_function

    def siblings(code) = SIBLINGS.fetch(code, [])

    def for_code(code) = ALL.select { |f| f.members.include?(code) }
  end
end

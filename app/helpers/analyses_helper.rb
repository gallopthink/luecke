# The dashboard's small pieces: German names of the error causes, a share as a percentage, a sparkline of weekly shares.
module AnalysesHelper
  CAUSE_NAMES = {
    "case" => "Fall", "gender" => "Genus", "number" => "Singular/Plural", "person" => "Person", "case_and_gender" => "Fall und Genus",
    "ambiguous" => "Fall oder Genus (unklar)", "ending_dropped" => "Endung vergessen", "article_type" => "Artikelart (der/ein)",
    "follows_article" => "Folgefehler nach dem Artikel", "declension" => "Adjektiv: Endung nach der falschen Artikelart",
    "adj_ending" => "Adjektivendung", "dat_pl_n" => "Dativ Plural -n", "gen_s" => "Genitiv -s", "n_decl" => "n-Deklination",
    "ending_added" => "Endung zu viel", "plural_form" => "Pluralform", "typo" => "Tippfehler", "wrong_word" => "anderes Wort",
    "word_count" => "Wörter fehlen / zu viel"
  }.freeze

  KIND_NAMES = { "gender" => "Artikel (Genus)", "plural" => "Plural", "prep" => "Präpositionen", "verb" => "Verben (Fall)",
                 "adj" => "Adjektivendungen", "vfinal" => "Satzbau: Verb am Ende", "word" => "Wörter in Sätzen" }.freeze

  STATE_NAMES = { "practice" => "wird geübt", "learning" => "im Gedächtnis", "learned" => "gelernt" }.freeze

  def cause_name(cause) = CAUSE_NAMES.fetch(cause.to_s, cause.to_s)

  def kind_name(kind) = KIND_NAMES.fetch(kind.to_s, kind.to_s)

  def pct(share) = share.nil? ? "–" : "#{(share * 100).round} %"

  # Weekly right share as a 2px line (gaps where a week had no answers); one hue, no axes: the trend, not the numbers.
  def sparkline(values, width: 96, height: 24)
    pts = values.each_with_index.filter_map { |v, i| v && [ (i * (width - 4).fdiv([ values.size - 1, 1 ].max) + 2).round(1), (height - 2 - v * (height - 4)).round(1) ] }
    return content_tag(:span, "–", class: "muted") if pts.empty?

    title = values.map { |v| v ? "#{(v * 100).round} %" : "–" }.join(" · ")
    dots = pts.map { |x, y| tag.circle(cx: x, cy: y, r: 2.5, class: "spark__dot") }
    tag.svg(safe_join([ tag.title(title), tag.polyline(points: pts.map { |x, y| "#{x},#{y}" }.join(" "), class: "spark__line"), *dots ]),
            viewBox: "0 0 #{width} #{height}", width: width, height: height, class: "spark", role: "img", "aria-label": title)
  end

  # The last results of a rule, oldest first: ● right, ○ wrong.
  def recent_dots(recent)
    safe_join(recent.to_s.chars.map { |c| content_tag(:span, c == "1" ? "●" : "○", class: c == "1" ? "dot--ok" : "dot--bad") })
  end

  # Heat of a weekly count, 0..4, for the causes table (one hue, light to dark).
  def heat(count, max) = count.to_i.zero? ? 0 : [ (count.to_f / [ max, 1 ].max * 4).ceil, 4 ].min
end

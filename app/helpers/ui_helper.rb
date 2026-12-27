# View helpers for the design system components (docs/03-ux.md section 5). Markup follows docs/design/components.css.
module UiHelper
  ICONS = { ok: "&#10003;", bad: "&#10007;", warn: "&#9888;", info: "&#9432;", edit: "&#9998;", up: "&#9650;", star: "&#9733;",
            person: "&#9786;", mail: "&#9993;", wait: "&#9203;", clock: "&#9201;", unknown: "?" }.freeze

  TAB_ICONS = { practice: :edit, strengths: :up, leaderboard: :star, account: :person }.freeze
  STATE_SYMBOLS = { "weak" => "&#9888;", "mid" => "&#9679;", "good" => "&#10003;", "secure" => "&#10003;&#10003;", "new" => "&#9675;" }.freeze
  MARKUP = /\*\*(.+?)\*\*|\*(.+?)\*/

  # Per-page chrome. Views call `chrome(topbar: :back, title: ..., tab: :account)`; the layout reads it.
  #   topbar: :brand (logo + optional title) | :back (Zurück + title) | :session (Beenden + progress) | :none
  def chrome(**options)
    @chrome = chrome_settings.merge(options)
    nil
  end

  def chrome_settings
    @chrome ||= { topbar: :brand, title: nil, back_path: nil, tab: nil, tabs: true, footer: true, progress: nil }
  end

  def page_title(text = nil)
    content_for(:title, text) if text
    [ content_for(:title).presence, t("ui.app_name") ].compact.uniq.join(" – ")
  end

  def tab_items
    items = [ [ :practice, root_path ] ]
    items << [ :strengths, strengths_path ] if strengths_enabled?
    items << [ :leaderboard, leaderboard_path ] << [ :account, account_path ]
    items.map { |key, path| { key: key, path: path, label: t("ui.nav.#{key}"), icon: TAB_ICONS.fetch(key) } }
  end

  # The mastery map can be cut (docs/03-ux.md 13.9): the tab and every link to it disappear together.
  def strengths_enabled?
    Rails.configuration.x.try(:features).try(:strengths) != false
  end

  def icon(name)
    content_tag(:span, raw(ICONS.fetch(name.to_sym)), class: "ico", "aria-hidden": "true")
  end

  # Banner (info / ok / warn / bad). `role` follows urgency: alert for errors, status/note otherwise.
  def banner(kind = :info, title: nil, role: nil, id: nil, tabindex: nil, &block)
    icons = { info: :info, ok: :ok, warn: :warn, bad: :warn }
    role ||= kind == :bad ? "alert" : "note"
    classes = [ "banner", ("banner--#{kind}" unless kind == :info) ].compact.join(" ")
    body = content_tag(:div, class: "banner__body") do
      safe_join([ (content_tag(:p, title, class: "banner__title") if title), (capture(&block) if block) ].compact)
    end
    content_tag(:div, safe_join([ icon(icons.fetch(kind)), body ]), class: classes, role: role, id: id, tabindex: tabindex)
  end

  # Bold/italic markers of the grammar data (`**bold**`, `*italic*`) without ever trusting the text as HTML.
  def inline_markup(text)
    escaped = ERB::Util.html_escape(text.to_s)
    html = escaped.gsub(MARKUP) { Regexp.last_match(1) ? "<strong>#{Regexp.last_match(1)}</strong>" : "<em>#{Regexp.last_match(2)}</em>" }
    html.html_safe # rubocop:disable Rails/OutputSafety -- only our two tags are added to escaped text
  end

  # The case named in a "Warum dieser Kasus?" sentence stands out, so it is seen at a glance.
  def highlight_cases(text)
    html = inline_markup(text).to_str.gsub(/\b(Nominativ|Akkusativ|Dativ|Genitiv)\b/) { "<mark class=\"case-hl\">#{Regexp.last_match(1)}</mark>" }
    html.html_safe # rubocop:disable Rails/OutputSafety -- built from escaped text plus our own mark tag
  end

  # The note repeats the exercise's trigger sentence ("Bei „helfen“ steht die Person im Dativ."); the panel shows it on its own first,
  # so it is cut out of the note text instead of being read twice.
  # The hint above a preposition gap in the learner's language ("Where from? · shop"), nil without one (Content::PrepHint).
  def prep_hint_line(exercise)
    lang = respond_to?(:current_user) ? current_user&.translation_language : nil
    text = Content::PrepHint.text(exercise[:prep_hint], lang) or return nil
    content_tag(:p, text, class: "small muted prep-hint", lang: lang)
  end

  def note_without_trigger(note_text, trigger_text)
    return note_text.to_s if trigger_text.blank?

    note_text.to_s.sub(trigger_text.to_s, "").squish
  end

  def points_text(count) = t("ui.points", count: count.to_i)
  def points_gain_text(count) = t("ui.points_gain", count: count.to_i)

  # "großen, Straßen": every token that was typed with ss for ß (spelling_note: first word plus `more`).
  def eszett_words(note)
    note = (note || {}).to_h.with_indifferent_access
    ([ note[:expected] ] + Array(note[:more]).map { |w| w.to_h.with_indifferent_access[:expected] }).compact.uniq.join(", ")
  end

  # Tenths class for the progress fill (no inline styles under the CSP).
  def pct_class(position, of)
    tenths = of.to_i.positive? ? ((position.to_f / of) * 10).round : 0
    "pct-#{(tenths * 10).clamp(0, 100)}"
  end

  # The sentence with the gap. `fill` puts the typed answer into the gap; `fill_state` is :ok or :bad.
  # With `diff` (the feedback tokens) and fill_state :bad the gap shows the answer word by word: only wrong words get the error
  # style, correct words stay green, a pure word-order error is neutral with a "Reihenfolge" marker.
  def sentence_html(exercise, fill: nil, fill_state: nil, diff: nil)
    before = glossed(exercise[:sentence_before].to_s.strip)
    after_text = exercise[:sentence_after].to_s
    # answered: the filled answer carries the given noun ("kurzer Sätze"), so it is not repeated after the gap
    after_text = after_text.sub(/\A\s*#{Regexp.escape(exercise[:noun_given])}(?![[:alpha:]])/, "") if fill && exercise[:noun_given]
    after = glossed(after_text.strip)
    gap =
      if fill.nil?
        number = exercise[:number_label].to_s
        register = exercise[:register_label].to_s
        # one pill per label, each in its own colour (Plural purple and filled, formell amber and filled, the rest quiet): read at a glance
        # without a bigger font
        pills = [ ([ t("ui.exercise.number_label.#{number}"), "gap__tag--#{number}" ] if number.present?),
                  ([ t("ui.exercise.register_label.#{register}"), "gap__tag--#{register}" ] if register.present?) ].compact
        tag = pills.any? ? content_tag(:span, safe_join(pills.map { |text, cls| content_tag(:span, text, class: "gap__tag #{cls}") }), class: "gap__tags", "aria-hidden": "true") : "".html_safe
        classes = [ "gap", ("gap--pl" if number == "pl"), ("gap--formal" if register == "formal") ].compact.join(" ")
        n = exercise[:gap_words].to_i
        if n > 1
          # One box per word to type, every box the same width, so the count shows but not the length (owner, 2026-12-18). With a
          # preposition to choose, the first box is the preposition's and is marked like its "Präposition ?" chip.
          boxes = Array.new(n) do |i|
            content_tag(:span, (i.zero? ? tag : "".html_safe), class: [ classes, ("gap--prep" if i.zero? && exercise[:needs_prep]) ].compact.join(" "))
          end
          content_tag(:span, safe_join(boxes), class: "gaps", role: "img", "aria-label": t("ui.exercise.gap_words", count: n))
        else
          content_tag(:span, tag, class: [ classes, ("gap--prep" if exercise[:needs_prep]) ].compact.join(" "), role: "img", "aria-label": t("ui.exercise.gap"))
        end
      elsif fill_state.to_s == "bad" && Array(diff).any? { |token| token[:given].present? }
        gap_words(Array(diff))
      else
        content_tag(:span, fill, class: "gap gap--filled gap--#{fill_state || :ok}", lang: "de")
      end
    parts = []
    parts << before if before.present?
    parts << gap
    parts << after if after.present?
    joined = safe_join(parts, " ")
    # No space before closing punctuation: "meine Freundin." not "meine Freundin ."
    joined.to_str.gsub(%r{(</span>) (?=[.,;:!?)])}, '\1').html_safe # rubocop:disable Rails/OutputSafety -- built from escaped parts
  end

  # German text with a popover on every word that has a translation in the learner's language (hover, tap or keyboard focus; the text sits in
  # data-gloss and is drawn by CSS, see .gl). Plain escaped text when the learner has no language set.
  def glossed(text)
    lang = respond_to?(:current_user) ? current_user&.translation_language : nil
    return text if lang.blank? || lang == "no" || text.blank?

    pieces = text.to_s.scan(/#{Content::Glossary::TOKEN.source}|[^[:alpha:]ÄÖÜäöüß-]+/)
    first = true
    html = pieces.map do |piece|
      word = piece.match?(Content::Glossary::TOKEN)
      key, gloss = word ? Content::Glossary.resolve(piece, lang) : nil
      # a noun without a translation yet is clickable too: the click records it and Claude adds the translation (owner, 2026-12-19)
      if word && gloss.nil? && (noun = Content::Glossary.pending_noun(piece, first: first))
        key, gloss = noun, t("ui.gloss.pending")
      end
      first = false if word
      first = true if !word && piece.match?(/[.!?:]/)
      # a button-like word: the translation opens on click / Enter, and the look-up is recorded as a word to learn (gloss_controller.js,
      # LookupsController; owner, 2026-12-13: "force the user to click to show the translation, record the look-up as vocabulary")
      gloss ? content_tag(:span, piece, class: "gl", tabindex: 0, role: "button", data: { gloss: gloss, lemma: key }, lang: "de",
                                        "aria-label": "#{piece}: #{t("ui.gloss.show")}") : ERB::Util.html_escape(piece)
    end
    safe_join(html)
  rescue StandardError
    text
  end

  ORDER_STATUSES = %w[order misplaced].freeze

  # True when every word is right and only the sequence is off (no wrong, extra or missing word).
  def order_only?(diff)
    statuses = Array(diff).map { |token| token[:status].to_s }
    statuses.any? { |status| ORDER_STATUSES.include?(status) } && statuses.none? { |status| %w[wrong extra missing].include?(status) }
  end

  def gap_words(diff)
    order = order_only?(diff)
    words = diff.filter_map do |token|
      word = token[:given]
      next if word.blank?

      state, sr =
        if token[:ok] then [ "ok", t("ui.feedback.gap_ok_sr") ]
        elsif ORDER_STATUSES.include?(token[:status].to_s) then [ "order", nil ]
        else [ "bad", t("ui.feedback.gap_bad_sr") ]
        end
      content_tag(:span, safe_join([ (content_tag(:span, "#{sr} ", class: "vh") if sr), word ].compact), class: "gw gw--#{state}")
    end
    marker = order ? content_tag(:span, t("ui.feedback.order_sr"), class: "vh") : nil
    content_tag(:span, safe_join([ marker, safe_join(words, " ") ].compact), class: "gap gap--filled gap--words#{" gap--order" if order}", lang: "de")
  end

  def meter(level, state)
    filled = level.to_i.clamp(0, 4)
    cells = Array.new(4) { |index| content_tag(:i, "", class: ("on" if index < filled)) }
    content_tag(:span, safe_join(cells), class: "meter meter--#{state_class(state)}", "aria-hidden": "true")
  end

  def state_class(state)
    state.to_s == "secure" ? "strong" : state.to_s
  end

  def state_label(state) = t("ui.mastery.states.#{state}")
  # ▲/▼ badge: change in mastery points since the comparison snapshot; nothing for rows never practised.
  def delta_badge(delta, attempts, days)
    return if delta.nil? || !attempts.to_i.positive?

    kind, arrow, key = delta.positive? ? [ "up", "▲", "delta_up" ] : delta.negative? ? [ "down", "▼", "delta_down" ] : [ "same", "–", "delta_same" ]
    text = t("ui.mastery.#{key}", points: delta.abs, days: days.to_i)
    content_tag(:span, safe_join([ content_tag(:span, "#{arrow}#{delta.abs if delta.nonzero?}", "aria-hidden": "true"), content_tag(:span, text, class: "vh") ]), class: "delta delta--#{kind}")
  end

  def state_symbol(state) = raw(STATE_SYMBOLS.fetch(state.to_s, ""))

  def diff_token_class(token, row)
    status = token[:status]
    return "tok tok--order" if ORDER_STATUSES.include?(status.to_s)

    case row
    when :given then { "wrong" => "tok tok--bad", "extra" => "tok tok--bad" }.fetch(status, "tok tok--good")
    else { "wrong" => "tok tok--good", "missing" => "tok tok--missing" }.fetch(status, "tok tok--good")
    end
  end

  def diff_token_sr(token, row)
    status = token[:status].to_s
    status = "misplaced" if status == "order"
    key = if row == :given
      { "wrong" => :wrong_sr, "extra" => :extra_sr, "misplaced" => :misplaced_sr }.fetch(status, :right_sr)
    else
      { "wrong" => :right_sr, "missing" => :missing_sr }.fetch(status, :right_sr)
    end
    key ? content_tag(:span, " #{t("ui.feedback.#{key}")}", class: "vh") : "".html_safe
  end

  # One word of the comparison; wrong endings underline the differing letters (ending_diff, AC-3).
  def diff_token(token, row)
    word = row == :given ? token[:given] : token[:expected]
    return nil if word.blank?

    ending = token[:ending_diff]
    text =
      if ending.present? && token[:status] == "wrong"
        tail = row == :given ? ending[:given_tail] : ending[:expected_tail]
        safe_join([ ending[:common], (content_tag(:u, tail) if tail.present?) ].compact)
      else
        word
      end
    content_tag(:span, safe_join([ text, diff_token_sr(token, row) ]), class: diff_token_class(token, row))
  end

  # DO NOT REMOVE (owner requirement, 2026-12-09): renders the declension grids of the sentence feedback and the drill's adjective cards.
  # Case x gender grid of an explanation (endings or determiner forms): the learner's cell(s) red, the right one green; the state is also
  # written out for screen readers and shown as a mark, never by colour alone.
  def case_table(table)
    return "".html_safe if table.blank?

    table = table.to_h.with_indifferent_access
    head = tag.tr(safe_join([ tag.th("", scope: "col") ] + table[:headers].map { |h| tag.th(h, scope: "col") }))
    body = table[:rows].map do |row|
      cells = row[:cells].map do |c|
        sr = { "expected" => t("ui.feedback.right_sr"), "given" => t("ui.feedback.table_given_sr") }[c[:state]]
        tag.td(safe_join([ c[:text], (tag.span(" #{sr}", class: "vh") if sr) ].compact), class: ("case-table__#{c[:state]}" if c[:state]))
      end
      tag.tr(safe_join([ tag.th(row[:label], scope: "row") ] + cells))
    end
    legend = tag.p(safe_join([ tag.span(t("ui.feedback.table_given"), class: "case-table__key case-table__key--given"),
                               tag.span(t("ui.feedback.table_expected"), class: "case-table__key case-table__key--expected") ]), class: "case-table__legend")
    unmatched = (tag.p(t("ui.feedback.table_unmatched", given: table[:unmatched]), class: "case-table__unmatched") if table[:unmatched].present?)
    recall = case_table_recall(table[:recall])
    tag.div(safe_join([ recall, tag.table(safe_join([ tag.caption(table[:caption]), tag.thead(head), tag.tbody(safe_join(body)) ])), unmatched, legend ].compact), class: [ "case-table", ("case-table--wide" if table[:headers].size > 5) ].compact.join(" "))
  end

  # "Gesucht: Dativ · feminin / ✗ du: einem schweren Tür / ✓ richtig: einer schweren Tür", on top of a grid of the quiz
  def case_table_recall(recall)
    return nil if recall.blank?

    recall = recall.to_h.with_indifferent_access
    parts = [ tag.span(safe_join([ t("ui.feedback.table_asked"), " ", tag.b(recall[:asked]) ]), class: "case-table__asked") ]
    parts << tag.span(safe_join([ t(recall[:typed] ? "ui.feedback.table_typed" : "ui.feedback.table_yours"), " ", tag.b(recall[:given], lang: "de") ]), class: "case-table__key--given") if recall[:given].present?
    parts << tag.span(safe_join([ t("ui.feedback.table_right"), " ", tag.b(recall[:expected], lang: "de") ]), class: "case-table__key--expected")
    tag.p(safe_join(parts), class: "case-table__recall")
  end

  def date_de(time) = time ? l(time.to_date, format: "%d.%m.%Y") : ""

  # Text field with label, hint and error wired through aria-describedby (docs/03-ux.md section 10).
  def form_field(name, label:, id: name.to_s, type: :text, value: nil, hint: nil, error: nil, **input)
    described = []
    described << "#{id}-hint" if hint
    described << "#{id}-error" if error
    attrs = { id: id, name: name, type: type, "aria-describedby": described.presence&.join(" "), "aria-invalid": (error ? "true" : nil) }.merge(input)
    attrs[:value] = value unless type.to_s == "password"
    content_tag(:div, class: [ "field", ("field--invalid" if error) ].compact.join(" ")) do
      safe_join([
        content_tag(:label, label, for: id),
        tag.input(**attrs),
        (content_tag(:p, hint, class: "field__hint", id: "#{id}-hint") if hint),
        (content_tag(:p, error, class: "field__error", id: "#{id}-error", role: "alert") if error)
      ].compact)
    end
  end

  # Field-level errors collected by ApplicationController#error_messages: { "email" => ["..."] }.
  def field_error(field)
    Array(@field_errors&.dig(field.to_s)).first
  end

  # "E-Mail ist ungültig oder bereits vergeben": the API messages are predicates, the label makes them a sentence.
  def inline_error(field, label)
    message = field_error(field)
    message && "#{label} #{message}"
  end

  # Which form of the account page failed: the controller re-renders /konto/... under the failing request.
  def account_form_errors(section)
    active = case section
    when :name then request.path == account_name_path
    when :password then request.path == account_password_path
    when :delete then request.delete?
    end
    active ? Array(@errors) : []
  end

  def empty_state(icon_name, title, body = nil, level: :h2, &block)
    content_tag(:div, class: "empty") do
      safe_join([ icon(icon_name), content_tag(level, title, tabindex: (-1 if level == :h1), data: { controller: ("focus" if level == :h1) }.compact, "data-autofocus": (level == :h1 || nil)),
                  (content_tag(:p, body, class: "muted") if body), (capture(&block) if block) ].compact)
    end
  end

  def native_app? = respond_to?(:turbo_native_app?) && turbo_native_app?

  # Account screen view model for the signed-in user (settings page).
  def account_screen = @account_screen ||= Ui::AccountScreen.for(current_user)
end

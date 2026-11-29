# View models (app/presenters/ui)

Each screen the Hotwire views render takes one `Ui::*Screen` object, built by the controller and assigned to `@screen`.
Payload attributes (Item, Feedback, Recap, MasteryMap, Leaderboard, Group, RuleCard, ...) keep the exact JSON shape of
docs/openapi.yaml / docs/api-contract.md, so a controller passes the API presenter output straight through.
`Ui::ViewModel` takes keyword arguments, rejects unknown keys, fills defaults, deep-wraps hashes with indifferent access.

Usage in a controller: `@screen = Ui::HomeScreen.new(actor: :guest, points_total: 12)` then `render :show` (view paths follow the controller).
On a validation failure also set `@field_errors` (the `details.fields` hash of the error envelope; `ApplicationController#error_messages` does).
Every screen has a sample in `Ui::Samples`; `/dev/previews` (development and test only) renders all of them.

The attribute lists below are generated from the classes; the trailing comment is the contract.

## Ui::AccountScreen

GET /konto (screen S13), also used by the sign-up and merge pages for the "what carries over" line.

```
:actor, default: :guest               # :guest | :registered
:email, default: nil                  # registered only
:display_name, default: nil
:name_locked, default: false
:admin, default: false                # shows the "Admin" entry (role admin only, AC-68)
:points_total, default: 0
```

## Ui::AdminScreen

The admin pages (screen S21). Plain by design: cards instead of tables, consequences written next to the buttons.

```
:section, default: :reports           # :reports | :exercise | :names | :rule_cards | :pool | :runs
:entries, default: -> { [] }          # reports: [ReviewEntry JSON] (kind "sentence": exercise AdminExercise + reports[]; kind "name": user + reports[])
:exercise, default: nil               # exercise: AdminExercise JSON (answers shown here only)
:reports, default: -> { [] }          # exercise detail: [{ category, reporter_kind: "guest"|"user", counted: bool, note }]
:rule_cards, default: -> { [] }       # [{ id, title, reviewed, rc_codes }]
:unreviewed_count, default: 0
:pool, default: nil                   # { rule_contexts: [{ rc_code, active, flagged, retired }], budget: Budget JSON }
:runs, default: -> { [] }             # [GenerationRun JSON]
:conflict, default: false             # 409 "Das hat schon jemand entschieden."
```

## Ui::BoardScreen

GET /rangliste, /rangliste/themen[/:slug] (screen S8): scope tabs, period toggle, topic pills, board table, name prompt.

```
:tab, default: :all                   # :all | :topics | :friends
:board, default: nil                  # Leaderboard JSON (openapi Leaderboard) or nil while a topic is still to be chosen
:period, default: "week"              # "week" | "all"
:topics, default: nil                 # [{ id, title }] for the pills (tab :topics)
:topic, default: nil                  # selected topic id
:title, default: nil                  # board label for the caption, e.g. "Alle", "Dativ", group name
:base_path, default: "/rangliste"     # path the period links append `?zeitraum=` to
:name_prompt, default: false          # show "Wähle einen Namen" (Leaderboard.needs_display_name)
:name_value, default: ""              # submitted name after an error
:name_error, default: nil             # German message for the failed name (taken / not_allowed / length / locked)
:loading, default: false              # skeleton state
```

## Ui::ExerciseScreen

The exercise page (GET /runden/:id/uebung, screen S2) and the Turbo Stream answer response (POST /runden/:id/antworten, screens S3/S4). One object for both because the "answered" page is the same item plus its stored feedback.

```
:round_id                         # "ses_..." (public id of the learning session)
:state, default: :ready           # :ready | :answered | :expired | :no_sentence
:item                             # Item JSON: { id: "itm_..", position: 3, of: 10, status: "served", exercise: Exercise JSON }
:feedback, default: nil           # Feedback JSON (openapi Feedback), required when state == :answered; a failed answer carries
                                  # `explanations: [{ slot, given, expected, text }]` (one per red word, shown as a list under "Warum?";
                                  # `note` is the fallback when the list is empty, e.g. older stored attempts)
:answer, default: ""              # prefilled text of the answer field (after a 422)
:error, default: nil              # String, German; "Bitte schreib eine Antwort." for AC-9
:client_attempt_id, default: nil  # UUID rendered once per served item; the view generates one when nil
:connection_error, default: false # true after a network failure: shows "Keine Verbindung."
:recap_path, default: nil         # String; used by state :expired
```

## Ui::GroupsScreen

GET /gruppen (index: my groups + create + join), GET /gruppen/:id (board, created, manage), GET /g/:code (invite).

```
:mode, default: :index                # :index | :board | :created | :manage | :invite | :invite_invalid
:groups, default: -> { [] }           # index: Group JSON list [{ id, name, member_count, role }]
:group, default: nil                  # Group JSON (+ invite_code, invite_url, invite_expires_at for members)
:board, default: nil                  # Leaderboard JSON (scope "group") for :board
:period, default: "week"
:members, default: -> { [] }         # manage: [{ user_id, name, role: "owner"|"member" }]
:needs_name, default: false           # actor has no display name yet: show the name step first
:name_value, default: ""
:name_error, default: nil
:create_value, default: ""            # group name typed into the create form
:create_error, default: nil
:join_value, default: ""
:join_error, default: nil             # "Dieser Einladungscode ist ungültig." / "Zu viele Versuche. Bitte warte kurz."
:invite_code, default: nil            # invite landing: the code from the URL
:guest, default: false                # shows "Speichere dein Konto, damit du die Gruppe nicht verlierst."
:flash_status, default: nil           # :new_code | :removed (+ removed_name)
:removed_name, default: nil
```

## Ui::HomeScreen

GET / (screen S1). Built by HomeController from the current user (or nothing for a first-time visitor).

```
:actor, default: :visitor        # :visitor (no cookie yet), :guest or :registered
:points_total, default: 0        # Integer, users.points_total
:level, default: nil             # "A1".."C2" or nil until the placement is reliable (AC-12)
:open_round, default: nil        # nil or { id: "ses_...", answered: 6, size: 10 } (round resumable for 7 days)
:rounds_completed, default: 0    # Integer
:strengths_enabled, default: true
```

## Ui::MasteryScreen

GET /staerken (screen S6). `topics` is MasteryMap.topics (weakest first, set by the server).

```
:level, default: nil                  # "A2" or nil (Progress.level_estimate; nil until reliable)
:topics, default: -> { [] }           # [{ id, title, state: new|weak|mid|good|secure, level: 0..4, rule_contexts: [{ code, title, cefr, state, level, attempts, correct, due }] }]
```

## Ui::PageScreen

Static pages: /impressum, /datenschutz, /offline, errors (404, 500, 403) and the shared empty/error states.

```
:kind, default: :imprint              # :imprint | :privacy | :offline | :not_found | :error | :forbidden | :too_old
:cookies, default: -> { Ui::PageScreen::COOKIES }  # privacy: [{ name, purpose_key, duration_key | duration }]
```

## Ui::RecapScreen

GET /runden/:id/auswertung (screen S5).

```
:recap                                # Recap JSON (openapi Recap): correct, of, points_earned, perfect, placement, mistakes[], rule_cards[], message
:actor, default: :guest               # :guest | :registered
:rounds_completed, default: 1
:strengths_enabled, default: true
```

## Ui::ReportScreen

GET /fehler-melden (sheet for a sentence or a display name) and the result of POST /fehler-meldungen (screen S14).

```
:kind, default: :sentence          # :sentence | :name
:state, default: :form             # :form | :sent | :sent_answered | :cap_reached | :rate_limited
:round_id, default: nil            # "ses_..." (to continue with POST /runden/:id/weiter after an answered item was reported)
:item_id, default: nil             # "itm_..." (sentence reports)
:user_id, default: nil             # "usr_..." (name reports)
:user_name, default: nil           # shown in the name report sheet
:category, default: nil            # selected value, API enum
:note, default: ""                 # String, max 500
:error, default: nil               # String ("Bitte wähle, was falsch ist.")
:cancel_path, default: "/"         # where "Abbrechen" and the no-JS page lead back to
:replacement, default: nil         # SessionWithItem JSON when the reported item was unanswered
:message, default: nil             # German confirmation from the API (ReportResult.message)
```

## Ui::RuleCardScreen

GET /regeln/:slug (screen S7) and GET /regeln (index).

```
:card, default: nil                   # RuleCard JSON: { id, title, rc_codes, reviewed, url, variant: { cefr_min, rule, table: {headers, rows}|nil, examples: ["... **bold** ..."], mistake, hook } }
:cards, default: -> { [] }            # index: [{ id, title, cefr, url }]
:back_path, default: nil              # String or nil; the "Zurück" link (rule cards open from feedback and recap)
:practice, default: true              # shows the "Üben" button
```

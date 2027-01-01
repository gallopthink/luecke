# Rows 15-18 of docs/api-contract.md in HTML: start a round, show its current exercise (read-only), advance to the next one.
class RoundsController < ApplicationController
  before_action :require_user!, except: :create

  # POST /runden creates the guest identity + cookie on the first click (AC-39), then the round.
  def create
    # First practice ever (language not asked yet): the dedicated language page first; its buttons post back here with the choice.
    return redirect_to(language_prompt_path, status: :see_other) if params[:translation_language].blank? && params[:abandon_current] != "1" && current_user&.translation_language.nil?

    ensure_identity!
    save_translation_language(params[:translation_language]) if params[:translation_language].present?
    # Auto: when the learner keeps missing n-Deklination words the next "Üben" opens the word drill instead of a round.
    if params[:abandon_current] != "1" && (drill = Learning::WordDrillPlay.next_for(current_user))
      return redirect_to(word_drill_path(drill.public_id), status: :see_other)
    end

    started = Learning::Play.start(current_user, abandon_current: params[:abandon_current] == "1")
    redirect_to round_exercise_path(started.session.public_id), status: :see_other
  rescue AppError => e
    raise unless e.code == "session_in_progress"

    redirect_to round_exercise_path(e.details[:session_id]), status: :see_other
  end

  # Read-only (no side effects on GET): the unanswered item, or the last answered one with its stored feedback and "Weiter".
  def exercise
    session = Learning::Play.session!(current_user, params[:id])
    if session.completed?
      # back from the quick gender/case question after the round's LAST answer: its correction first, then "Weiter" leads to the
      # recap (owner, 2026-12-18: "the correction of the original exercise never came through")
      if params[:korrektur].present? && (item = Learning::Play.visible_item(session))
        @screen = exercise_screen(session, item)
        return render :exercise
      end
      return redirect_to(round_recap_path(session.public_id), status: :see_other)
    end

    if session.abandoned? || Learning::Session.expired?(session, Time.current, Learning::Config.params)
      @screen = Ui::ExerciseScreen.new(round_id: session.public_id, state: :expired, item: nil, recap_path: round_recap_path(session.public_id))
      return render :exercise
    end

    item = Learning::Play.visible_item(session) || Learning::Play.next_item(session)
    # the stuck rule's cue as a screen of its own before its sentence (Learning::Repair.cue_due?)
    if Learning::Repair.cue_due?(session, item)
      Learning::Repair.cue_shown!(session, item)
      @cue = Learning::Repair.cue_screen(session, cefr: current_user.try(:level_estimate).presence || "B1")
      @round_id = session.public_id
      return render :focus
    end
    @screen = exercise_screen(session, item)
    @turbo = turbo_title(session)
    @placement_level = item.exercise&.cefr if session.placement # the level check says what it is (owner, 2027-01-01)
  end

  # "Weiter": binds the next item (idempotent while unanswered); after the 10th answer the recap.
  def advance
    session = Learning::Play.session!(current_user, params[:id])
    begin
      Learning::Play.next_item(session)
    rescue AppError => e
      case e.code
      when "session_completed" then return redirect_to(probe_or(round_recap_path(session.public_id)), status: :see_other)
      when "not_found" then nil # abandoned or expired meanwhile: the exercise page explains it
      when "pool_empty"
        @screen = Ui::ExerciseScreen.new(round_id: session.public_id, state: :no_sentence,
                                         item: { position: session.session_items.where.not(status: "replaced").count + 1, of: session.size })
        return render :exercise, status: :service_unavailable
      else raise
      end
    end
    redirect_to(probe_or(round_exercise_path(session.public_id)), status: :see_other)
  end

  private

  # The rule of a turbo round (Learning::Turbo), for the turbo look; nil for a normal round.
  def turbo_title(session)
    code = session.plan.is_a?(Hash) && session.plan["turbo"]
    code && Learning::Turbo.title(code)
  end

  # A gender card waiting after the last answer (Learning::GenderProbe) comes first; the round goes on where it was after it.
  def probe_or(path)
    probe = Learning::GenderProbe.pending(current_user) or return path
    probe.update!(cards: probe.cards.map { |c| c.merge("return_to" => path) }) unless probe.cards.first["return_to"]
    word_drill_path(probe.public_id)
  end

  def save_translation_language(lang)
    lang = lang.to_s
    current_user.update!(translation_language: Content::Glossary::LANGUAGES.key?(lang) ? lang : "no") if current_user.translation_language.nil?
  end

  def exercise_screen(session, item)
    feedback = item.status_answered? ? FeedbackPresenter.for_item(item) : nil
    Ui::ExerciseScreen.new(round_id: session.public_id, state: feedback ? :answered : :ready, item: ItemPresenter.call(item), feedback: feedback)
  end
end

# GET /quiz/:id (current card, or the feedback of the card just answered), POST /quiz/:id/antworten, GET /quiz/:id/auswertung.
class WordDrillsController < ApplicationController
  before_action :require_user!
  before_action :load_drill, except: :create

  # The start screen's own button: the same drill the auto-start opens, available whenever the learner wants it.
  def create
    kind = %w[ndecl gender plural verb prep].include?(params[:kind]) ? params[:kind] : Learning::WordDrillPlay::MIXED
    drill = current_user.word_drills.in_progress.order(:id).last || Learning::WordDrillPlay.start(current_user, kind: kind, reason: "manual")
    return redirect_to(rounds_path, status: :see_other) unless drill # nothing to practise
    redirect_to word_drill_path(drill.public_id), status: :see_other
  end

  def show
    @answered = params[:answered].present? ? params[:answered].to_i : nil
    return redirect_to(word_drill_recap_path(@drill.public_id), status: :see_other) if @drill.completed? && !valid_answered?

    if valid_answered?
      @card = @drill.cards[@answered]
    else
      @answered = nil
      @card = @drill.cards[@drill.position]
    end
  end

  # "Nicht mehr üben" on a looked-up word (Learning::WordDrillPlay.drop_vocab!)
  def drop
    Learning::WordDrillPlay.drop_vocab!(@drill, params[:card].to_i)
    @drill.reload
    return redirect_to(word_drill_recap_path(@drill.public_id), status: :see_other) if @drill.completed?

    redirect_to word_drill_path(@drill.public_id), status: :see_other
  end

  def answer
    index = params[:card].to_i
    # a pair card sends one pick per sentence (answer[0], answer[1])
    answer = params[:answer].respond_to?(:to_unsafe_h) ? params[:answer].to_unsafe_h.sort.map(&:last).join("|") : params[:answer].to_s
    Learning::WordDrillPlay.answer!(@drill, answer: answer, card_index: index, timed_out: params[:timeout] == "1",
                                    elapsed_ms: params[:elapsed_ms].presence&.to_i)
    @drill.reload
    # a gender check inserted after a wrong adjective is asked before that card's correction (owner, 2026-12-13), and its answer leads
    # to the correction
    # the quick questions after an unclear adjective ending come one after another; the last one leads to the correction
    # the quick der/die/das question after a sentence: straight back to THAT sentence's correction, the article result as one line on
    # top (owner, 2026-12-19: "the correction need to be of the original question, not the quick mc test")
    if Learning::GenderProbe.probe?(@drill) && @drill.completed? && (back = @drill.cards.first["return_to"].presence)
      card = @drill.cards.first
      phrase = "#{card["article"]} #{card["lemma"]}"
      if card["result"] then flash[:notice] = t("ui.drill.probe_right", phrase: phrase)
      else flash[:alert] = t("ui.drill.probe_wrong", phrase: phrase, given: card["answer"].to_s)
      end
      return redirect_to(back, status: :see_other)
    end
    origin = @drill.cards[index]&.dig("probe_for") || index
    if @drill.cards[@drill.position]&.dig("probe_for") == origin && !@drill.completed?
      return redirect_to(word_drill_path(@drill.public_id), status: :see_other)
    end
    shown = @drill.cards[index]&.dig("probe_for") || index
    redirect_to word_drill_path(@drill.public_id, answered: shown), status: :see_other
  end

  def recap
    return redirect_to(word_drill_path(@drill.public_id), status: :see_other) unless @drill.completed?
    # a gender probe between two sentences has no recap: straight back to the round
    return redirect_to(@drill.cards.first["return_to"].presence || rounds_path, status: :see_other) if Learning::GenderProbe.probe?(@drill)

    @recap = Learning::WordDrillPlay.recap(@drill)
    @confetti = confetti_for(@recap)
  end

  private

  def load_drill
    @drill = current_user.word_drills.find_by!(public_id: params[:id])
  end

  def valid_answered?
    @answered && @answered >= 0 && @answered < @drill.position
  end

  # More pieces for a better drill, plus some for every word learned for good.
  def confetti_for(recap)
    ratio = recap[:of].positive? ? recap[:correct].fdiv(recap[:of]) : 0.0
    base = Learning::Celebration.perfect?(recap[:correct], recap[:of]) ? 40 : ratio >= 0.8 ? 26 : ratio >= 0.6 ? 14 : 0
    base + [ recap[:newly_learned].size * 8, 24 ].min
  end
end

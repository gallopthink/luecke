class AccountsController < ApplicationController
  before_action :require_user!, except: %i[update_name update_translation_language language]

  def show
    @errors = []
  end

  # The name prompts of the leaderboard and group pages post here with `weiter_zu` (a local path) and come back to that page.
  # A visitor without identity gets a guest at this click (invite landing: name first, then join).
  def update_name
    ensure_identity!
    Accounts::DisplayName.set(current_user, params[:display_name])
    redirect_to local_path(params[:weiter_zu]) || account_path, status: :see_other, notice: t("ui.accounts.name_saved")
  rescue AppError => e
    target = local_path(params[:weiter_zu])
    if target && %w[validation_failed name_locked].include?(e.code)
      flash[:name_error] = name_error_text(e)
      flash[:name_value] = params[:display_name].to_s
      redirect_to target, status: :see_other
    else
      rerender_show(e)
    end
  end

  # GET /sprache: asked once, between the first press on "Üben" and the first exercise (RoundsController#create sends the learner here and
  # takes the answer back). The three buttons post to /runden with the choice.
  def language
    redirect_to root_path if current_user&.translation_language
  end

  # The language of the word popovers: one of Content::Glossary::LANGUAGES, or "no" for none (nil = not asked yet).
  def update_translation_language
    ensure_identity! # a first-time visitor answers this before the first practice: they become a guest at this click
    lang = params[:translation_language].to_s
    current_user.update!(translation_language: Content::Glossary::LANGUAGES.key?(lang) ? lang : "no")
    redirect_to local_path(params[:weiter_zu]) || account_path, status: :see_other, notice: t("ui.accounts.language_saved")
  end

  def update_password
    raise AppError.new("forbidden") unless current_user.registered?

    Accounts::ChangePassword.call(user: current_user, current_password: params[:current_password],
                                  new_password: params[:new_password], keep_token: Current.auth_token)
    redirect_to account_path, status: :see_other, notice: t("ui.accounts.password_changed")
  rescue AppError => e
    rerender_show(e)
  end

  # Re-authenticated erasure: registered users type their password, guests tick the confirmation box.
  def destroy
    Accounts::Erase.call(user: current_user, password: params[:password], confirmed: params[:confirm] == "1")
    clear_identity_cookie
    clear_pending_merge_cookie
    redirect_to root_path, status: :see_other, notice: t("ui.accounts.deleted")
  rescue AppError => e
    rerender_show(e)
  end

  private

  # "taken" / "not_allowed" / "length" / "locked" in the wording of the name prompts.
  def name_error_text(error)
    code = error.code == "name_locked" ? "locked" : Array(error.details&.dig(:codes, "display_name")).first
    t("ui.leaderboard.name_errors.#{code}", default: error.message)
  end

  def rerender_show(error)
    raise unless %w[validation_failed invalid_credentials name_locked].include?(error.code)

    @errors = error_messages(error)
    render :show, status: :unprocessable_entity
  end
end

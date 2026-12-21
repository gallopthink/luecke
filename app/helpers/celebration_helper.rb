# The level-up celebration (LevelUpsController): a silent 10 s loop of Kennedy in Berlin per level (public/celebrations/<LEVEL>.mp4/.webm,
# poster <LEVEL>.jpg), cut from the public-domain film of his speech of 26 June 1963 (US federal government work), with the pun
# "Ich bin ein <Level>-Liner." laid over it as a subtitle, word by word, and one link for the historical context.
module CelebrationHelper
  LEVELS = %w[A2 B1 B2 C1 C2].freeze
  CONTEXT_URL = "https://www.jfklibrary.org/learn/about-jfk/historic-speeches/remarks-at-the-rudolph-wilde-platz-berlin"

  # One scene per level, all from the same film: A2 a laughing woman in the crowd, B1 a woman with a camera, B2 the crowd, C1 Kennedy himself.
  SOURCES = Hash.new(CONTEXT_URL).freeze

  def celebration?(level) = LEVELS.include?(level.to_s)

  def celebration_media(level)
    return nil unless celebration?(level)
    dir = Rails.public_path.join("celebrations")
    # A hand-made <LEVEL>.gif wins over the film clip: it is shown as the picture itself.
    return { file: "#{level}.gif", video: nil, source: SOURCES[level.to_s] } if dir.join("#{level}.gif").exist?
    return nil unless dir.join("#{level}.jpg").exist?

    video = Rails.public_path.join("celebrations", "#{level}.mp4").exist?
    { file: "#{level}.jpg", video: (level.to_s if video), source: SOURCES[level.to_s] }
  end

  # The pun laid over the film like a subtitle, word by word (the words fade in one after the other, see .levelup__w).
  def celebration_subtitle(level)
    words = t("ui.level_up.subtitle_#{level.to_s.downcase}").split
    safe_join(words.each_with_index.map { |w, i| content_tag(:span, w, class: "levelup__w levelup__w--#{[ i + 1, 7 ].min}") }, " ")
  end
end

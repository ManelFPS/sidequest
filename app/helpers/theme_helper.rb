module ThemeHelper
  THEMES = %w[light dark].freeze

  # The theme the user picked with the toggle (saved in a cookie by
  # theme_controller.js), or nil before they ever pick one. With nil the
  # layout renders dark and a small script in <head> follows the device's
  # light/dark setting before the page paints.
  def chosen_theme
    cookies[:theme].presence_in(THEMES)
  end
end

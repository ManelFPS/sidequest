module ApplicationHelper
  # Every app/assets/images file whose name starts with "avatar" (jpg and gif).
  AVATAR_IMAGES = Dir.children(Rails.root.join("app/assets/images")).grep(/\Aavatar/).sort.freeze

  # The random sidebar avatar: a new one on each full page load (refresh), never the
  # same twice in a row. Turbo's own page visits send X-Turbo-Request-Id and
  # keep the current one, so it doesn't change on every click.
  def sidebar_avatar
    @sidebar_avatar ||= begin # the same one everywhere on the page
      current = session[:avatar]
      keep = request.headers["X-Turbo-Request-Id"].present? && AVATAR_IMAGES.include?(current)
      session[:avatar] = keep ? current : (AVATAR_IMAGES - [current]).sample
    end
  end

  def sidebar_link(label, path, icon:)
    active = current_page?(path)
    link_to path, class: ["sidebar-link", ("active" if active)].compact.join(" "),
                  'aria-current': (active ? "page" : nil) do
      safe_join([render("shared/icons/#{icon}"), tag.span(label)])
    end
  end

  def show_sidebar?
    user_signed_in? &&
      (!devise_controller? || controller_name == "registrations") && # the profile page
      !(controller_name == "pages" && action_name == "home")
  end
end

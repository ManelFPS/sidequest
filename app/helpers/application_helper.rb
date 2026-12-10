module ApplicationHelper
  def sidebar_link(label, path, icon:)
    active = current_page?(path)
    link_to path, class: ["sidebar-link", ("active" if active)].compact.join(" "),
                  'aria-current': (active ? "page" : nil) do
      safe_join([render("shared/icons/#{icon}"), tag.span(label)])
    end
  end

  def show_sidebar?
    user_signed_in? &&
      !devise_controller? &&
      !(controller_name == "pages" && action_name == "home")
  end
end

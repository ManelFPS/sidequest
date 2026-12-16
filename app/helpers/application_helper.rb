module ApplicationHelper
  # Every price and budget: "$12", "€12.50", in the event's currency (symbol first everywhere).
  def money(amount, event)
    event.format_money(amount)
  end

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

  # The event-only sidebar links and the top bar's SideKick button are for the event's own
  # organizer. Guest pages also set @event, and a signed-in organizer can open someone
  # else's invite link: those pages would refuse them anyway.
  def own_event?(event)
    event&.persisted? && event.group.user_id == current_user.id
  end

  # Phones: SideKick is buried below the dashboard, so the top bar gets a shortcut.
  def show_sidekick_topbar_button?
    own_event?(@event) && !@event.final_plan? && controller_name != "ai_chats"
  end

  # The header of a folding section (fold_controller.js): the section's title, an optional
  # count, and a chevron; clicking it shows or hides the body with id body_id.
  def fold_toggle(title, body_id:, open:, count: nil, heading: :h5, heading_class: "h5 card-title")
    label = safe_join([
      content_tag(heading, title, class: "#{heading_class} mb-0"),
      (tag.span(count, class: "badge rounded-pill border text-body-secondary fw-medium") if count),
      tag.span("▾", class: "fold-chevron ms-auto", aria: { hidden: true })
    ].compact)

    button_tag label, type: "button", class: "fold-toggle",
                      aria: { expanded: open, controls: body_id },
                      data: { action: "fold#toggle", fold_target: "toggle" }
  end

  # Invite-link pages (Guests::*): without the sidebar they get a slim header with the logo,
  # so guests see whose app this is.
  def guest_page?
    controller_path.start_with?("guests/")
  end

  def show_sidebar?
    user_signed_in? # the profile page
  end
end

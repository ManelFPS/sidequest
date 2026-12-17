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
      safe_join([pixel_art(icon), tag.span(label), (pixel_art("flag", css_class: "sidebar-link-flag") if active)])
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

  # The arrow of a folding card (fold_controller.js, or fold_group_controller.js for a card
  # whose items fold one by one): a mint chevron in the card's top-right corner that points
  # down while folded and up when open. Clicking the card folds too; the arrow shows the state
  # and is the keyboard/screen-reader way in. label names what it folds ("Participants").
  def fold_arrow(label:, open:, controls:, controller: "fold")
    chevron = tag.svg(tag.polyline(points: "6 9 12 15 18 9"),
                      viewBox: "0 0 24 24", width: 18, height: 18, fill: "none", stroke: "currentColor",
                      "stroke-width": 3.5, "stroke-linecap": "round", "stroke-linejoin": "round",
                      aria: { hidden: true })

    button_tag chevron, type: "button", class: "fold-arrow", title: "Show or hide",
                        aria: { label: "Show or hide #{label}", expanded: open, controls: controls },
                        data: { action: "#{controller}#toggle", "#{controller.underscore}_target": "toggle" }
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

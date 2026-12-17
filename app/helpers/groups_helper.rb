module GroupsHelper
  # A group's picture: the organizer's own photo, or else its ready-made band (group_band).
  # size: :card (My groups, Home), :banner (group page, form preview).
  # name: shown on the picture (Home's group cards), over a shade when it's a photo.
  def group_picture(group, size: :card, name: nil)
    return group_band(group.picture, size: size, name: name) unless group.show_photo?

    tag.div class: "group-band group-band--#{size} group-band--photo" do
      safe_join([image_tag(group_photo_source(group), alt: "", class: "group-band__photo"),
                 (tag.span(name, class: "group-band__name") if name)].compact)
    end
  end

  # A ready-made picture (Group::PICTURE_TONES): a gradient in the picture's tone, its icon as a
  # faint diagonal pattern (a CSS mask, so one pattern serves both themes) and as a badge on
  # the right. size: :card, :banner or :option (the form's picker).
  def group_band(picture, size: :card, name: nil)
    picture = Group::PICTURES.include?(picture) ? picture : Group::PICTURES.first

    tag.div class: "group-band group-band--#{size} icon-tile--#{Group::PICTURE_TONES[picture]}",
            style: "--band-pattern: url('#{group_band_pattern(picture)}')" do
      safe_join([(tag.span(name, class: "group-band__name") if name),
                 tag.span(render("shared/icons/groups/#{picture}"), class: "group-band__badge")].compact)
    end
  end

  # The photo's URL (the organizer's photos are served by GroupPhotosController).
  # v: a new photo gets a new URL, so browsers can cache it for long.
  def group_photo_source(group)
    group_photo_path(group, v: group.photo.updated_at.to_fs(:usec))
  end

  private

  # Two copies of the picture's icon in a 64px tile, as an SVG data URL for the band's mask.
  def group_band_pattern(picture)
    @group_band_patterns ||= {}
    @group_band_patterns[picture] ||= begin
      paths = render("shared/icons/groups/#{picture}")[%r{<svg.*?>(.*)</svg>}m, 1]
      icon = ->(at) { %(<svg x="#{at}" y="#{at}" width="22" height="22" viewBox="0 0 24 24" fill="none" stroke="black" stroke-width="2" stroke-linecap="round" stroke-linejoin="round">#{paths}</svg>) }
      svg = %(<svg xmlns="http://www.w3.org/2000/svg" width="64" height="64">#{icon.call(8)}#{icon.call(40)}</svg>)
      "data:image/svg+xml,#{ERB::Util.url_encode(svg.squish)}"
    end
  end
end

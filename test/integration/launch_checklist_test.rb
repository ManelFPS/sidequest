require "test_helper"

# Le Wagon's launch checklist: title, Open Graph tags, share image, custom error pages.
class LaunchChecklistTest < ActionDispatch::IntegrationTest
  test "the landing page has a long enough title and the share card tags" do
    get root_path

    assert_select "title", text: "SideQuest – Plan less. Meet more."
    assert_operator css_select("title").first.text.length, :>, 20
    assert_select "meta[name=description][content]"
    %w[og:title og:description og:type og:url og:image].each do |property|
      assert_select "meta[property='#{property}'][content]", 1, "missing #{property}"
    end
    assert_select "meta[property='og:image'][content='http://www.example.com/images/og-image.png']"
  end

  test "pages set their own title, escaped once" do
    event = create_event
    event.update!(name: "Sam's birthday")
    sign_in event.group.user

    get event_path(event)

    assert_select "title", text: "Sam's birthday | SideQuest"
    assert_includes response.body, "<title>Sam&#39;s birthday | SideQuest</title>"
  end

  test "the 404, 422 and 500 pages are ours, not Rails' defaults" do
    %w[404 422 500].each do |code|
      page = Rails.root.join("public/#{code}.html").read
      assert_no_match(/rails-default-error-page|doesn't exist \(404|Rails/, page, "#{code}.html")
      assert_includes page, "Back to SideQuest"
    end
    assert Rails.root.join("public/images/logo-dark.png").exist?
  end

  test "the share image is 1200×630 and under 1 MB" do
    path = Rails.root.join("public/images/og-image.png")
    image = Vips::Image.new_from_file(path.to_s)

    assert_equal [1200, 630], [image.width, image.height]
    assert_operator path.size, :<, 1.megabyte
  end
end

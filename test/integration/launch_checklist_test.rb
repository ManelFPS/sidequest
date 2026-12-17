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
end

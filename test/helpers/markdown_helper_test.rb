require "test_helper"

class MarkdownHelperTest < ActionView::TestCase
  test "SideKick's replies keep links but never load images or raw HTML" do
    html = render_markdown(<<~MD)
      **Bowling** at [Bowlero](https://www.bowlero.com)
      ![x](https://evil.example/?d=budgets) <img src="https://evil.example/a"> [bad](javascript:alert(1))
    MD

    assert_includes html, "<strong>Bowling</strong>"
    assert_includes html, '<a href="https://www.bowlero.com">Bowlero</a>'
    assert_not_includes html, "<img"
    assert_not_includes html, "href=\"javascript" # shown as text, not a link
  end
end

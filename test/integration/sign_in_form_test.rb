require "test_helper"

class SignInFormTest < ActionDispatch::IntegrationTest
  test "the animated password field is still a normal, labelled password field" do
    get new_user_session_path

    assert_select "label[for=user_password]", text: "Password"
    assert_select "[data-controller=password-line] input#user_password[type=password]" do |inputs|
      assert_equal "user[password]", inputs.first["name"]
      assert_equal "current-password", inputs.first["autocomplete"]
      assert_nil inputs.first["value"]
    end
  end

  # password_line_controller.js tells a wrong password from a right one by these statuses.
  test "a wrong password answers with an error status, the right one with a redirect" do
    user = User.create!(name: "Ana", email: "sign-in-form@example.com", password: "password123")

    post user_session_path, params: { user: { email: user.email, password: "wrong" } }
    assert_response :unprocessable_content

    post user_session_path, params: { user: { email: user.email, password: "password123" } }
    assert_response :see_other
  end
end

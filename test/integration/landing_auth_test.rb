require "test_helper"

# Signing in, signing up and "Forgot password?" all happen on the landing page.
class LandingAuthTest < ActionDispatch::IntegrationTest
  setup do
    @organizer = create_organizer
  end

  test "the landing page shows the sign-in card with an email field" do
    get root_path

    assert_response :success
    assert_select ".landing-page .sq-logo img.sq-logo-dark[alt=SideQuest]"
    assert_select ".landing-page .sq-logo img.sq-logo-light[alt=SideQuest]"
    # Tab icon: fingerprinted asset URL, so a new image can't be hidden by the browser's cache.
    assert_select "link[rel=icon][href^='/assets/icon-'][href$='.png']"
    assert_select "link[rel=apple-touch-icon][href^='/assets/icon-']"
    assert_select "h2", "Welcome back"
    assert_select "form[action=?] input[type=email]", user_session_path
  end

  test "signing in from the landing page goes to the home page" do
    post user_session_path, params: { user: { email: @organizer.email, password: "password123" } }

    assert_redirected_to root_path
  end

  test "a wrong password shows the landing page again with the error" do
    post user_session_path, params: { user: { email: @organizer.email, password: "wrong" } }

    assert_response :unprocessable_content
    assert_select ".landing-page h2", "Welcome back"
    assert_select ".alert", /Invalid email or password/i
  end

  test "signing up from the landing page goes to the home page" do
    assert_difference -> { User.count }, 1 do
      post user_registration_path, params: { user: { name: "Ana", email: "ana@example.com",
                                                     password: "secret123", password_confirmation: "secret123" } }
    end

    assert_redirected_to root_path
  end

  test "a sign-up error shows the create account card with the error" do
    post user_registration_path, params: { user: { name: "Ana", email: @organizer.email,
                                                   password: "secret123", password_confirmation: "secret123" } }

    assert_response :unprocessable_content
    assert_select ".landing-page h2", "Create your account"
    assert_match "has already been taken", response.body
  end

  test "forgot password returns to the landing page with a message" do
    post user_password_path, params: { user: { email: @organizer.email } }
    follow_redirect!

    assert_select ".landing-page h2", "Welcome back"
    assert_select ".alert", /email with instructions/i
  end

  test "the link from the reset email shows the new password card" do
    token = @organizer.send_reset_password_instructions

    get edit_user_password_path(reset_password_token: token)

    assert_response :success
    assert_select ".landing-page h2", "Choose a new password"
    assert_select "input[type=hidden][value=?]", token
  end
end

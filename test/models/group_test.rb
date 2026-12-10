require "test_helper"

class GroupTest < ActiveSupport::TestCase
  test "group must have a name" do
    # There is no users fixture: create_organizer comes from test/support/participant_test_data.rb
    group = Group.new(user: create_organizer, name: nil)

    assert_not group.valid?
    assert_includes group.errors[:name], "can't be blank"
  end
end

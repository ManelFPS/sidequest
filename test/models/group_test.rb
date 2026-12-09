require "test_helper"

class GroupTest < ActiveSupport::TestCase
  test "group must have a name" do
    group = Group.new(user: users(:one), name: nil)

    assert_not group.valid?
    assert_includes group.errors[:name], "can't be blank"
  end
end

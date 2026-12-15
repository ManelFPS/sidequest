require "test_helper"

class SentryScrubberTest < ActiveSupport::TestCase
  test "invite tokens, calendar ids and token parameters are hidden" do
    assert_equal "https://sq.example/invite/[FILTERED]", SentryScrubber.scrub("https://sq.example/invite/aB3dEf9GhJ")
    assert_equal "/invite/[FILTERED]?ref=wa", SentryScrubber.scrub("/invite/aB3dEf9GhJ?ref=wa")
    assert_equal "/calendar/[FILTERED].ics", SentryScrubber.scrub("/calendar/eyJfcmFpbHMi--abc123.ics")
    assert_equal "page=2&token=[FILTERED]", SentryScrubber.scrub("page=2&token=secret123")
    assert_equal "guest_participant_token=[FILTERED]", SentryScrubber.scrub("guest_participant_token=secret123")
  end

  test "ordinary URLs and other values are left alone" do
    assert_equal "https://sq.example/events/12/polls/new", SentryScrubber.scrub("https://sq.example/events/12/polls/new")
    assert_nil SentryScrubber.scrub(nil)
    assert_equal 42, SentryScrubber.scrub(42)
  end

  test "hashes and arrays are cleaned all the way down" do
    headers = { "Referer" => "https://sq.example/invite/aB3dEf9GhJ", "Accept" => "text/html" }

    assert_equal({ "Referer" => "https://sq.example/invite/[FILTERED]", "Accept" => "text/html" },
                 SentryScrubber.scrub(headers))
    assert_equal ["/invite/[FILTERED]"], SentryScrubber.scrub(["/invite/aB3dEf9GhJ"])
  end
end

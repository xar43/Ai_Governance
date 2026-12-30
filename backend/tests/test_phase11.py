from datetime import datetime, timedelta, timezone
from pathlib import Path
import sys
import pytest
from fastapi import HTTPException
from pydantic import ValidationError

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from community import Post, Action, can_read, project, validate, participate
from ripple import Boost, rate


def test_common_quota_is_rolling_and_expires():
    now = datetime.now(timezone.utc)
    times = [now - timedelta(minutes=i) for i in range(8)]
    with pytest.raises(HTTPException) as failure:
        rate(times, now)
    assert (
        failure.value.status_code == 429
        and int(failure.value.headers["Retry-After"]) > 0
    )
    assert len(rate(times, now + timedelta(minutes=53))) == 8
    with pytest.raises(ValidationError):
        Boost(id="case", action="quick", ward="another ward")


def test_notice_expiry_and_forged_source():
    row = dict(type="notice", area="a", until=10, authorId="u", managed=True)
    assert can_read(row, "y", ["a"], set(), 9)
    assert not can_read(row, "y", ["b"], set(), 9)
    assert not can_read(row, "u", ["a"], set(), 10)
    assert not can_read(row, "y", ["a"], {"u"}, 9)
    with pytest.raises(ValidationError):
        Post(type="notice", title="Test", area="a", department="Water")


@pytest.mark.parametrize(
    "choices",
    [["only"], ["हिन्दी", " हिन्दी "], ["A  B", "a b"], ["a", " "], ["a", "b" * 81]],
)
def test_bad_choices(choices):
    with pytest.raises(HTTPException):
        validate(Post(type="poll", title="Choose", options=choices, until=11), 10)


def test_vote_private_and_immutable():
    row = dict(
        type="poll",
        authorId="author",
        managed=True,
        until=100,
        pollOptions=[dict(text=x, votes=0) for x in "ab"],
    )
    vote = Action(id="poll", action="vote", choice=0)
    participate(row, "voter", vote, 99)
    for uid, t in [("voter", 99), ("new", 100)]:
        with pytest.raises(HTTPException):
            participate(row, uid, vote, t)
    output = project(row, "other", 101)
    assert "voter" not in str(output) and output["choice"] is None and output["closed"]
    assert output["options"][0]["votes"] == 1


def test_drive_leave_and_cutoff():
    row = dict(type="drive", authorId="host", managed=True, until=10, capacity=1)
    join = Action(id="d", action="join")
    participate(row, "first", join, 8)
    participate(row, "first", join, 9)
    assert row["attendeeIds"] == ["first"]
    participate(row, "first", Action(id="d", action="leave"), 9)
    participate(row, "second", join, 9)
    with pytest.raises(HTTPException):
        participate(row, "third", join, 10)
    assert project(row, "second", 10)["joined"] and "attendeeIds" not in project(
        row, "second", 10
    )

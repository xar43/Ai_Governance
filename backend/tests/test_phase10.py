"""Discovery contract with more than ten pages and identical sort values."""

from datetime import datetime, timedelta, timezone
from pathlib import Path
import sys
import pytest

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from discovery import Search, page, inside, pin

T = datetime(2026, 8, 30, tzinfo=timezone.utc)


def case(**kwargs):
    return {
        **dict(
            createdAt=T - timedelta(days=8),
            status="submitted",
            jurisdiction="demo|north",
            category="Roads",
            upvotes=1,
            priority="normal",
            latitude=20.71822,
            longitude=77.11233,
        ),
        **kwargs,
    }


def test_cursor_exhausts_all_pages_despite_new_posts():
    rows = [(f"r{i:03}", case()) for i in range(235)]
    query = Search(sort="Most supported", limit=20)
    seen = []
    while True:
        result = page(rows, set(), set(), query, T)
        seen.extend(r["id"] for r in result["items"])
        if not result["cursor"]:
            break
        rows.insert(0, ("later", case(createdAt=T + timedelta(seconds=1))))
        query = Search(sort="Most supported", limit=20, cursor=result["cursor"])
    assert seen == [f"r{i:03}" for i in range(235)]


def test_high_rank_and_old_critical_are_visible():
    rows = [(str(i), case()) for i in range(230)]
    rows.extend(
        [
            (
                "urgent",
                case(upvotes=0, priority="critical", createdAt=T - timedelta(days=60)),
            ),
            ("popular", case(upvotes=500, createdAt=T - timedelta(days=40))),
        ]
    )
    for rank, first in [
        ("Most supported", "popular"),
        ("Critical", "urgent"),
        ("Oldest unanswered", "urgent"),
        ("Long pending", "urgent"),
        ("No update", "urgent"),
    ]:
        view = page(rows, set(), set(), Search(sort=rank, status="Open"), T)
        assert view["items"][0]["id"] == first
        assert view["attention"]["Critical"] == 1


def test_filtered_list_and_pins_hide_blocked_and_private_content():
    rows = [
        ("a", case(title="सड़क में गड्ढा")),
        ("b", case(title="सड़क में गड्ढा", latitude=None)),
        ("c", case(title="सड़क में गड्ढा", reporterId="block")),
        ("d", case(title="सड़क में गड्ढा", hidden=True)),
        ("e", case(title="सड़क में गड्ढा", jurisdiction="demo|other")),
        ("f", case(title="सड़क में गड्ढा", category="Other")),
    ]
    result = page(
        rows,
        set(),
        {"block"},
        Search(query=" सड़क   गड्ढा  ", area=" DEMO|NORTH ", category="Roads"),
        T,
    )
    assert [i["point"] for i in result["items"]] == [[20.72, 77.11], None]
    assert len(result["items"]) == result["counts"]["All"] == 2
    assert page(rows, set(), set(), Search(query="absent"), T)["items"] == []
    assert page(rows, set(), set(), Search(area="unknown"), T)["items"] == []


def test_review_and_overdue_are_trusted_and_distinct():
    base = case(
        version=3,
        decisionSource="officer",
        responseTargetHours=48,
        responseSource="platform",
        policyVersion="v1",
    )
    rows = [
        (s, dict(base, status=s))
        for s in ("rejected", "resolution_submitted", "resolved", "submitted")
    ]
    rows.append(("fixed", dict(base, status="resolved", citizenConfirmedAt=T)))
    view = page(rows, {"rejected", "resolution_submitted"}, set(), Search(), T)
    assert view["counts"]["Fixed"] == 1
    assert view["counts"]["Needs my review"] == 2
    assert view["counts"]["Overdue"] == 2
    assert view["counts"]["Action needed"] == 2
    assert (
        page(rows, set(), set(), Search(status="Fixed"), T)["items"][0]["id"] == "fixed"
    )


def test_invalid_or_legacy_pins_and_dateline():
    assert not pin(case(latitude=28.61, longitude=77.21, locationSource="legacy"))
    assert inside([5, -179], (0, 170, 10, -170))
    assert not inside([5, 0], (0, 170, 10, -170))
    assert not inside(None, (0, 0, 1, 1))
    with pytest.raises(Exception, match="Invalid map area"):
        page([], set(), set(), Search(bounds=(20, 10, 5, 50)), T)

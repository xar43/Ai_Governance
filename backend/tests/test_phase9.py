from datetime import datetime, timezone, timedelta
from pathlib import Path
import sys
import pytest

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
import alerts
import followup


@pytest.mark.parametrize("hour,quiet", [(23, True), (6, True), (7, False), (21, False)])
def test_quiet_hours(hour, quiet):
    assert (
        alerts.quiet(
            {"start": 22, "end": 7}, datetime(2026, 1, 1, hour, tzinfo=timezone.utc)
        )
        is quiet
    )


def test_local_clock_and_disabled_quiet_period():
    t = datetime(2026, 1, 1, 18, tzinfo=timezone.utc)
    assert alerts.quiet({"start": 22, "end": 7, "offset": 330}, t)
    assert not alerts.quiet({"start": 0, "end": 0}, t)


def test_followup_respects_revised_dates():
    t = datetime.now(timezone.utc)
    c = dict(
        status="in_progress", firstResponseAt=t, expectedFix=t - timedelta(hours=1)
    )
    assert followup.late(c, t)
    assert not followup.late(dict(c, expectedFix=t + timedelta(days=2)), t)
    assert not followup.late(dict(c, hidden=True), t)
    assert not followup.late(dict(c, status="withdrawn"), t)


def test_department_coverage_requires_matching_city_ward_and_id():
    config = {"offices": {"pwd": {"city": "Demo", "wards": ["North"]}}}
    assert followup.mapped(config, dict(department="pwd", jurisdiction="demo|north"))
    assert not followup.mapped(
        config, dict(department="pwd", jurisdiction="demo|south")
    )
    assert not followup.mapped(
        config, dict(department="Unknown pwd", jurisdiction="demo|north")
    )

from pathlib import Path
import sys
import pytest

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
import casework
import participation


@pytest.mark.parametrize(
    "lat,lng,lat2,lng2",
    [
        (28.61, 77.21, 28.6117, 77.21),
        (0, 179.9995, 0, -179.9995),
        (89.9995, 90, 89.9995, -90),
    ],
)
def test_nearby_area_does_not_miss_grid_edges(lat, lng, lat2, lng2):
    assert participation.distance(lat, lng, lat2, lng2) < 200
    cells = casework.neighbor_cells(lat, lng)
    assert len(set(cells)) == 27
    assert casework.cell_id(lat2, lng2) in cells


def test_plausible_private_fields_are_never_forwarded():
    case = dict(
        title="private",
        category="private",
        description="private",
        status="resolved",
        reporterId="private",
        location="private",
        externalTicket="private",
        latitude=28.615438,
        longitude=77.213497,
        imageUrls=["private"],
    )
    data = participation.projection(case)
    assert set(data) == {"title", "stage", "area", "support", "created"}
    assert data["stage"] == "pending"
    assert all(token not in str(data) for token in ("private", "615438", "213497"))
    assert participation.projection(dict(case, status="withdrawn")) == {
        "title": "Withdrawn report",
        "stage": "withdrawn",
    }


def test_unicode_matches_keep_hindi_words():
    assert "सड़क" in participation.words("सड़क टूटी है")

from pathlib import Path
import sys
import pytest
from pydantic import ValidationError

sys.path.insert(0,str(Path(__file__).resolve().parents[1]))
from casework import Submission, exposure

def report(**values):
    return Submission(**dict(dict(id="phase4", title=" Issue ", description="", category="Other",
             location="School", landmark="School", declaration="report-v1", priority="Medium"), **values))

@pytest.mark.parametrize("length", [2,3,200,201])
def test_title(length):
    text="स"*length
    if length in (2,201):
        with pytest.raises(ValidationError):
            report(title=text)
    else:
        assert report(title=" "+text+" ").title==text

def test_composed_address():
    assert report(location="X"*300,landmark="X"*300).latitude is None
    assert report(location="Park, Ward 2 - 110011", landmark="Park, Ward 2 - 110011",
                  ward="Ward 2",pin="110011").pin=="110011"
    for values in [dict(ward="Ward 3"),dict(location="X"*301),dict(pin="12"),dict(latitude=5),
                   dict(accuracy=1),dict(locationSource="manual",latitude=1,longitude=2),
                   dict(locationSource="gps"),dict(priority="custom"),dict(declaration=None)]:
        with pytest.raises(ValidationError):
            report(**values)

def test_description_and_privacy():
    assert report(description="Issue").description==""
    assert len(report(description="अ\n"*2499+"ok").description)==5000
    with pytest.raises(ValidationError):
        report(description="a"*5001)
    for value in ("House 17","मकान 9", "9834567891","user@example.org","meet at EAST SCHOOL"):
        assert exposure(value,"East School")
    assert not exposure("Blocked drain","East School")

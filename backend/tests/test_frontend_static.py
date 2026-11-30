"""Check IDs referenced by frontend JavaScript exist in the real HTML.
No browser dependency, but does NOT replace a visual end-to-end browser test.
"""
from pathlib import Path
import re
from html.parser import HTMLParser

ROOT=Path(__file__).resolve().parents[2]

class IDs(HTMLParser):
    def __init__(self):
        super().__init__(); self.ids=[]
    def handle_starttag(self, tag, attrs):
        for key, value in attrs:
            if key=='id':self.ids.append(value)

def test_frontend_dom_contract():
    js=(ROOT/'frontend/app.js').read_text(encoding='utf-8')
    html=(ROOT/'frontend/index.html').read_text(encoding='utf-8')
    parser=IDs();parser.feed(html)
    referenced=set(re.findall(r"\bel\(['\"]([^'\"]+)['\"]\)",js))
    # IDs passed as dynamic config values in loadReports(), not through el('literal').
    referenced |= {'reportAppointments','reportTreatments','reportMeasurements'}
    assert len(parser.ids)==len(set(parser.ids)), 'HTML contains duplicated id attributes'
    assert not (referenced-set(parser.ids)), f'IDs absent from HTML: {referenced-set(parser.ids)}'
    assert 'id="sidebar"' in html and "el('sidebar').classList.toggle('open')" in js

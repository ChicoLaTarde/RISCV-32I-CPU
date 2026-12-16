"""Small production-source guards; simulation loops are verification-only."""
from pathlib import Path
import re

root = Path(__file__).resolve().parents[1]
sources = [root / name for name in (root / 'rtl/files.f').read_text().split()]
assert len(sources) == len(set(sources)), 'Duplicate source in manifest'
assert set(sources) == set((root/'rtl').rglob('*.v')) | set((root/'rtl').rglob('*.sv')), 'Manifest missing RTL'
for path in sources:
    text = re.sub(r'/\*.*?\*/|//[^\n]*', '', path.read_text(), flags=re.S)
    assert not re.search(r'\b(generate|endgenerate|genvar|for)\b', text), path
    assert '`default_nettype none' in text, path
    clocks = re.findall(r'@\s*\(\s*(?:posedge|negedge)\s+(\w+)', text)
    assert all(clock == 'i_clk' for clock in clocks), (path, clocks)
print(f'PASS: {len(sources)} production sources; complete manifest, explicit nets, one clock, no generate/for')

"""Sets version name/code in export_presets.cfg for a CI build (not committed)."""
import re
import sys

name, code = sys.argv[1], sys.argv[2]
if code in ("", "auto"):
    # Same rule as local builds: 0.8.0 -> 800, 1.2.3 -> 10203 (always goes up).
    parts = [int(x) for x in (re.findall(r"\d+", name) + ["0", "0", "0"])[:3]]
    code = str(parts[0] * 10000 + parts[1] * 100 + parts[2])
p = "export_presets.cfg"
s = open(p).read()
s = re.sub(r'version/name="[^"]*"', f'version/name="{name}"', s)
s = re.sub(r"version/code=\d+", f"version/code={code}", s)
s = re.sub(r'application/short_version="[^"]*"', f'application/short_version="{name}"', s)
s = re.sub(r'application/version="[^"]*"', f'application/version="{code}"', s)
# Windows wants four numbers: 0.15.0 -> 0.15.0.0
nums = (re.findall(r"\d+", name) + ["0", "0", "0", "0"])[:4]
win = ".".join(nums)
s = re.sub(r'application/file_version="[^"]*"', f'application/file_version="{win}"', s)
s = re.sub(r'application/product_version="[^"]*"', f'application/product_version="{win}"', s)
if len(sys.argv) > 3 and sys.argv[3]:
    s = re.sub(r'application/app_store_team_id="[^"]*"', f'application/app_store_team_id="{sys.argv[3]}"', s)
open(p, "w").write(s)
print(f"version {name} ({code})")

"""Sets version name/code in export_presets.cfg for a CI build (not committed)."""
import re
import sys

name, code = sys.argv[1], sys.argv[2]
p = "export_presets.cfg"
s = open(p).read()
s = re.sub(r'version/name="[^"]*"', f'version/name="{name}"', s)
s = re.sub(r"version/code=\d+", f"version/code={code}", s)
s = re.sub(r'application/short_version="[^"]*"', f'application/short_version="{name}"', s)
s = re.sub(r'application/version="[^"]*"', f'application/version="{code}"', s)
if len(sys.argv) > 3 and sys.argv[3]:
    s = re.sub(r'application/app_store_team_id="[^"]*"', f'application/app_store_team_id="{sys.argv[3]}"', s)
open(p, "w").write(s)
print(f"version {name} ({code})")

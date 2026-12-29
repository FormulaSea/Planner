#!/usr/bin/env python3
"""Adds SmokeHost (shows the widgets for a screenshot) to the CI smoke build only."""
import shutil
from pathlib import Path

main = Path("android/app/src/main")
shutil.copy("tool/smoke/SmokeHost.kt", main / "kotlin/com/formulasea/planner/SmokeHost.kt")
m = main / "AndroidManifest.xml"
s = m.read_text()
if ".SmokeHost" not in s:
    tag = '<activity android:name=".SmokeHost" android:exported="true" android:theme="@android:style/Theme.DeviceDefault.NoActionBar"/>'
    m.write_text(s.replace("    </application>", f"        {tag}\n    </application>"))

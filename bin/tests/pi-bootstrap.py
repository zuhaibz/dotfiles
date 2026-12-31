"""Validate the shared machine manifest and optional platform profiles offline."""
import json
from pathlib import Path
import tomllib

root = Path(__file__).resolve().parents[2]


def manifest(name):
    return tomllib.loads((root / "config/mise" / name).read_text(encoding="utf-8"))["bootstrap"]


base = manifest("config.toml")
assert not base.get("repos")
assert "post-tools" not in base["hooks"]
assert not {"services", "files", "macos"} & base.keys()
assert "brew-cask:karabiner-elements" not in base["packages"]
assert "brew-cask:karabiner-elements" in manifest("config.karabiner.toml")["packages"]
assert "macos" in manifest("config.preferences.toml")
assert "post-packages" in manifest("config.omniwm.toml")["hooks"]
assert "tty1" not in str(manifest("config.arch.toml"))
settings = json.loads((root / "home/.pi/agent/settings.json").read_text(encoding="utf-8"))
for name in ("riker-live", "Developer/karen", "personal-workos-skills"):
    assert name not in str(settings)
print("PROFILES_PASS")

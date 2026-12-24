"""Build every St. Jude model and save both exports.

On a workstation with Blender installed:
    blender --background --python tools/blender/build_all.py

In a bpy-only Python environment (as used for this repository's build):
    python tools/blender/build_all.py
"""
from __future__ import annotations

import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))

import build_architecture
import build_characters
import build_props

if __name__ == "__main__":
    made = []
    made.extend(build_architecture.build_all())
    made.extend(build_props.build_all())
    made.extend(build_characters.build_all())
    print(f"BUILT {len(made)} assets")

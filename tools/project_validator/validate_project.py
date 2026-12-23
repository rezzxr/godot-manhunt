#!/usr/bin/env python3
"""Static project validator for Mercer Syndrome.

Godot is not required: the checks cover the things that break a runtime build
without a compiler pass -- missing resources, blueprint cells that do not exist,
documents or dialogue ids that drifted, singleton API mismatches and scripts that
do not parse at all. Run from the repository root:

    python3 tools/project_validator/validate_project.py

Exit code 0 means no errors. Warnings are printed but do not fail the run.
"""

from __future__ import annotations

import configparser
import glob
import json
import os
import re
import shutil
import subprocess
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
errors: list[str] = []
warnings: list[str] = []

SOLID = set("#W")
KNOWN_SYMBOLS = set("#W.,DTRBSMKCAGHXVLPOEI~N=")
BLOCKING_PROPS = set("TRBSMKCAGHXIEVN")
THEMES = {"asylum", "basement", "city", "archive", "lab", "hospital", "finale"}
PROFILES = {
    "lenny", "guard", "guard_senior", "rizor", "chen", "patient", "orderly",
    "nurse", "voss", "lenny_young",
}
GAMEPLAY_LAYERS = {"hospital", "mercer_city", "ost_arcues"}


def err(message: str) -> None:
    errors.append(message)


def warn(message: str) -> None:
    warnings.append(message)


def rel(path: str) -> str:
    return os.path.relpath(path, ROOT)


def read(path: str) -> str:
    with open(os.path.join(ROOT, path), encoding="utf-8") as handle:
        return handle.read()


def strip_res(value: str) -> str:
    return value.replace("*", "").strip()


def section_text(text: str, name: str) -> str:
    match = re.search(r"^\[" + name + r"\]\s*$", text, re.M)
    if not match:
        return ""
    rest = text[match.end():]
    next_section = re.search(r"^\[", rest, re.M)
    return rest[: next_section.start()] if next_section else rest


def check_project() -> None:
    text = read("project.godot")
    main_match = re.search(r'run/main_scene="([^"]+)"', text)
    main_scene = strip_res(main_match.group(1)) if main_match else ""
    main_file = main_scene.replace("res://", "")
    if not main_scene or not os.path.exists(os.path.join(ROOT, main_file)):
        err(f"main scene missing: {main_scene!r}")
    name_match = re.search(r'config/name="([^"]*)"', text)
    if name_match is None or name_match.group(1) in ("", "Godot Project"):
        warn("project name looks like a placeholder")
    autoload_section = section_text(text, "autoload")
    found_autoloads: dict[str, str] = {}
    for line in autoload_section.splitlines():
        match = re.match(r'^(\w+)="(\*?)(res://[^"]+)"', line.strip())
        if match:
            found_autoloads[match.group(1)] = match.group(3)
    expected_autoloads = [
        "EventBus", "StoryFlags", "GameState", "SettingsManager", "AudioDirector",
        "ItemDatabase", "InventorySystem", "DocumentDB", "DialogueDB", "DialogueRunner",
        "PittyCore", "ObjectiveTracker", "SaveManager", "EndingManager", "SceneRouter",
        "ChapterDirector", "StealthDirector", "GameHUD",
    ]
    for name in expected_autoloads:
        if name not in found_autoloads:
            err(f"autoload missing from project.godot: {name}")
            continue
        target = found_autoloads[name].replace("res://", "")
        if target.endswith(".tscn"):
            scene_text = read(target)
            script_match = re.search(r'path="res://([^"]+\.gd)"', scene_text)
            if script_match:
                target = script_match.group(1)
        if not os.path.exists(os.path.join(ROOT, target)):
            err(f"autoload {name} resolves to missing script: {target}")
    bus_match = re.search(r'buses/default_bus_layout="([^"]+)"', text)
    if bus_match is None:
        err("no audio bus layout configured")
    elif not os.path.exists(os.path.join(ROOT, bus_match.group(1).replace("res://", ""))):
        err(f"audio bus layout missing: {bus_match.group(1)}")
    # input actions: the runtime helper is the source of truth, project.godot mirrors it.
    input_section = section_text(text, "input")
    input_actions = set(re.findall(r'^(\w+)=', input_section, re.M))
    helper = read("scripts/core/input_actions.gd")
    for action in re.findall(r'"([a-z_]+)":\s*\[', helper):
        if action not in input_actions:
            err(f"input action {action} is defined in code but not in project.godot")


def check_resources() -> None:
    scene_count = 0
    for path in glob.glob(os.path.join(ROOT, "**", "*.tscn"), recursive=True):
        if ".godot" in path:
            continue
        scene_count += 1
        text = read(rel(path))
        for match in re.finditer(r'\[ext_resource[^\]]*path="res://([^"]+)"', text):
            resource = match.group(1)
            if not os.path.exists(os.path.join(ROOT, resource)):
                err(f"{rel(path)} references missing resource {resource}")
        if "[node name=" not in text:
            err(f"{rel(path)} has no nodes")
    if scene_count < 18:
        err(f"expected at least 18 scenes, found {scene_count}")
    for path in glob.glob(os.path.join(ROOT, "**", "*.gd"), recursive=True):
        if ".godot" in path:
            continue
        if os.path.getsize(path) == 0:
            err(f"empty script: {rel(path)}")


def load_json(path: str):
    try:
        return json.loads(read(path))
    except FileNotFoundError:
        err(f"missing data file: {path}")
        return {}
    except json.JSONDecodeError as exc:
        err(f"invalid JSON in {path}: {exc}")
        return {}


def load_data() -> dict:
    documents: dict[str, dict] = {}
    for path in sorted(glob.glob(os.path.join(ROOT, "data", "documents", "*.json"))):
        if os.path.basename(path) == "index.json":
            continue
        document = load_json(rel(path))
        if isinstance(document, dict) and "id" in document:
            documents[str(document["id"])] = document
    index = load_json("data/documents/index.json")
    for filename in index.get("documents", []):
        candidate = os.path.join(ROOT, "data", "documents", filename)
        if not os.path.exists(candidate):
            err(f"document index points at missing file: {filename}")
    for document_id, document in documents.items():
        chapter = int(document.get("chapter", 0))
        if not 1 <= chapter <= 8:
            err(f"document {document_id} has chapter {chapter}")
        if not str(document.get("text", "")).strip():
            err(f"document {document_id} has no body text")
    if len(documents) != 33:
        warn(f"expected 33 documents, found {len(documents)}")

    dialogue_data = load_json("data/dialogue/dialogues.json")
    dialogues: dict[str, dict] = dialogue_data.get("dialogues", {})
    for dialogue_id, dialogue in dialogues.items():
        node_ids = {str(node.get("id", "")) for node in dialogue.get("nodes", [])}
        if "start" not in node_ids:
            err(f"dialogue {dialogue_id} has no start node")
        for node in dialogue.get("nodes", []):
            next_id = str(node.get("next", ""))
            if next_id and next_id not in node_ids:
                err(f"dialogue {dialogue_id} node {node.get('id')} jumps to missing {next_id}")
            for choice in node.get("choices", []):
                target = str(choice.get("next", ""))
                if target and target not in node_ids:
                    err(f"dialogue {dialogue_id} choice in {node.get('id')} goes to missing {target}")
                if not str(choice.get("text", "")).strip():
                    err(f"dialogue {dialogue_id} has a choice without text")

    pitty = load_json("data/dialogue/pitty_lines.json")
    pitty_tags = {str(line.get("tag", "")) for line in pitty.get("lines", []) if line.get("tag")}
    if len(pitty_tags) < 40:
        warn(f"expected at least 40 pitty tags, found {len(pitty_tags)}")

    items_data = load_json("data/items/items.json")
    items: dict[str, dict] = {}
    for item in items_data.get("items", []):
        items[str(item.get("id", ""))] = item
    if len(items) < 18:
        warn(f"expected at least 18 items, found {len(items)}")

    chapters_data = load_json("data/story/chapters.json")
    chapters: dict[int, dict] = {}
    for chapter in chapters_data.get("chapters", []):
        chapters[int(chapter.get("number", 0))] = chapter
    if len(chapters) != 8:
        err(f"expected 8 chapters, found {len(chapters)}")

    endings_data = load_json("data/story/endings.json")
    endings = {str(ending.get("id", "")): ending for ending in endings_data.get("endings", [])}
    for ending_id, ending in endings.items():
        if not ending.get("paragraphs"):
            err(f"ending {ending_id} has no paragraphs")

    return {
        "documents": documents,
        "dialogues": dialogues,
        "pitty_tags": pitty_tags,
        "items": items,
        "chapters": chapters,
        "endings": endings,
    }


def parse_registry() -> dict[str, dict]:
    text = read("scripts/story/level_registry.gd")
    levels: dict[str, dict] = {}
    for match in re.finditer(
        r'"(\w+)"\s*:\s*\{(.*?)\n\t\}', text, re.S
    ):
        level_id = match.group(1)
        block = match.group(2)
        scene = re.search(r'"scene"\s*:\s*"([^"]+)"', block)
        chapter = re.search(r'"chapter"\s*:\s*(\d+)', block)
        levels[level_id] = {
            "scene": scene.group(1) if scene else "",
            "chapter": int(chapter.group(1)) if chapter else 0,
        }
    return levels


def check_blueprints(data: dict) -> None:
    blueprint_data = load_json("data/chapters/level_blueprints.json")
    levels: dict[str, dict] = blueprint_data.get("levels", {})
    registry = parse_registry()
    if len(registry) != 11:
        err(f"LevelRegistry should list 11 levels, found {len(registry)}")
    for level_id, entry in registry.items():
        scene = entry["scene"]
        scene_file = scene.replace("res://", "")
        if not scene or not os.path.exists(os.path.join(ROOT, scene_file)):
            err(f"LevelRegistry {level_id} scene missing: {scene}")
            continue
        if not any(part in GAMEPLAY_LAYERS for part in scene.split("/")):
            err(f"LevelRegistry {level_id} scene is outside gameplay folders: {scene}")
        if level_id not in levels:
            err(f"blueprint missing for registered level {level_id}")
    for level_id in levels:
        if level_id not in registry:
            err(f"blueprint {level_id} is not in LevelRegistry")

    documents = data["documents"]
    dialogues = data["dialogues"]
    pitty_tags = data["pitty_tags"]
    items = data["items"]
    chapters = data["chapters"]
    document_uses: dict[str, str] = {}

    for level_id, level in levels.items():
        rows = [str(row) for row in level.get("map", [])]
        if not rows:
            err(f"{level_id}: empty map")
            continue
        width = len(rows[0])
        height = len(rows)
        for index, row in enumerate(rows):
            if len(row) != width:
                err(f"{level_id}: row {index} is {len(row)} wide, expected {width}")
            for symbol in row:
                if symbol not in KNOWN_SYMBOLS:
                    err(f"{level_id}: unknown map symbol {symbol!r}")
        cells = [(x, y) for y, row in enumerate(rows) for x, symbol in enumerate(row)]
        spawns = [cell for cell in cells if rows[cell[1]][cell[0]] == "P"]
        if len(spawns) != 1:
            err(f"{level_id}: expected exactly one player spawn P, found {len(spawns)}")
        if str(level.get("theme", "")) not in THEMES:
            err(f"{level_id}: unknown theme {level.get('theme')!r}")
        chapter = int(level.get("chapter", 0))
        if chapter not in chapters:
            err(f"{level_id}: chapter {chapter} is not defined in chapters.json")

        reachable = _reachable_cells(rows, spawns[0] if spawns else (0, 0))

        def walkable(raw_cell, what: str) -> None:
            if not (isinstance(raw_cell, list) and len(raw_cell) == 2):
                err(f"{level_id}: {what} has malformed cell {raw_cell!r}")
                return
            x, y = int(raw_cell[0]), int(raw_cell[1])
            if not (0 <= x < width and 0 <= y < height):
                err(f"{level_id}: {what} at ({x},{y}) is outside the map")
                return
            symbol = rows[y][x]
            if symbol in SOLID or symbol in BLOCKING_PROPS:
                err(f"{level_id}: {what} at ({x},{y}) sits on non-walkable symbol {symbol!r}")
            elif (x, y) not in reachable:
                err(f"{level_id}: {what} at ({x},{y}) is walled off from the spawn")

        for document in level.get("documents", []):
            document_id = str(document.get("id", ""))
            walkable(document.get("cell"), f"document {document_id}")
            if document_id not in documents:
                err(f"{level_id}: document {document_id} is not in data/documents")
            if document_id in document_uses:
                err(f"document {document_id} placed twice: {document_uses[document_id]} and {level_id}")
            document_uses[document_id] = level_id
        for item in level.get("items", []):
            walkable(item.get("cell"), f"item {item.get('id')}")
            if str(item.get("id", "")) not in items:
                err(f"{level_id}: item {item.get('id')} is not in items.json")
        for guard in level.get("guards", []):
            walkable(guard.get("cell"), f"guard {guard.get('id')}")
            for route_cell in guard.get("route", []):
                walkable(route_cell, f"guard {guard.get('id')} route")
            if str(guard.get("profile", "guard")) not in PROFILES:
                err(f"{level_id}: guard {guard.get('id')} has unknown profile {guard.get('profile')!r}")
        for character in level.get("characters", []):
            walkable(character.get("cell"), f"character {character.get('id')}")
            if str(character.get("profile", "")) not in PROFILES:
                err(f"{level_id}: character {character.get('id')} has unknown profile")
            if not str(character.get("dialogue", "")):
                err(f"{level_id}: character {character.get('id')} has no dialogue id")
            elif str(character.get("dialogue")) not in dialogues:
                err(f"{level_id}: character {character.get('id')} dialogue missing")
        objective_ids = set()
        for objective in level.get("objectives", []):
            objective_id = str(objective.get("id", ""))
            if objective_id in objective_ids:
                err(f"{level_id}: duplicate objective {objective_id}")
            objective_ids.add(objective_id)
            if not str(objective.get("title", "")).strip():
                err(f"{level_id}: objective {objective_id} has no title")
        for switch in level.get("switches", []):
            walkable(switch.get("cell"), f"switch {switch.get('id')}")
            if not str(switch.get("id", "")):
                err(f"{level_id}: switch without id")
            dialogue = str(switch.get("dialogue", ""))
            if dialogue and dialogue not in dialogues:
                err(f"{level_id}: switch {switch.get('id')} dialogue {dialogue} missing")
            objective = str(switch.get("objective", ""))
            if objective and objective not in objective_ids:
                err(f"{level_id}: switch {switch.get('id')} objective {objective} missing")
            required_item = str(switch.get("requires_item", ""))
            if required_item and required_item not in items:
                err(f"{level_id}: switch {switch.get('id')} requires unknown item {required_item}")
        for exit_data in level.get("exits", []):
            walkable(exit_data.get("cell"), "exit")
            if str(exit_data.get("target", "")) not in levels:
                err(f"{level_id}: exit target {exit_data.get('target')} has no blueprint")
            objective = str(exit_data.get("complete_objective", ""))
            if objective and objective not in objective_ids:
                err(f"{level_id}: exit completes unknown objective {objective}")
        trigger_ids = set()
        for trigger in level.get("triggers", []):
            trigger_id = str(trigger.get("id", ""))
            if trigger_id in trigger_ids:
                err(f"{level_id}: duplicate trigger {trigger_id}")
            trigger_ids.add(trigger_id)
            walkable(trigger.get("cell"), f"trigger {trigger_id}")
            dialogue = str(trigger.get("dialogue", ""))
            if dialogue and dialogue not in dialogues:
                err(f"{level_id}: trigger {trigger_id} dialogue {dialogue} missing")
            objective = str(trigger.get("objective", ""))
            if objective and objective not in objective_ids:
                err(f"{level_id}: trigger {trigger_id} objective {objective} missing")
            pitty_tag = str(trigger.get("pitty", ""))
            if pitty_tag and pitty_tag not in pitty_tags:
                err(f"{level_id}: trigger {trigger_id} pitty tag missing: {pitty_tag}")
        for checkpoint in level.get("checkpoints", []):
            walkable(checkpoint.get("cell"), f"checkpoint {checkpoint.get('id')}")
        gate = level.get("gate", {})
        if gate:
            if not str(gate.get("flag", "")):
                err(f"{level_id}: gate has no flag")
            for document_id in gate.get("documents", []):
                if str(document_id) not in documents:
                    err(f"{level_id}: gate needs unknown document {document_id}")
            for switch in gate.get("switches", []):
                if not isinstance(switch, dict) or not switch.get("id"):
                    err(f"{level_id}: gate switch entry is malformed")
        for document_id, objective_id in (level.get("document_objectives", {}) or {}).items():
            if document_id not in documents:
                err(f"{level_id}: document_objectives names unknown document {document_id}")
            elif not any(str(entry.get("id", "")) == document_id for entry in level.get("documents", [])):
                err(f"{level_id}: document_objectives uses unplaced document {document_id}")
            if objective_id not in objective_ids:
                err(f"{level_id}: document_objectives names unknown objective {objective_id}")
        comments = level.get("document_comments", {})
        for document_id, tag in comments.items():
            if document_id not in documents:
                err(f"{level_id}: document_comments names unknown document {document_id}")
            if tag not in pitty_tags:
                err(f"{level_id}: document_comments tag missing from pitty_lines: {tag}")
        if level.get("documents") and not comments:
            warn(f"{level_id}: documents exist but no document_comments pitty tags")

    # Every exit target should belong to the next chapter (or the same chapter).
    for level_id, level in levels.items():
        chapter = int(level.get("chapter", 0))
        for exit_data in level.get("exits", []):
            target = str(exit_data.get("target", ""))
            if target not in levels:
                continue
            target_chapter = int(levels[target].get("chapter", 0))
            if target_chapter < chapter or target_chapter > chapter + 1:
                warn(f"{level_id}: exit jumps from chapter {chapter} to {target_chapter}")
        if int(level.get("chapter", 0)) < 8 and not level.get("exits"):
            err(f"{level_id}: non-final level has no exits")
    for document_id in documents:
        if document_id not in document_uses:
            warn(f"document {document_id} is not placed in any level")


def _reachable_cells(rows: list[str], start: tuple[int, int]) -> set[tuple[int, int]]:
    from collections import deque

    if not rows:
        return set()
    height = len(rows)
    width = len(rows[0])
    if not (0 <= start[0] < width and 0 <= start[1] < height):
        return set()
    queue = deque([start])
    seen = {start}
    while queue:
        x, y = queue.popleft()
        for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            nx, ny = x + dx, y + dy
            if not (0 <= nx < width and 0 <= ny < height):
                continue
            symbol = rows[ny][nx]
            if symbol in SOLID or symbol in BLOCKING_PROPS:
                continue
            if (nx, ny) in seen:
                continue
            seen.add((nx, ny))
            queue.append((nx, ny))
    return seen


def check_story(data: dict) -> None:
    decisions: set[str] = set()
    flags: set[str] = set()
    for dialogue in data["dialogues"].values():
        for node in dialogue.get("nodes", []):
            for entry in [node, *node.get("choices", [])]:
                effects = entry.get("effects", {})
                if effects.get("decision"):
                    decisions.add(str(effects["decision"]))
                flags.update(str(flag) for flag in effects.get("flags", []))
    ending_text = read("scripts/endings/ending_manager.gd")
    for decision in re.findall(r'"([a-z_]+_(?:responsibility|alone|refused|deal|control|blackout)|final_choice_\w+)"', ending_text):
        if decision not in decisions and decision not in flags:
            err(f"EndingManager scores decision {decision!r} that nothing sets")
    if len(data["endings"]) != 3:
        err(f"expected 3 endings, found {len(data['endings'])}")
    for chapter_number, chapter in data["chapters"].items():
        dialogue = str(chapter.get("opening_dialogue", ""))
        if dialogue and dialogue not in data["dialogues"]:
            err(f"chapter {chapter_number} opening dialogue missing: {dialogue}")
        for level_id in chapter.get("levels", []):
            if level_id not in parse_registry():
                err(f"story chapter {chapter_number} names unknown level {level_id}")


def check_script_api() -> None:
    autoloads: dict[str, str] = {}
    for line in read("project.godot").splitlines():
        match = re.match(r'^(\w+)="\*res://([^"]+)"', line.strip())
        if not match:
            continue
        path = match.group(2)
        if path.endswith(".tscn"):
            script_match = re.search(r'path="res://([^"]+\.gd)"', read(path))
            path = script_match.group(1) if script_match else path
        autoloads[match.group(1)] = path
    class_paths: dict[str, str] = {}
    for path in glob.glob(os.path.join(ROOT, "scripts", "**", "*.gd"), recursive=True):
        match = re.search(r"^class_name\s+(\w+)", read(rel(path)), re.M)
        if match:
            class_paths[match.group(1)] = rel(path)
    targets = {**autoloads, **class_paths}
    builtin = {
        "new", "call", "has_method", "free", "queue_free", "get", "set", "connect",
        "emit", "is_connected", "disconnect", "has_signal",
    }
    allowed_members: dict[str, set[str]] = {}
    for name, path in {**class_paths, **autoloads}.items():
        source = read(path)
        members = set(re.findall(r"^(?:static )?func\s+(\w+)", source, re.M))
        members |= set(re.findall(r"^var\s+(\w+)", source, re.M))
        members |= set(re.findall(r"^const\s+(\w+)", source, re.M))
        members |= set(re.findall(r"^signal\s+(\w+)", source, re.M))
        allowed_members[name] = members
    for path in glob.glob(os.path.join(ROOT, "scripts", "**", "*.gd"), recursive=True):
        body = read(rel(path))
        for name, members in allowed_members.items():
            if rel(path) == targets.get(name):
                continue
            for match in re.finditer(r"\b" + name + r"\.(\w+)\b", body):
                member = match.group(1)
                if member in builtin or member in members:
                    continue
                err(f"{rel(path)} uses {name}.{member} which does not exist")
    # pitty tags used literally in code
    tags = data["pitty_tags"]
    for path in glob.glob(os.path.join(ROOT, "scripts", "**", "*.gd"), recursive=True):
        for match in re.finditer(r'request_comment\(\s*"([^"]+)"', read(rel(path))):
            if match.group(1) not in tags:
                err(f"{rel(path)} requests unknown pitty tag {match.group(1)}")


def check_scripts_parse() -> None:
    candidates = [shutil.which("gdparse"), "/tmp/gt/bin/gdparse"]
    executable = next((path for path in candidates if path and os.path.exists(path)), None)
    if executable is None:
        warn("gdparse not available - skipping GDScript parse pass")
        return
    scripts = [
        path for path in glob.glob(os.path.join(ROOT, "scripts", "**", "*.gd"), recursive=True)
    ]
    if len(scripts) < 70:
        warn(f"only {len(scripts)} scripts found - parse pass may be incomplete")
    for path in sorted(scripts):
        result = subprocess.run(
            [executable, path], capture_output=True, text=True, cwd=ROOT
        )
        if result.returncode != 0:
            err(f"gdparse failed for {rel(path)}: {result.stdout.strip() or result.stderr.strip()}")


def main() -> int:
    global data
    check_project()
    check_resources()
    data = load_data()
    check_blueprints(data)
    check_story(data)
    check_script_api()
    check_scripts_parse()
    for message in warnings:
        print(f"WARN  {message}")
    for message in errors:
        print(f"ERROR {message}")
    print("")
    print(f"errors: {len(errors)}   warnings: {len(warnings)}")
    if not errors:
        print("VALIDATION OK")
    return 0 if not errors else 1


if __name__ == "__main__":
    sys.exit(main())

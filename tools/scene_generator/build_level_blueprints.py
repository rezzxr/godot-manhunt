#!/usr/bin/env python3
"""Build data/chapters/level_blueprints.json.

The blueprints are hand-authored ASCII plans combined with spawn tables, guard
routes, documents, items, switches, exits, triggers and gate conditions. The
script validates geometry (row widths, symbols, reachability) and cross checks
dialogue and document ids before writing the JSON the game loads at runtime.

Run:  python3 tools/scene_generator/build_level_blueprints.py
"""

from __future__ import annotations

import json
import sys
from collections import deque
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "data" / "chapters" / "level_blueprints.json"

KNOWN_SYMBOLS = set("#W.,DTRBSMKCAGHXVLPOEI~N=")
SOLID = set("#W")
BLOCKING_PROPS = set("TRBSMKCAGHXIEVN")


def new_map(width: int, height: int):
    return [["#"] * width for _ in range(height)]


def carve(canvas, x0: int, y0: int, x1: int, y1: int, symbol: str = ".") -> None:
    for y in range(y0, y1 + 1):
        for x in range(x0, x1 + 1):
            canvas[y][x] = symbol


def put(canvas, x: int, y: int, symbol: str) -> None:
    canvas[y][x] = symbol


def put_many(canvas, cells, symbol: str) -> None:
    for x, y in cells:
        canvas[y][x] = symbol


def as_rows(canvas) -> list[str]:
    return ["".join(row) for row in canvas]


def walkable(rows: list[str], cell) -> bool:
    x, y = cell
    if y < 0 or y >= len(rows):
        return False
    if x < 0 or x >= len(rows[0]):
        return False
    symbol = rows[y][x]
    if symbol in SOLID:
        return False
    if symbol in BLOCKING_PROPS:
        return False
    return True


def reachable_from(rows: list[str], start, targets) -> list:
    if not walkable(rows, start):
        return list(targets)
    seen = {start}
    queue = deque([start])
    while queue:
        x, y = queue.popleft()
        for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            nxt = (x + dx, y + dy)
            if nxt in seen or not walkable(rows, nxt):
                continue
            seen.add(nxt)
            queue.append(nxt)
    return [t for t in targets if t[1] not in seen]


def objective(objective_id, title, description, optional=False):
    return {
        "id": objective_id,
        "title": title,
        "description": description,
        "optional": optional,
    }


def doc(cell, document_id, height=0.95, yaw=0.0):
    return {"cell": list(cell), "id": document_id, "height": height, "yaw": yaw}


def item(cell, item_id, amount=1, height=0.15):
    return {"cell": list(cell), "id": item_id, "amount": amount, "height": height}


def switch(cell, switch_id, label, starts_on=False, requires_flag="", requires_item="", **extra):
    entry = {
        "cell": list(cell),
        "id": switch_id,
        "label": label,
        "starts_on": starts_on,
        "requires_flag": requires_flag,
        "requires_item": requires_item,
    }
    entry.update(extra)
    return entry


def exit_zone(cell, target, completes_chapter=False, prompt="", required_flag="", sign="EXIT", complete_objective="", yaw=0.0):
    return {
        "cell": list(cell),
        "target": target,
        "completes_chapter": completes_chapter,
        "prompt": prompt,
        "required_flag": required_flag,
        "sign": sign,
        "complete_objective": complete_objective,
        "yaw": yaw,
    }


def trigger(cell, trigger_id, size=(3.2, 2.6, 3.2), once=True, dialogue="", objective="", set_flag="", pitty="", autosave=False):
    return {
        "cell": list(cell),
        "id": trigger_id,
        "size": list(size),
        "once": once,
        "dialogue": dialogue,
        "objective": objective,
        "set_flag": set_flag,
        "pitty": pitty,
        "autosave": autosave,
    }


def guard(guard_id, cell, route, profile="guard", loop=True, yaw=0.0):
    return {
        "id": guard_id,
        "cell": list(cell),
        "route": [list(point) for point in route],
        "profile": profile,
        "loop": loop,
        "yaw": yaw,
    }


def character(npc_id, cell, profile, name, dialogue, yaw=0.0, track=True):
    return {
        "id": npc_id,
        "cell": list(cell),
        "profile": profile,
        "name": name,
        "dialogue": dialogue,
        "yaw": yaw,
        "track": track,
    }


# --- Chapter 1: St. Jude Asylum -------------------------------------------


def ch01_yard():
    w, h = 32, 24
    c = new_map(w, h)
    carve(c, 1, 3, 30, 22, ".")
    put(c, 15, 2, ".")
    put(c, 16, 2, ".")
    for x in (3, 6, 9, 12, 20, 23, 26, 29):
        put(c, x, 2, "W")

    # West maintenance shed.
    for x in range(3, 8):
        put(c, x, 17, "#")
        put(c, x, 21, "#")
    for y in range(17, 22):
        put(c, 3, y, "#")
        put(c, 7, y, "#")
    carve(c, 4, 18, 6, 20, ".")
    put(c, 7, 19, ".")

    put_many(c, [(9, 6), (24, 7)], "T")
    put_many(c, [(27, 3), (4, 12), (28, 16)], "I")
    put_many(c, [(6, 12), (7, 12), (20, 14), (21, 14)], "N")
    put_many(c, [(5, 5), (26, 5), (5, 15), (26, 15), (16, 11)], "L")
    put_many(c, [(12, 13), (13, 13), (11, 17), (25, 17), (19, 6)], "~")
    put(c, 5, 20, "H")
    put(c, 4, 18, "X")
    put(c, 16, 21, "P")

    rows = as_rows(c)
    return {
        "theme": "asylum",
        "indoor": False,
        "chapter": 1,
        "map": rows,
        "spawn_yaw": 0.0,
        "objectives": [
            objective("ch01_cross_yard", "Cross the courtyard", "Reach the intake doors on the north side of the yard."),
            objective("ch01_read_triage", "Read the triage board", "Tent 3 still has its patient board.", True),
        ],
        "documents": [
            doc((9, 7), "ch01_triage_board", 0.95, 0.2),
            doc((17, 20), "ch01_security_log", 0.35, -0.4),
        ],
        "items": [
            item((14, 20), "flashlight", 1, 0.2),
            item((6, 19), "bandage", 1),
            item((25, 6), "battery", 1),
        ],
        "exits": [
            exit_zone((15, 2), "ch01_intake", prompt="Enter the intake lobby", sign="INTAKE", complete_objective="ch01_cross_yard"),
        ],
        "triggers": [
            trigger((16, 20), "ch01_wakeup", dialogue="ch01_wakeup", objective="ch01_cross_yard", autosave=True),
            trigger((15, 4), "ch01_gate", dialogue="ch01_gate"),
        ],
        "checkpoints": [{"cell": [16, 4], "id": "ch01_yard_intake_door"}],
        "guards": [
            guard("yard_north", (12, 4), [(7, 4), (15, 4), (24, 4), (24, 10), (7, 10)]),
            guard("yard_south", (25, 18), [(25, 18), (8, 18), (8, 13), (25, 13)]),
            guard("yard_gate", (16, 18), [(16, 18), (19, 14), (13, 14)]),
        ],
        "document_comments": {
            "ch01_triage_board": "patient",
            "ch01_security_log": "gate_log",
        },
    }


def ch01_intake():
    w, h = 34, 22
    c = new_map(w, h)
    carve(c, 1, 1, 32, 7, ".")
    carve(c, 1, 9, 32, 10, ",")
    put(c, 16, 8, "D")
    carve(c, 1, 12, 10, 17, ".")
    carve(c, 12, 12, 21, 17, ".")
    carve(c, 23, 12, 32, 17, ".")
    for x in (5, 16, 27):
        put(c, x, 11, "D")
    carve(c, 1, 19, 32, 20, ",")
    for x in (5, 16, 27):
        put(c, x, 18, "D")

    put_many(c, [(6, 4), (24, 14)], "R")
    put_many(c, [(12, 5), (13, 5), (26, 5), (10, 9), (14, 20)], "C")
    put(c, 30, 2, "H")
    put(c, 31, 16, "H")
    put(c, 30, 7, "X")
    put(c, 23, 16, "X")
    put_many(c, [(2, 13), (3, 13), (7, 13), (2, 16), (9, 16), (13, 13), (14, 13), (18, 15)], "B")
    put(c, 10, 9, "G")
    put_many(c, [(16, 9), (16, 10)], "~")
    put_many(c, [(4, 2), (16, 2), (28, 2)], "L")
    put(c, 4, 20, "P")

    rows = as_rows(c)
    return {
        "theme": "asylum",
        "indoor": True,
        "chapter": 1,
        "map": rows,
        "spawn_yaw": 1.57,
        "objectives": [
            objective("ch01_find_records", "Find the intake records", "Collect the intake sheet and the transfer memo."),
            objective("ch01_get_upstairs", "Reach the east stairwell", "The stairwell door is released once the records are logged."),
        ],
        "documents": [
            doc((7, 4), "ch01_intake_sheet", 0.95, 0.0),
            doc((26, 4), "ch01_transfer_memo", 0.95, 0.3),
            doc((15, 14), "ch01_nurse_note", 0.35, 0.0),
        ],
        "items": [
            item((29, 14), "security_keycard", 1, 0.2),
            item((13, 14), "bandage", 1),
            item((8, 16), "painkiller", 1),
            item((24, 6), "battery", 1),
        ],
        "exits": [
            exit_zone(
                (31, 3),
                "ch01_escape",
                prompt="Take the east stairwell",
                required_flag="ch01_intake_ready",
                sign="STAIRWELL",
                complete_objective="ch01_get_upstairs",
            ),
        ],
        "triggers": [
            trigger((16, 6), "ch01_after_entry", dialogue="ch01_after_entry", autosave=True),
        ],
        "checkpoints": [{"cell": [16, 10], "id": "ch01_intake_corridor"}],
        "gate": {
            "flag": "ch01_intake_ready",
            "documents": ["ch01_intake_sheet", "ch01_transfer_memo"],
            "objective": "ch01_find_records",
            "toast": "The stairwell release clicks open.",
        },
        "guards": [
            guard("intake_lobby", (12, 3), [(4, 4), (16, 4), (28, 4), (28, 7), (4, 7)]),
            guard("intake_ward", (16, 9), [(3, 9), (16, 9), (30, 9)]),
            guard("intake_service", (16, 19), [(3, 20), (16, 20), (30, 20)]),
        ],
        "document_comments": {
            "ch01_intake_sheet": "first_document",
            "ch01_transfer_memo": "transfer_memo",
            "ch01_nurse_note": "nurse_note",
        },
    }


def ch01_escape():
    w, h = 30, 20
    c = new_map(w, h)
    carve(c, 1, 1, 28, 3, ",")
    carve(c, 1, 5, 8, 13, ".")
    carve(c, 10, 5, 17, 13, ".")
    carve(c, 19, 5, 28, 13, ".")
    for x in (4, 13, 23):
        put(c, x, 4, "D")
    carve(c, 1, 15, 28, 17, ",")
    for x in (4, 13, 23):
        put(c, x, 14, "D")

    put_many(c, [(3, 7), (2, 12), (27, 11)], "I")
    put(c, 5, 6, "X")
    put(c, 7, 6, "L")
    put(c, 14, 6, "L")
    put(c, 25, 10, "L")
    put_many(c, [(7, 12), (11, 7), (20, 16)], "H")
    put_many(c, [(21, 6), (22, 6), (21, 9), (25, 6)], "A")
    put(c, 16, 11, "G")
    put(c, 2, 7, "K")
    put_many(c, [(12, 12), (24, 17)], "~")
    put(c, 3, 2, "P")

    rows = as_rows(c)
    return {
        "theme": "basement",
        "indoor": True,
        "chapter": 1,
        "map": rows,
        "spawn_yaw": 0.0,
        "objectives": [
            objective("ch01_restore_power", "Restore the sublevel feed", "Throw the substation switch in the boiler room."),
            objective("ch01_open_dock", "Open the loading dock", "Raise the dock shutter and leave St. Jude."),
        ],
        "documents": [doc((24, 8), "ch01_work_order", 0.35, 0.1)],
        "items": [
            item((16, 10), "maintenance_key", 1, 0.2),
            item((6, 12), "battery", 1),
            item((21, 12), "bandage", 1),
        ],
        "switches": [
            switch((7, 8), "substation", "SUBSTATION FEED", False, on_true_flag="substation_on", objective="ch01_restore_power"),
            switch(
                (26, 17),
                "dock_shutter",
                "DOCK SHUTTER",
                False,
                requires_flag="substation_on",
                on_true_flag="dock_open",
                objective="ch01_open_dock",
            ),
        ],
        "exits": [
            exit_zone(
                (27, 16),
                "ch02_industrial",
                completes_chapter=True,
                prompt="Slip out through the loading dock",
                required_flag="dock_open",
                sign="LOADING DOCK",
            ),
        ],
        "triggers": [
            trigger((6, 9), "ch01_basement_note", pitty="work_order", autosave=True),
        ],
        "checkpoints": [{"cell": [16, 16], "id": "ch01_escape_corridor"}],
        "guards": [
            guard("basement_top", (3, 2), [(3, 2), (16, 2), (27, 2)]),
            guard("basement_laundry", (14, 8), [(11, 6), (16, 12), (11, 12)]),
            guard("basement_storage", (24, 8), [(20, 6), (27, 12), (20, 12)]),
        ],
        "document_comments": {"ch01_work_order": "work_order"},
    }


# --- Chapter 2: Mercer industrial district --------------------------------


def ch02_industrial():
    w, h = 34, 24
    c = new_map(w, h)
    carve(c, 1, 2, 32, 22, ".")
    put(c, 16, 1, ".")
    put(c, 17, 1, ".")
    for x in (4, 7, 10, 22, 25, 28):
        put(c, x, 1, "W")

    put_many(c, [(4, 5), (5, 5), (4, 6), (28, 5), (28, 6), (12, 16), (13, 16)], "I")
    put_many(c, [(10, 9), (11, 9), (25, 9), (26, 9), (6, 14), (7, 14)], "N")
    put_many(c, [(12, 12), (13, 12), (24, 18), (8, 17)], "~")
    put_many(c, [(5, 9), (28, 9), (5, 19), (28, 19), (16, 12)], "L")
    put(c, 2, 20, "H")
    put(c, 30, 12, "X")
    put(c, 16, 21, "P")

    rows = as_rows(c)
    return {
        "theme": "city",
        "indoor": False,
        "chapter": 2,
        "map": rows,
        "spawn_yaw": 0.0,
        "objectives": [
            objective("ch02_find_cutters", "Find bolt cutters", "The warehouse chain will not give way by hand."),
            objective("ch02_get_inside", "Get inside the dispatch warehouse", "Cut the chain on the warehouse loading door."),
            objective("ch02_read_brief", "Read the security brief", "The gate post still has its clipboard.", True),
        ],
        "documents": [
            doc((7, 4), "ch02_security_brief", 0.35, 0.2),
            doc((27, 17), "ch02_quarantine_order", 0.35, -0.2),
        ],
        "items": [
            item((5, 20), "bolt_cutters", 1, 0.2),
            item((14, 17), "bandage", 1),
            item((23, 6), "battery", 1),
        ],
        "switches": [
            switch(
                (18, 2),
                "warehouse_chain",
                "WAREHOUSE CHAIN",
                False,
                requires_item="bolt_cutters",
                on_true_flag="warehouse_open",
                objective="ch02_get_inside",
            ),
        ],
        "exits": [
            exit_zone(
                (16, 1),
                "ch02_dispatch",
                prompt="Enter the dispatch warehouse",
                required_flag="warehouse_open",
                sign="DISPATCH",
                complete_objective="ch02_get_inside",
            ),
        ],
        "triggers": [
            trigger((16, 13), "ch02_blackout", dialogue="ch02_blackout", autosave=True),
            trigger((5, 20), "ch02_cutters_found", objective="ch02_find_cutters", pitty="found_item"),
        ],
        "checkpoints": [{"cell": [16, 3], "id": "ch02_industrial_gate"}],
        "guards": [
            guard("indust_gate", (16, 19), [(16, 19), (9, 19), (9, 15)]),
            guard("indust_north", (12, 4), [(6, 4), (12, 4), (20, 4)]),
            guard("indust_east", (27, 12), [(27, 12), (27, 16), (20, 18)]),
            guard("indust_west", (6, 12), [(6, 12), (12, 14), (6, 18)]),
        ],
        "document_comments": {
            "ch02_security_brief": "rizor_order",
            "ch02_quarantine_order": "blockade",
        },
    }


def ch02_dispatch():
    w, h = 32, 20
    c = new_map(w, h)
    carve(c, 1, 1, 30, 6, ".")
    carve(c, 1, 8, 30, 11, ",")
    carve(c, 1, 13, 10, 18, ".")
    carve(c, 12, 13, 30, 18, ".")
    for x in (5, 16, 26):
        put(c, x, 7, "D")
    for x in (5, 20):
        put(c, x, 12, "D")

    put_many(c, [(14, 14), (15, 14), (16, 14), (14, 17), (15, 17)], "A")
    put_many(c, [(24, 15), (25, 15)], "I")
    put_many(c, [(4, 15), (5, 15), (8, 14)], "C")
    put(c, 9, 17, "H")
    put(c, 23, 10, "G")
    put(c, 30, 6, "X")
    put_many(c, [(24, 17), (10, 10)], "~")
    put_many(c, [(3, 3), (16, 3), (28, 3)], "L")
    put(c, 3, 17, "P")

    rows = as_rows(c)
    return {
        "theme": "city",
        "indoor": True,
        "chapter": 2,
        "map": rows,
        "spawn_yaw": 0.0,
        "objectives": [
            objective("ch02_find_invoice", "Find the dispatch paperwork", "Take the batch invoice and the PITTY dossier."),
            objective("ch02_leave_warehouse", "Reach the archive transport", "The north loading bay has a route to Ost Arcues."),
        ],
        "documents": [
            doc((6, 14), "ch02_dispatch_log", 0.35, 0.0),
            doc((26, 4), "ch02_batch_invoice", 0.95, 0.0),
            doc((18, 16), "ch02_pitty_dossier", 0.35, 0.15),
        ],
        "items": [
            item((28, 15), "security_radio", 1, 0.2),
            item((7, 16), "painkiller", 1),
            item((12, 10), "battery", 1),
            item((20, 14), "bandage", 1),
        ],
        "exits": [
            exit_zone(
                (28, 2),
                "ch03_arcues",
                completes_chapter=True,
                prompt="Take the archive transport",
                required_flag="ch02_ready",
                sign="TRANSPORT",
                complete_objective="ch02_leave_warehouse",
            ),
        ],
        "triggers": [
            trigger((26, 5), "ch02_invoice_found", dialogue="ch02_invoice", objective="ch02_find_invoice", autosave=True),
        ],
        "checkpoints": [{"cell": [16, 8], "id": "ch02_dispatch_aisle"}],
        "gate": {
            "flag": "ch02_ready",
            "documents": ["ch02_batch_invoice", "ch02_pitty_dossier"],
            "objective": "ch02_find_invoice",
            "toast": "The transport office answers the radio.",
        },
        "guards": [
            guard("dispatch_aisle", (16, 9), [(3, 9), (16, 9), (28, 9)]),
            guard("dispatch_office", (5, 16), [(3, 16), (8, 16)]),
            guard("dispatch_storage", (22, 16), [(22, 16), (28, 14), (22, 14)]),
        ],
        "document_comments": {
            "ch02_dispatch_log": "invoice_clue",
            "ch02_batch_invoice": "invoice_clue",
            "ch02_pitty_dossier": "pitty_identity",
        },
    }


# --- Chapter 3: Ost Arcues archive ----------------------------------------


def ch03_arcues():
    w, h = 32, 22
    c = new_map(w, h)
    carve(c, 1, 1, 30, 5, ".")
    carve(c, 1, 7, 30, 9, ",")
    carve(c, 1, 11, 30, 15, ".")
    carve(c, 1, 17, 30, 20, ",")
    for x in (6, 16, 26):
        put(c, x, 6, "D")
        put(c, x, 10, "D")
        put(c, x, 16, "D")

    # Archive stacks: two shelf rows with a reading aisle between them.
    for shelf_x in (4, 5, 8, 9, 12, 13, 16, 17, 20, 21, 24, 25):
        put(c, shelf_x, 12, "A")
        put(c, shelf_x, 14, "A")

    put_many(c, [(8, 3), (9, 3), (16, 3)], "C")
    put(c, 24, 3, "R")
    put(c, 30, 5, "H")
    put(c, 2, 12, "H")
    put(c, 2, 18, "X")
    put_many(c, [(18, 8), (7, 19)], "~")
    put_many(c, [(4, 2), (20, 2), (26, 2)], "L")
    put(c, 3, 20, "P")

    rows = as_rows(c)
    return {
        "theme": "archive",
        "indoor": True,
        "chapter": 3,
        "map": rows,
        "spawn_yaw": 1.57,
        "objectives": [
            objective("ch03_find_index", "Pull the archive index", "The index and Rizor's email establish the transfer chain."),
            objective("ch03_collect_evidence", "Collect the ViJuda protocol", "Five records are stored in the stacks.", True),
            objective("ch03_leave_archive", "Reach the annex lift", "The curator's office controls the lift release."),
        ],
        "documents": [
            doc((7, 2), "ch03_archive_index", 0.95, 0.0),
            doc((25, 2), "ch03_chen_stability_memo", 0.95, -0.1),
            doc((5, 18), "ch03_lenny_application", 0.35, 0.0),
            doc((17, 13), "ch03_rizor_email", 0.35, 0.1),
            doc((28, 12), "ch03_vijuda_protocol", 0.35, 0.0),
        ],
        "items": [
            item((22, 4), "battery", 1),
            item((12, 8), "bandage", 1),
            item((29, 18), "painkiller", 1),
        ],
        "exits": [
            exit_zone(
                (28, 2),
                "ch04_vijuda",
                completes_chapter=True,
                prompt="Take the annex lift down to ViJuda",
                required_flag="ch03_ready",
                sign="ANNEX LIFT",
                complete_objective="ch03_leave_archive",
            ),
        ],
        "triggers": [
            trigger((16, 8), "ch03_archive_revelation", dialogue="ch03_archive_revelation", autosave=True),
        ],
        "checkpoints": [{"cell": [16, 7], "id": "ch03_archive_aisle"}],
        "gate": {
            "flag": "ch03_ready",
            "documents": ["ch03_archive_index", "ch03_rizor_email"],
            "objective": "ch03_find_index",
            "toast": "The annex lift answers.",
        },
        "guards": [
            guard("archive_north", (8, 8), [(4, 8), (16, 8), (28, 8)]),
            guard("archive_stacks", (18, 13), [(7, 13), (18, 13), (27, 13)]),
            guard("archive_south", (16, 19), [(4, 19), (16, 19), (28, 19)]),
        ],
        "document_comments": {
            "ch03_archive_index": "protocol",
            "ch03_chen_stability_memo": "chen_memo",
            "ch03_rizor_email": "rizor_plan",
            "ch03_vijuda_protocol": "protocol",
            "ch03_lenny_application": "lenny_application",
        },
    }


# --- Chapter 4: Project ViJuda --------------------------------------------


def ch04_vijuda():
    w, h = 32, 22
    c = new_map(w, h)
    carve(c, 1, 1, 30, 6, ".")
    carve(c, 1, 8, 30, 10, ",")
    carve(c, 1, 12, 14, 17, ".")
    carve(c, 16, 12, 30, 17, ".")
    carve(c, 1, 19, 30, 20, ",")
    for x in (5, 16, 26):
        put(c, x, 7, "D")
    for x in (7, 23):
        put(c, x, 11, "D")
    for x in (5, 23):
        put(c, x, 18, "D")

    put_many(c, [(2, 3), (3, 3), (10, 4), (11, 4), (24, 4)], "C")
    put_many(c, [(2, 3), (3, 3)], "M")
    put_many(c, [(19, 14), (20, 14)], "S")
    put_many(c, [(28, 13), (29, 13), (28, 16)], "A")
    put_many(c, [(5, 14), (6, 14), (9, 14)], "B")
    put(c, 30, 6, "H")
    put(c, 2, 16, "H")
    put(c, 2, 9, "X")
    put(c, 14, 9, "G")
    put_many(c, [(16, 9), (16, 10)], "~")
    put_many(c, [(4, 2), (16, 2), (28, 2)], "L")
    put(c, 3, 20, "P")

    rows = as_rows(c)
    return {
        "theme": "lab",
        "indoor": True,
        "chapter": 4,
        "map": rows,
        "spawn_yaw": 1.57,
        "objectives": [
            objective("ch04_find_trial", "Recover Trial 0412", "The trial record and matrix map are in the lab archive."),
            objective("ch04_read_history", "Read PITTY's history", "The project archive keeps the donor record.", True),
        ],
        "documents": [
            doc((12, 4), "ch04_chen_side_note", 0.95, 0.0),
            doc((26, 15), "ch04_lenny_letter", 0.35, 0.0),
            doc((18, 13), "ch04_matrix_map", 0.95, 0.2),
            doc((29, 14), "ch04_pitty_history", 0.35, 0.0),
            doc((4, 2), "ch04_trial_0412", 0.35, 0.0),
        ],
        "items": [
            item((21, 16), "vi_sample", 1, 0.2),
            item((30, 4), "lab_access_card", 1),
            item((8, 15), "bandage", 1),
            item((16, 9), "battery", 1),
            item((24, 16), "painkiller", 1),
        ],
        "exits": [
            exit_zone(
                (28, 2),
                "ch05_quarantine",
                completes_chapter=True,
                prompt="Take the service lift to quarantine",
                required_flag="ch04_ready",
                sign="QUARANTINE",
            ),
        ],
        "triggers": [
            trigger((16, 4), "ch04_matrix_truth", dialogue="ch04_matrix_truth", autosave=True),
        ],
        "checkpoints": [{"cell": [16, 8], "id": "ch04_corridor"}],
        "gate": {
            "flag": "ch04_ready",
            "documents": ["ch04_trial_0412", "ch04_matrix_map"],
            "objective": "ch04_find_trial",
            "toast": "The quarantine lift unlocks.",
        },
        "guards": [
            guard("lab_north", (8, 9), [(4, 9), (16, 9), (28, 9)]),
            guard("lab_east", (20, 9), [(16, 9), (28, 9), (28, 15)]),
            guard("lab_surgery", (24, 15), [(18, 15), (27, 13), (24, 16)]),
            guard("lab_south", (16, 20), [(4, 20), (16, 20), (28, 20)]),
        ],
        "document_comments": {
            "ch04_chen_side_note": "chen_memo",
            "ch04_lenny_letter": "lenny_letter",
            "ch04_matrix_map": "matrix_map",
            "ch04_pitty_history": "pitty_history",
            "ch04_trial_0412": "trial_0412",
        },
    }


# --- Chapter 5: Quarantine -------------------------------------------------


def ch05_quarantine():
    w, h = 30, 20
    c = new_map(w, h)
    carve(c, 1, 1, 28, 5, ".")
    carve(c, 1, 7, 28, 9, ",")
    carve(c, 1, 11, 28, 15, ".")
    carve(c, 1, 17, 28, 18, ",")
    for x in (5, 15, 24):
        put(c, x, 6, "D")
        put(c, x, 10, "D")
    for x in (8, 22):
        put(c, x, 16, "D")

    put_many(
        c,
        [(3, 2), (4, 2), (8, 2), (9, 2), (14, 2), (15, 2), (20, 2), (21, 2), (3, 13), (4, 13), (9, 14), (20, 14), (25, 14)],
        "B",
    )
    put(c, 16, 3, "R")
    put(c, 28, 5, "H")
    put(c, 2, 14, "H")
    put(c, 27, 9, "X")
    put(c, 12, 8, "G")
    put_many(c, [(18, 9), (6, 12)], "~")
    put_many(c, [(3, 4), (16, 4), (26, 4)], "L")
    put(c, 3, 18, "P")

    rows = as_rows(c)
    return {
        "theme": "hospital",
        "indoor": True,
        "chapter": 5,
        "map": rows,
        "spawn_yaw": 1.57,
        "objectives": [
            objective("ch05_find_order", "Find the incineration order", "The order is posted inside the isolation ward."),
            objective("ch05_reach_lift", "Reach the trial ward lift", "The order releases the quarantine lock."),
        ],
        "documents": [
            doc((16, 4), "ch05_guard_roster", 0.95, 0.0),
            doc((28, 12), "ch05_incineration_order", 0.35, 0.0),
            doc((7, 13), "ch05_quarantine_grid", 0.35, 0.2),
        ],
        "items": [
            item((12, 13), "gas_mask", 1, 0.2),
            item((5, 14), "bandage", 1),
            item((24, 3), "bandage", 1),
            item((18, 8), "painkiller", 1),
        ],
        "exits": [
            exit_zone(
                (26, 2),
                "ch06_trial_ward",
                completes_chapter=True,
                prompt="Take the trial ward lift",
                required_flag="ch05_ready",
                sign="TRIAL WARD",
            ),
        ],
        "triggers": [
            trigger((15, 8), "ch05_trust", dialogue="ch05_trust", autosave=True),
        ],
        "checkpoints": [{"cell": [15, 7], "id": "ch05_quarantine_corridor"}],
        "gate": {
            "flag": "ch05_ready",
            "documents": ["ch05_incineration_order"],
            "objective": "ch05_find_order",
            "toast": "The trial ward lift unlocks.",
        },
        "guards": [
            guard("quar_corridor", (16, 8), [(3, 8), (16, 8), (27, 8)]),
            guard("quar_ward_a", (5, 3), [(3, 3), (12, 3), (22, 4)]),
            guard("quar_ward_b", (24, 12), [(3, 12), (16, 12), (27, 12)]),
        ],
        "document_comments": {
            "ch05_guard_roster": "roster",
            "ch05_incineration_order": "purge_order",
            "ch05_quarantine_grid": "blockade",
        },
    }


# --- Chapter 6: The original error ----------------------------------------


def ch06_trial_ward():
    w, h = 32, 20
    c = new_map(w, h)
    carve(c, 1, 1, 30, 5, ".")
    carve(c, 1, 7, 30, 9, ",")
    carve(c, 1, 11, 14, 16, ".")
    carve(c, 16, 11, 30, 16, ".")
    carve(c, 1, 18, 30, 18, ",")
    for x in (6, 16, 26):
        put(c, x, 6, "D")
    for x in (7, 23):
        put(c, x, 10, "D")
        put(c, x, 17, "D")

    put_many(
        c,
        [(3, 2), (4, 2), (8, 2), (9, 2), (14, 2), (15, 2), (20, 2), (21, 2), (26, 2)],
        "B",
    )
    put_many(c, [(6, 13), (7, 13)], "S")
    put_many(c, [(24, 12), (25, 12), (26, 12), (24, 15)], "A")
    put_many(c, [(12, 3), (13, 3), (18, 13)], "C")
    put(c, 2, 15, "H")
    put(c, 30, 4, "H")
    put(c, 18, 8, "G")
    put(c, 30, 9, "X")
    put_many(c, [(21, 12), (14, 8)], "~")
    put_many(c, [(3, 4), (16, 4), (28, 4)], "L")
    put(c, 3, 18, "P")

    rows = as_rows(c)
    return {
        "theme": "lab",
        "indoor": True,
        "chapter": 6,
        "map": rows,
        "spawn_yaw": 1.57,
        "objectives": [
            objective("ch06_find_report", "Find the original error report", "The report explains why Trial 0412 failed."),
            objective("ch06_reach_rizor", "Reach Rizor's annex", "The annex lift opens once the report is in hand."),
        ],
        "documents": [
            doc((12, 4), "ch06_interview_transcript", 0.95, 0.0),
            doc((25, 13), "ch06_original_error", 0.35, 0.0),
            doc((27, 16), "ch06_pitty_failure", 0.35, 0.1),
        ],
        "items": [
            item((17, 14), "patient_file", 1, 0.2),
            item((9, 12), "bandage", 1),
            item((30, 16), "battery", 1),
        ],
        "exits": [
            exit_zone(
                (28, 2),
                "ch07_rizor",
                completes_chapter=True,
                prompt="Take the annex lift",
                required_flag="ch06_ready",
                sign="ANNEX",
            ),
        ],
        "triggers": [
            trigger((16, 8), "ch06_original_error", dialogue="ch06_original_error", autosave=True),
        ],
        "checkpoints": [{"cell": [16, 7], "id": "ch06_corridor"}],
        "gate": {
            "flag": "ch06_ready",
            "documents": ["ch06_original_error"],
            "objective": "ch06_find_report",
            "toast": "The annex lift unlocks.",
        },
        "guards": [
            guard("trial_corridor_a", (8, 8), [(3, 8), (16, 8), (28, 8)]),
            guard("trial_corridor_b", (24, 8), [(16, 8), (28, 8), (24, 14)]),
            guard("trial_theatre", (11, 13), [(3, 13), (11, 13), (13, 16)]),
            guard("trial_ward", (20, 3), [(3, 3), (16, 3), (28, 3)]),
        ],
        "document_comments": {
            "ch06_interview_transcript": "chen_memo",
            "ch06_original_error": "original_error",
            "ch06_pitty_failure": "pitty_failure",
        },
    }


# --- Chapter 7: Rizor's decision ------------------------------------------


def ch07_rizor():
    w, h = 28, 18
    c = new_map(w, h)
    carve(c, 1, 1, 26, 4, ".")
    carve(c, 1, 6, 26, 8, ",")
    carve(c, 1, 10, 12, 15, ".")
    carve(c, 14, 10, 26, 15, ".")
    put(c, 5, 5, "D")
    put(c, 16, 5, "D")
    put(c, 6, 9, "D")
    put(c, 20, 9, "D")

    put_many(c, [(6, 13), (7, 13), (24, 13)], "C")
    put_many(c, [(22, 11), (23, 11), (22, 14)], "A")
    put(c, 2, 14, "H")
    put(c, 26, 15, "H")
    put(c, 26, 8, "X")
    put(c, 3, 14, "K")
    put_many(c, [(10, 7), (18, 7)], "~")
    put_many(c, [(3, 2), (16, 2), (24, 2)], "L")
    put(c, 3, 3, "P")

    rows = as_rows(c)
    return {
        "theme": "archive",
        "indoor": True,
        "chapter": 7,
        "map": rows,
        "spawn_yaw": 0.0,
        "objectives": [
            objective("ch07_talk_rizor", "Speak with Dr. Rizor", "Rizor is waiting in the annex office."),
            objective("ch07_find_testimony", "Recover Rizor's testimony", "The signed testimony is on the office desk."),
            objective("ch07_leave", "Reach the incinerator gallery", "The purge is scheduled for 06:00."),
        ],
        "documents": [
            doc((8, 12), "ch07_rizor_testimony", 0.95, 0.0),
            doc((20, 14), "ch07_chen_confession", 0.35, 0.0),
            doc((25, 11), "ch07_destruction_protocol", 0.35, 0.1),
        ],
        "items": [item((26, 12), "battery", 1)],
        "characters": [
            character("rizor", (9, 12), "rizor", "DR. RIZOR", "ch07_rizor", yaw=3.14159),
            character("chen", (18, 12), "chen", "DR. CHEN", "ch07_chen", yaw=3.14159),
        ],
        "exits": [
            exit_zone(
                (24, 2),
                "ch08_mercer",
                completes_chapter=True,
                prompt="Take the gallery stair to the incinerator",
                required_flag="ch07_ready",
                sign="INCINERATOR",
                complete_objective="ch07_leave",
            ),
        ],
        "triggers": [
            trigger((16, 6), "ch07_arrival", pitty="rizor_motive", autosave=True),
            trigger((20, 12), "ch07_chen_talk", dialogue="ch07_chen"),
        ],
        "checkpoints": [{"cell": [16, 7], "id": "ch07_annex_corridor"}],
        "gate": {
            "flag": "ch07_ready",
            "documents": ["ch07_rizor_testimony"],
            "objective": "ch07_find_testimony",
            "toast": "The gallery stair is released.",
        },
        "guards": [
            guard("rizor_corridor_a", (8, 7), [(3, 7), (16, 7), (24, 7)]),
            guard("rizor_corridor_b", (20, 7), [(16, 7), (24, 7), (24, 12)]),
        ],
        "document_comments": {
            "ch07_rizor_testimony": "rizor_motive",
            "ch07_chen_confession": "chen_confession",
            "ch07_destruction_protocol": "incinerator",
        },
    }


# --- Chapter 8: Mercer Syndrome -------------------------------------------


def ch08_mercer():
    w, h = 34, 22
    c = new_map(w, h)
    carve(c, 1, 1, 32, 4, ".")
    carve(c, 1, 6, 32, 8, "=")
    carve(c, 1, 10, 32, 16, ".")
    carve(c, 1, 18, 32, 20, ",")
    put(c, 8, 5, "D")
    put(c, 24, 5, "D")
    put(c, 8, 9, "D")
    put(c, 24, 9, "D")
    put(c, 16, 17, "D")

    put_many(c, [(14, 13), (15, 13), (18, 13), (22, 12), (23, 12)], "I")
    put_many(c, [(10, 12), (11, 12)], "M")
    put_many(c, [(12, 14), (13, 14)], "N")
    put(c, 28, 13, "A")
    put(c, 2, 16, "H")
    put(c, 31, 4, "H")
    put(c, 30, 9, "X")
    put_many(c, [(20, 16), (6, 12)], "~")
    put_many(c, [(3, 2), (16, 2), (29, 2), (4, 19), (16, 19)], "L")
    put(c, 4, 19, "P")

    rows = as_rows(c)
    return {
        "theme": "finale",
        "indoor": True,
        "chapter": 8,
        "map": rows,
        "spawn_yaw": 0.0,
        "objectives": [
            objective("ch08_cut_suppression", "Cut the north and south suppression feeds", "Both feeds must be off before the purge console will arm."),
            objective("ch08_reach_console", "Reach the purge console", "The console is on the control mezzanine."),
            objective("ch08_final_choice", "Decide what survives", "The final decision is yours."),
        ],
        "documents": [
            doc((3, 3), "ch08_final_report", 0.95, 0.0),
            doc((29, 3), "ch08_lenny_notes", 0.35, 0.0),
            doc((20, 19), "ch08_pitty_last", 0.35, 0.1),
        ],
        "items": [
            item((12, 15), "bandage", 1),
            item((25, 15), "battery", 1),
        ],
        "switches": [
            switch((5, 7), "north_suppression", "NORTH SUPPRESSION", True, objective="ch08_cut_suppression"),
            switch((28, 7), "south_suppression", "SOUTH SUPPRESSION", True, objective="ch08_cut_suppression"),
            switch((16, 3), "purge_console", "PURGE CONSOLE", False, requires_flag="suppression_off", one_shot=True),
        ],
        "triggers": [
            trigger((16, 19), "ch08_pitty_last", dialogue="ch08_pitty_last", autosave=True),
            trigger((16, 11), "ch08_furnace_floor", pitty="incinerator"),
        ],
        "checkpoints": [{"cell": [16, 18], "id": "ch08_furnace_corridor"}],
        "gate": {
            "flag": "suppression_off",
            "switches": [
                {"id": "north_suppression", "state": False},
                {"id": "south_suppression", "state": False},
            ],
            "objective": "ch08_cut_suppression",
            "toast": "Both suppression feeds are dead. The console is armed.",
        },
        "guards": [
            guard("mercer_catwalk_a", (8, 7), [(6, 7), (24, 7)]),
            guard("mercer_catwalk_b", (24, 7), [(24, 7), (8, 7)]),
            guard("mercer_floor_a", (10, 15), [(6, 12), (16, 15), (24, 15)]),
            guard("mercer_floor_b", (24, 12), [(24, 12), (16, 15), (10, 15)]),
            guard("mercer_south", (16, 19), [(4, 19), (16, 19), (28, 19)]),
        ],
        "document_comments": {
            "ch08_final_report": "final_report",
            "ch08_lenny_notes": "lenny_reflection",
            "ch08_pitty_last": "pitty_last",
        },
    }


DOCUMENT_OBJECTIVES = {
    "ch01_yard": {"ch01_triage_board": "ch01_read_triage"},
    "ch02_industrial": {"ch02_security_brief": "ch02_read_brief"},
    "ch03_arcues": {"ch03_vijuda_protocol": "ch03_collect_evidence"},
    "ch04_vijuda": {"ch04_pitty_history": "ch04_read_history"},
}


LEVEL_BUILDERS = {
    "ch01_yard": ch01_yard,
    "ch01_intake": ch01_intake,
    "ch01_escape": ch01_escape,
    "ch02_industrial": ch02_industrial,
    "ch02_dispatch": ch02_dispatch,
    "ch03_arcues": ch03_arcues,
    "ch04_vijuda": ch04_vijuda,
    "ch05_quarantine": ch05_quarantine,
    "ch06_trial_ward": ch06_trial_ward,
    "ch07_rizor": ch07_rizor,
    "ch08_mercer": ch08_mercer,
}


def load_json(relative: str):
    with (ROOT / relative).open(encoding="utf-8") as handle:
        return json.load(handle)


def validate(levels: dict) -> list[str]:
    errors: list[str] = []
    known_dialogues = set(load_json("data/dialogue/dialogues.json")["dialogues"].keys())
    document_index = load_json("data/documents/index.json")["documents"]
    known_documents = set()
    for filename in document_index:
        entry = load_json("data/documents/" + filename)
        known_documents.add(entry["id"])

    for level_id, level in levels.items():
        rows = level["map"]
        width = len(rows[0])
        if len(rows) < 8 or width < 8:
            errors.append(f"{level_id}: map too small")
        for y, row in enumerate(rows):
            if len(row) != width:
                errors.append(f"{level_id}: row {y} width {len(row)} != {width}")
            for x, symbol in enumerate(row):
                if symbol not in KNOWN_SYMBOLS:
                    errors.append(f"{level_id}: unknown symbol {symbol!r} at {x},{y}")

        points = []
        spawn_cells = [(x, y) for y, row in enumerate(rows) for x, symbol in enumerate(row) if symbol == "P"]
        if not spawn_cells:
            errors.append(f"{level_id}: no spawn cell")
        for entry in level.get("documents", []):
            points.append(("document " + entry["id"], entry["cell"]))
            if entry["id"] not in known_documents:
                errors.append(f"{level_id}: unknown document {entry['id']}")
        for entry in level.get("items", []):
            points.append(("item " + entry["id"], entry["cell"]))
        for entry in level.get("switches", []):
            points.append(("switch " + entry["id"], entry["cell"]))
        for entry in level.get("exits", []):
            points.append(("exit " + entry["target"], entry["cell"]))
        for entry in level.get("triggers", []):
            points.append(("trigger " + entry["id"], entry["cell"]))
            if entry.get("dialogue") and entry["dialogue"] not in known_dialogues:
                errors.append(f"{level_id}: unknown dialogue {entry['dialogue']}")
        for entry in level.get("characters", []):
            points.append(("npc " + entry["id"], entry["cell"]))
            if entry.get("dialogue") and entry["dialogue"] not in known_dialogues:
                errors.append(f"{level_id}: unknown npc dialogue {entry['dialogue']}")
        objective_ids = {entry["id"] for entry in level.get("objectives", [])}
        document_ids = {entry["id"] for entry in level.get("documents", [])}
        for document_id, objective_id in level.get("document_objectives", {}).items():
            if document_id not in document_ids:
                errors.append(f"{level_id}: document_objectives references unplaced document {document_id}")
            if objective_id not in objective_ids:
                errors.append(f"{level_id}: document_objectives references unknown objective {objective_id}")
        for entry in level.get("guards", []):
            points.append(("guard " + entry["id"], entry["cell"]))
            for point in entry.get("route", []):
                points.append(("route " + entry["id"], point))

        if spawn_cells:
            start = tuple(spawn_cells[0])
            blocked = [name for name, cell in points if not walkable(rows, tuple(cell))]
            for name in blocked:
                errors.append(f"{level_id}: {name} is on a non-walkable cell")
            unreachable = reachable_from(rows, start, [(name, tuple(cell)) for name, cell in points if walkable(rows, tuple(cell))])
            for name, cell in unreachable:
                errors.append(f"{level_id}: {name} unreachable at {cell}")

    return errors


def main() -> int:
    levels = {}
    for level_id, builder in LEVEL_BUILDERS.items():
        levels[level_id] = builder()
        if level_id in DOCUMENT_OBJECTIVES:
            levels[level_id]["document_objectives"] = DOCUMENT_OBJECTIVES[level_id]

    errors = validate(levels)
    if errors:
        print("Blueprint validation failed:")
        for error in errors:
            print("  -", error)
        return 1

    payload = {
        "version": 1,
        "generated_by": "tools/scene_generator/build_level_blueprints.py",
        "cell_size": 2.5,
        "levels": levels,
    }
    OUT.parent.mkdir(parents=True, exist_ok=True)
    with OUT.open("w", encoding="utf-8") as handle:
        json.dump(payload, handle, indent=1, ensure_ascii=False)
        handle.write("\n")

    total_cells = sum(len(level["map"]) * len(level["map"][0]) for level in levels.values())
    total_guards = sum(len(level.get("guards", [])) for level in levels.values())
    total_docs = sum(len(level.get("documents", [])) for level in levels.values())
    print(f"Wrote {len(levels)} level blueprints to {OUT.relative_to(ROOT)}")
    print(f"  map cells: {total_cells}  guards: {total_guards}  documents placed: {total_docs}")
    for level_id, level in levels.items():
        print(
            f"  {level_id:18s} {len(level['map'][0])}x{len(level['map'])}"
            f" guards={len(level.get('guards', []))}"
            f" docs={len(level.get('documents', []))}"
        )
    return 0


if __name__ == "__main__":
    sys.exit(main())

"""South-facing street, metres in Godot X/Z. Every facade sits on Z=0."""
import json
import math
import random
import re


def intersects(a, b):
    return a[0] < b[2] and b[0] < a[2] and a[1] < b[3] and b[1] < a[3]


def inside(a, b):
    return b[0] <= a[0] < a[2] <= b[2] and b[1] <= a[1] < a[3] <= b[3]


def plan(config):
    bounds, road = config["bounds"], config["road"]
    if not inside(road, bounds) or road[3]-road[1] < 2 or road[1] < 2:
        raise ValueError("Need a 2m road and at least 2m of doorstep clearance")
    if not isinstance(config["seed"], int) or not 0 <= config["seed"] < 2**31:
        raise ValueError("Seed must be a nonnegative 32-bit signed integer")
    zones = [road]
    names = set()
    for b in config["buildings"]:
        key, x, w, d = b["id"], b["x"], b["width"], b["depth"]
        if not re.fullmatch("[a-z][a-z0-9_]*", key) or key in names:
            raise ValueError(f"Unsafe or duplicate id: {key}")
        names.add(key)
        if (b["kind"] not in ("blacksmith", "shop", "house", "orphanage", "tavern")
                or not 7 <= w <= 10 or not 5 <= d <= 7 or not 2.5 <= b["ridge"] <= 3.5
                or b["dormers"] not in (0, 1, 2) or not math.isfinite(x)):
            raise ValueError(f"Outside supported module dimensions: {key}")
        # Includes roof eaves, projecting jetty, lights and ground props.
        b["footprint"] = [x-w/2-1.2, -d-1.2, x+w/2+1.2, 1.2]
        b["door"] = [x-1.3, 0, x+1.3, road[1]]
        if x-1.3 < road[0] or x+1.3 > road[2]:
            raise ValueError(f"{key} has no road access")
        for rect in (b["footprint"], b["door"]):
            if not inside(rect, bounds) or any(intersects(rect, other) for other in zones):
                raise ValueError(f"{key} overlaps a reserved zone or boundary")
        zones.extend([b["footprint"], b["door"]])
        # Local X, height, distance south of facade.
        b["sockets"] = dict(sign=[0, 2.64, .17], lamp=[-1.14, 2.15, 0],
                            barrel=[w*.39, 0, .65], flowers=[-w*.32, .90, .22])
        if not isinstance(b["label"], str) or not b["label"].strip():
            raise ValueError(f"Empty label: {key}")
        if not isinstance(b["dormers"], int) or len(set(b["decor"])) != len(b["decor"]):
            raise ValueError(f"Invalid dormer count or duplicate socket: {key}")
        if set(b["decor"]) - b["sockets"].keys():
            raise ValueError(f"Unknown socket in {key}")
    if not names:
        raise ValueError("Empty street")
    for kind, spec in config["vegetation"].items():
        if kind not in ("WallGrass", "FlowerBush", "FernRock", "Cypress") or not (
                .2 <= spec["radius"] <= 1.2 and 0 < spec["weight"] < 100):
            raise ValueError(f"Invalid vegetation: {kind}")
    if not config["vegetation"]:
        raise ValueError("Empty vegetation palette")
    return zones


def scatter(config, zones, points):
    rng = random.Random(config["seed"])
    types = config["vegetation"]
    weights = [v["weight"] for v in types.values()]
    placed = []
    for x, z in sorted(points):
        kind = rng.choices(list(types), weights)[0]
        r = types[kind]["radius"]
        rect = [x-r, z-r, x+r, z+r]
        if not inside(rect, config["bounds"]) or any(intersects(rect, zone) for zone in zones):
            continue
        if any(intersects(rect, p["footprint"]) for p in placed):
            continue
        placed.append(dict(kind=kind, x=x, z=z, footprint=rect, yaw=rng.random()*math.tau))
    if not placed:
        raise ValueError("No valid Poisson samples")
    return placed


def interior_scene(b):
    """Inherit the shared two-floor shell and route its south door back to this lot."""
    # The circulation shell stays identical. Occupancy and lighting use per-kind defaults.
    color = {"blacksmith": "1, 0.58, 0.29", "shop": "1, 0.85, 0.64",
             "orphanage": "1, 0.88, 0.72", "house": "1, 0.7, 0.44",
             "tavern": "1, 0.76, 0.42"}[b["kind"]]
    staffed = b["kind"] in ("blacksmith", "shop", "tavern")
    return f'''[gd_scene format=3]

[ext_resource type="PackedScene" path="res://scenes/overworld/BeautyCornerTavernInterior.tscn" id="1_room"]

[node name="{b['id']}" instance=ExtResource("1_room")]

[node name="TavernBarkeep" parent="Architecture/Floor1"]
visible = {str(staffed).lower()}

[node name="ChandelierLight" parent="PracticalLights/Floor1Lights"]
light_color = Color({color}, 1)

[node name="WeatherController" parent="."]
building_label = {json.dumps(b["label"], ensure_ascii=False)}

[node name="TavernExitDoorPortal" parent="."]
target_scene_path = "res://scenes/overworld/ModularStreet.tscn"
target_spawn_pos = Vector3({b['x']}, 0.02, 1.55)
prompt_text = "[E] 返回街道"
'''

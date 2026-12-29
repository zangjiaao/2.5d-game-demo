"""Only approved structural join pairs may touch. Preserve all raw hits for review."""
import re

# Through-roof framing, inset dormers, chimney penetrations, barrel hoops and planter lips.
JOINTS = {
    "Roof_Shell": {"Roof_Rafter", "Roof_Barge", "Roof_RidgeBeam", "Gable", "Flue",
                   "Dormer_Body", "Dormer_BeamL", "Dormer_BeamR", "Dormer_Win_FBox"},
    "Gable": {"Dormer_Body", "Flue"},
    "Dormer_GableFill": {"Dormer_RoofL", "Dormer_RoofR", "Dormer_Win_FrameTop"},
    "Dormer_Ridge": {"Dormer_RoofL", "Dormer_RoofR"},
    "Dormer_Win_Sill": {"Dormer_Win_FBox"},
    "Ground-1_Sill": {"flowers"},
    "barrel_Body": {"barrel_Hoop"},
}


def check(report):
    def part(index):
        return re.sub(r"(_-?\d+)+$", "", report["parts"][index])

    errors = [k for k in ("degenerate_faces", "uv_stretch_issues", "uv_scale_mismatches") if report[k]]
    errors.extend(k for k in ("inverted", "outside_lot", "inconsistent_edges") if report.get(k))
    for hit in report["bvh_overlaps"]:
        a, b = part(hit["island_a"]), part(hit["island_b"])
        if a not in JOINTS.get(b, ()) and b not in JOINTS.get(a, ()):
            errors.append(f"overlap {a} / {b}")
    for hit in report["floating_diagonal_members"]:
        key = part(hit["island"])
        # The diagonal heuristic also selects thin horizontal slabs. The jetty
        # rests on the full hall and the flue cap rests on the chimney shaft.
        if key not in ("Jetty", "Cap") or hit["size"][2] > .25:
            errors.append(f"unsupported {key}")
    if errors:
        raise ValueError(f"{report['object']}: {errors}")

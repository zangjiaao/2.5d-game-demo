import json
import unittest
from pathlib import Path

import gate
import layout


class StreetRules(unittest.TestCase):
    def setUp(self):
        path = Path(__file__).resolve().parents[2] / "data/town/street.json"
        self.config = json.loads(path.read_text())

    def test_reject_overlapping_eaves(self):
        self.config["buildings"][1]["x"] = -15
        with self.assertRaises(ValueError):
            layout.plan(self.config)

    def test_door_must_meet_road(self):
        self.config["road"][0] = -21
        with self.assertRaises(ValueError):
            layout.plan(self.config)

    def test_unknown_socket(self):
        self.config["buildings"][0]["decor"].append("unknown")
        with self.assertRaises(ValueError):
            layout.plan(self.config)

    def test_cannot_escape_output_directory(self):
        self.config["buildings"][0]["id"] = "../override"
        with self.assertRaises(ValueError):
            layout.plan(self.config)

    def test_scatter_keeps_full_extents_clear(self):
        zones = layout.plan(self.config)
        # Building, doorstep, road, road edge intrusion, then two colliding safe candidates.
        points = [(0,-2), (0,2), (0,4), (5,6.1), (4,8), (4.1,8)]
        first = layout.scatter(self.config, zones, points)
        self.assertEqual(first, layout.scatter(self.config, zones, reversed(points)))
        self.assertEqual([(p["x"],p["z"]) for p in first], [(4,8)])

    def test_reject_unapproved_overlap(self):
        with self.assertRaises(ValueError):
            gate.check(dict(object="bad", parts=["barrel_Body", "Door"],
                            degenerate_faces=0, uv_stretch_issues=[], uv_scale_mismatches=[],
                            floating_diagonal_members=[], bvh_overlaps=[dict(island_a=0, island_b=1)]))


if __name__ == "__main__":
    unittest.main()

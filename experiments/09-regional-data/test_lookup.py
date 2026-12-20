import copy
import unittest

from lookup import lookup, read_catalog, validate


class ResearchCatalogueTest(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.catalog, cls.inventory = read_catalog()

    def test_inventory_and_research_gate(self):
        self.assertEqual(len(self.inventory["countries"]), 51)
        validate(self.catalog, self.inventory)
        self.assertTrue(all(r["activation"] == "research_only"
                            for r in self.catalog["records"]))
        self.assertEqual(len({r["country"] for r in self.catalog["records"]}), 32)

    def test_swedish_marking_example(self):
        result = lookup(self.catalog, self.inventory, "se", feature="road_marking",
                        evidence="normative_reference")
        rows = {r["id"]: r["parameters"] for r in result["records"]}
        self.assertEqual(rows["se_m1_centre_line_outside_built_up"]["dash_m"], 3)
        self.assertEqual(rows["se_m1_centre_line_outside_built_up"]["gap_m"], 9)
        self.assertEqual(rows["se_m1_centre_line_built_up"]["gap_m"], 3)
        self.assertEqual(rows["se_m2_edge"]["gap_m"], 2)
        self.assertEqual(rows["se_m1_centre_line_built_up"]["width_options_m"],
                         [0.1, 0.15, 0.2])
        self.assertFalse(result["runtime_enabled"])

    def test_great_britain_not_northern_ireland(self):
        rows = lookup(self.catalog, self.inventory, "GB", "great_britain", "road_marking")["records"]
        self.assertEqual({r["parameters"]["code"] for r in rows}, {"1008", "1008.1"})
        self.assertEqual(lookup(self.catalog, self.inventory, "GB", "northern_ireland",
                                "road_marking")["records"], [])

    def test_unknown_does_not_inherit_swedish_or_other_country_data(self):
        result = lookup(self.catalog, self.inventory, "ZZ")
        self.assertEqual(result["records"], [])
        self.assertIsNone(result["road_sign_source_lead"])
        self.assertEqual(result["sources"], [])

    def test_community_hypotheses_are_separate_from_normative_records(self):
        result = lookup(self.catalog, self.inventory, "SE", evidence="community_hypothesis")
        self.assertTrue(result["records"])
        self.assertTrue(all(set(r["parameters"]) == {"candidate_traits"} for r in result["records"]))
        result = lookup(self.catalog, self.inventory, "SE", evidence="normative_reference")
        self.assertTrue(all(r["evidence"] == "normative_reference" for r in result["records"]))
        self.assertTrue(all(r["activation"] == "research_only" for r in result["records"]))

    def test_region_filter_does_not_promote_local_hint(self):
        rows = lookup(self.catalog, self.inventory, "SE", "smaland", "building")["records"]
        self.assertFalse(any(r["region"] == "skane" for r in rows))
        rows = lookup(self.catalog, self.inventory, "SE", "skane", "building")["records"]
        self.assertTrue(any(r["region"] == "skane" for r in rows))

    def test_invalid_activation_rejected(self):
        data = copy.deepcopy(self.catalog)
        data["records"][0]["activation"] = "runtime"
        with self.assertRaises(ValueError):
            validate(data, self.inventory)

    def test_missing_source_and_invalid_geometry_rejected(self):
        data = copy.deepcopy(self.catalog)
        data["records"][0]["source_ids"] = ["does_not_exist"]
        with self.assertRaises(ValueError):
            validate(data, self.inventory)
        data = copy.deepcopy(self.catalog)
        data["records"][0]["parameters"]["dash_m"] = -3
        with self.assertRaises(ValueError):
            validate(data, self.inventory)

    def test_community_source_cannot_be_promoted_to_normative(self):
        data = copy.deepcopy(self.catalog)
        data["records"][0]["source_ids"] = ["plonkit_se"]
        with self.assertRaises(ValueError):
            validate(data, self.inventory)

    def test_lookup_is_repeatable_and_order_independent(self):
        reversed_data = dict(self.catalog, records=list(reversed(self.catalog["records"])),
                             sources=list(reversed(self.catalog["sources"])))
        self.assertEqual(lookup(self.catalog, self.inventory, "SE"),
                         lookup(reversed_data, self.inventory, "SE"))


if __name__ == "__main__":
    unittest.main()

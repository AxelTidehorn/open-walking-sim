import json
import unittest

from appearance_preview import ROOT, translate_3cim


class AppearanceTest(unittest.TestCase):
    def test_all_codes(self):
        book = json.loads((ROOT / "3cim_codes.json").read_text())
        self.assertEqual(sum(len(x["values"]) for x in book["fields"].values()), 28)
        for field, info in book["fields"].items():
            for code, (_, token) in info["values"].items():
                result = translate_3cim({field:code}, country="SE")
                self.assertFalse(result["runtime_enabled"])
                self.assertEqual(result["hints"][info["output"]]["value"], token)
                self.assertEqual(result["hints"][info["output"]]["code_list_blob"], info["blob"])
                self.assertFalse(result["issues"])

    def test_same_code_different_meaning_by_field(self):
        r = translate_3cim({"facadeAppearanceMaterial":"10000","roofAppearanceMaterial":"10000",
                            "parametricModuleSequenceType":"10000"}, country="SE")["hints"]
        self.assertEqual([r[k]["value"] for k in ("facade_material","roof_material","facade_recipe_hint")],
                         ["brick","sheet_metal","warehouse"])

    def test_separate_base_and_wall_and_no_invented_shop(self):
        r = translate_3cim({"facadeAppearanceMaterial":"10200","facadeBaseAppearanceMaterial":"10400"},
                           country="SE")["hints"]
        self.assertEqual(r["facade_material"]["value"],"wood")
        self.assertEqual(r["facade_base_material"]["value"],"concrete")
        self.assertNotIn("facade_recipe_hint",r)

    def test_missing_unknown_colours_and_no_injection(self):
        r = translate_3cim({"facadeAppearanceMaterial":None,"roofAppearanceMaterial":"99999",
                            "architecturalStyle":10300,"facadeAppearanceColor":[0.8,0.2,0.1],
                            "res://script.gd":"evil"}, country="SE")
        self.assertFalse(r["hints"])
        self.assertEqual(r["issues"]["roofAppearanceMaterial"],"unknown_or_invalid_code")
        self.assertEqual(r["issues"]["facadeAppearanceColor"],"colour_conversion_not_reviewed")
        self.assertNotIn("res://script.gd",json.dumps(r))

    def test_no_country_or_version_fallback(self):
        for country, profile in (("NO","3CIM2.0"),("SE","3CIM1.0"),("ZZ","3CIM2.0")):
            with self.assertRaises(ValueError):
                translate_3cim({},country=country,profile=profile)


if __name__ == "__main__":
    unittest.main()

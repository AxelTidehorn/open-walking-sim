import copy
import unittest

from lookup import (lookup, read_catalog, read_landscape_index, validate, validate_landscape_index,
                    read_data_samples, validate_data_samples)


class ResearchCatalogueTest(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.catalog, cls.inventory = read_catalog()

    def test_inventory_and_research_gate(self):
        self.assertEqual(len(self.inventory["countries"]), 51)
        validate(self.catalog, self.inventory)
        self.assertTrue(all(r["activation"] == "research_only"
                            for r in self.catalog["records"]))
        self.assertEqual({r["country"] for r in self.catalog["records"]},
                         {r["country"] for r in self.inventory["countries"]})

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
        self.assertEqual({r["parameters"]["code"] for r in rows}, {"1008", "1008.1", "1005", "1005.1"})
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

    def test_numeric_width_basis_and_solid_lines(self):
        rows = {r["id"]: r["parameters"] for r in self.catalog["records"]}
        self.assertEqual(rows["fi_k1"]["dash_m"], 1)
        self.assertEqual(rows["fi_k1_2"]["gap_m"], 9)
        self.assertEqual(rows["fi_k6_1"]["shape"], "solid_line")
        self.assertNotIn("gap_m", rows["fi_k6_1"])
        self.assertEqual(rows["at_leitlinie_motorway"]["width_min_m"], 0.15)
        self.assertEqual(rows["fr_iisr_t1"]["width_basis"], "not_extracted")
        data = copy.deepcopy(self.catalog)
        row = next(r for r in data["records"] if r["id"] == "fr_iisr_t1")
        row["parameters"]["width_options_m"] = [0.1]
        with self.assertRaises(ValueError):
            validate(data, self.inventory)

    def test_norwegian_colour_depends_on_direction(self):
        rows = {r["id"]: r["parameters"] for r in self.catalog["records"]}
        centre = rows["no_1000_centre_line_speed_le_50_kmh"]
        lane = rows["no_1000_lane_line_speed_le_50_kmh"]
        self.assertEqual(centre["colour"], "yellow")
        self.assertEqual(lane["colour"], "white")
        self.assertEqual(centre["dash_m"], lane["dash_m"])

    def test_finnish_delineator_sides(self):
        rows = lookup(self.catalog, self.inventory, "FI", feature="delineator",
                      evidence="normative_reference")["records"]
        self.assertEqual({r["parameters"]["side"]: r["parameters"]["reflector_shape"]
                          for r in rows}, {"left": "two_vertical_circles", "right": "rectangle"})

    def test_landscape_index_complete_and_not_spatial(self):
        index = read_landscape_index()
        self.assertFalse(index["runtime_enabled"])
        counts = {c["id"]: len(c["entries"]) for c in index["collections"]}
        self.assertEqual(counts, {"england_nca": 159, "norway_landscape_regions": 45})
        bad = copy.deepcopy(index)
        bad["collections"][0]["entries"][1]["id"] = 1
        with self.assertRaises(ValueError):
            validate_landscape_index(bad)

    def test_local_heritage_not_country_default(self):
        rows = lookup(self.catalog, self.inventory, "EE", "koguva_muhu", "building",
                      "documented_character")["records"]
        self.assertTrue(any("thatched_roofs" in r["parameters"]["candidate_traits"] for r in rows))
        tallinn = lookup(self.catalog, self.inventory, "EE", "tallinn", "building",
                         "documented_character")["records"]
        self.assertFalse(any(r["region"] == "koguva_muhu" or
                             "thatched_roofs" in r["parameters"]["candidate_traits"]
                             for r in tallinn))

    def test_scoped_furniture_geometry(self):
        rows = lookup(self.catalog, self.inventory, "ES", "barcelona", "street_furniture",
                      "normative_reference")["records"]
        bench = next(r["parameters"] for r in rows if r["id"] == "es_bcn_bench")
        self.assertEqual(bench["seat_height_range_m"], [0.4, 0.45])
        self.assertEqual(bench["recommended_seat_height_range_m"], [0.43, 0.45])
        self.assertEqual(lookup(self.catalog, self.inventory, "ES", "madrid",
                                "street_furniture", "normative_reference")["records"], [])
        broken = copy.deepcopy(self.catalog)
        row = next(r for r in broken["records"] if r["id"] == "es_bcn_bench")
        row["parameters"]["seat_height_range_m"] = [0.45, 0.4]
        with self.assertRaises(ValueError):
            validate(broken, self.inventory)

    def test_urban_era_records_not_universal(self):
        rows = lookup(self.catalog, self.inventory, "FI", "helsinki", "building",
                      "documented_character")["records"]
        self.assertTrue(any(r["context"] == "1920_1940" for r in rows))
        self.assertTrue(any(r["context"] == "1960_1970" for r in rows))
        self.assertFalse(any(r["region"] == "helsinki" for r in lookup(
            self.catalog, self.inventory, "FI", "turku", "building")["records"]))

    def test_measured_samples_preserve_basis_and_scope(self):
        data = read_data_samples(self.catalog, self.inventory)
        rows = {r["id"]: r for r in data["distributions"]}
        self.assertEqual(len(rows), 33)
        self.assertEqual(rows["stockholm_street_tree_groups_2024"]["basis"], "percent")
        self.assertNotIn("count_total", rows["stockholm_street_tree_groups_2024"])
        self.assertEqual(rows["berlin_halensee_street_tree_groups_2024"]["count_total"], 891)
        self.assertEqual(rows["vienna_street_tree_ages_2023"]["count_total"], 99382)
        district_rows = [r for r in rows.values() if r["region"].startswith("vienna_district_")]
        self.assertEqual(sum(r["count_total"] for r in district_rows), 99382)
        self.assertEqual(len(district_rows), 23)

    def test_invalid_distribution_and_runtime_activation_rejected(self):
        data = read_data_samples(self.catalog, self.inventory)
        data["distributions"][0]["categories"][0]["percent"] += 1
        with self.assertRaises(ValueError):
            validate_data_samples(data, self.catalog, self.inventory)
        data = read_data_samples(self.catalog, self.inventory)
        data["distributions"][1]["count_total"] += 1
        with self.assertRaises(ValueError):
            validate_data_samples(data, self.catalog, self.inventory)
        data = read_data_samples(self.catalog, self.inventory)
        data["distributions"][0]["activation"] = "runtime"
        with self.assertRaises(ValueError):
            validate_data_samples(data, self.catalog, self.inventory)

    def test_crop_f1_not_probability(self):
        data = read_data_samples(self.catalog, self.inventory)
        crop = data["crop_validation"]
        rows = {r["code"]: r for r in crop["classes"]}
        self.assertEqual(crop["metric"], "class_f1_percent")
        self.assertEqual(rows[1430]["f1_percent_2023"], 89.9)
        self.assertEqual(rows[2200]["f1_percent_2023"], 24.6)
        self.assertEqual(len(rows), 20)
        crop["metric"] = "spawn_probability"
        with self.assertRaises(ValueError):
            validate_data_samples(data, self.catalog, self.inventory)

    def test_rural_locality_scope(self):
        rows = lookup(self.catalog, self.inventory, "SE", "moheda")["records"]
        self.assertIn("r4_moheda_housing", {r["id"] for r in rows})
        self.assertFalse(any(r["region"] == "vrigstad" for r in rows))
        rows = lookup(self.catalog, self.inventory, "SE", "vrigstad")["records"]
        self.assertIn("r4_vrigstad2_settlement_0", {r["id"] for r in rows})
        self.assertFalse(any(r["region"] == "moheda" for r in rows))

    def test_rural_road_reference_basis_and_geometry(self):
        rows = {r["id"]: r["parameters"] for r in self.catalog["records"]}
        no = rows["r4_no_h1_passing"]
        self.assertEqual(no["reference_basis"], "historical_guidance")
        self.assertEqual(no["road_width_m"], 4)
        self.assertEqual(no["passing_width_m"], 6)
        self.assertEqual(no["passing_length_m"], 50)
        self.assertEqual(rows["r4_at_funded_rural_road"]["reference_basis"],
                         "funding_criterion")
        ie = rows["r4_ie_type2"]
        self.assertEqual(ie["pavement_width_m"], 2 * (
            ie["lane_width_m"] + ie["hard_strip_width_each_m"]))
        broken = copy.deepcopy(self.catalog)
        row = next(r for r in broken["records"] if r["id"] == "r4_no_h1_passing")
        row["parameters"]["road_width_m"] = -4
        with self.assertRaises(ValueError):
            validate(broken, self.inventory)
        row["parameters"]["road_width_m"] = 4
        row["parameters"]["passing_length_m"] = 51
        with self.assertRaises(ValueError):
            validate(broken, self.inventory)

    def test_snow_pole_and_mailbox_are_distinct(self):
        rows = {r["id"]: r["parameters"] for r in self.catalog["records"]}
        se = rows["r4_se_snow_pole"]
        self.assertEqual(se["spacing_max_m"], 60)
        self.assertEqual(se["reflector_height_m"], 0.2)
        self.assertEqual(se["installation_by_mm_dd"], "10-01")
        self.assertEqual(rows["r4_no_snow_stake_plastic"]["reflector_height_m"], 0.1)
        self.assertEqual(rows["r4_se_mailbox"]["opening_height_range_m"], [1, 1.15])
        broken = copy.deepcopy(self.catalog)
        row = next(r for r in broken["records"] if r["id"] == "r4_se_snow_pole")
        row["source_ids"] = ["r4_se_postnord_mailbox"]
        with self.assertRaises(ValueError):
            validate(broken, self.inventory)

    def test_road_length_denominators(self):
        data = read_data_samples(self.catalog, self.inventory)
        rows = {r["id"]: r for r in data["road_length_samples"]}
        lv = rows["r4_lv_surface_local_2024"]
        self.assertEqual(lv["reported_total"], 12660)
        self.assertEqual({c["group"]: c["length"] for c in lv["categories"]}["gravel"], 9246)
        self.assertEqual(rows["r4_lv_surface_regional_2024"]["reported_total"], 5485)
        self.assertEqual(rows["r4_fi_surface_2025"]["unreconciled_length"], 147)
        self.assertEqual(rows["r4_ee_gravel_traffic_2024"]["measure"], "gravel_by_traffic_length")
        self.assertEqual(rows["r4_gb_class_length_2025"]["unit"], "mile")
        self.assertIsNone(rows["r4_se_gravel_length_only"]["reported_total"])
        rows["r4_se_gravel_length_only"]["unreconciled_length"] = 0
        with self.assertRaises(ValueError):
            validate_data_samples(data, self.catalog, self.inventory)

    def test_building_stock_denominators(self):
        data = read_data_samples(self.catalog, self.inventory)
        rows = {r["id"]: r for r in data["building_stock_samples"]}
        irish_city = rows["ie_housing_type_city_2022"]
        rural = rows["ie_housing_type_highly_rural_remote_2022"]
        self.assertEqual(irish_city["unit"], "household_count")
        self.assertEqual(irish_city["reported_total"], 630193)
        self.assertEqual(rural["categories"][0]["value"], 134903)
        self.assertEqual(rows["se_small_house_dwellings_age_2025"]["unit"], "dwelling_count")
        self.assertEqual(rows["dk_roof_area_2025"]["unit"], "million_m2_roof_area")
        self.assertEqual(rows["dk_roof_area_2025"]["unreconciled_value"], 0.1)
        self.assertEqual(rows["lt_rural_single_apartment_share"]["unreconciled_value"], 21.2)
        self.assertEqual(rows["dk_building_use_area_2025"]["unit"], "million_m2_floor_area")

    def test_stock_corruption_and_wrong_unit_rejected(self):
        data = read_data_samples(self.catalog, self.inventory)
        row = data["building_stock_samples"][0]
        row["categories"][0]["value"] += 1
        with self.assertRaises(ValueError):
            validate_data_samples(data, self.catalog, self.inventory)
        row["categories"][0]["value"] -= 1
        row["unit"] = "million_m2_roof_area"
        with self.assertRaises(ValueError):
            validate_data_samples(data, self.catalog, self.inventory)

    def test_field_mapping_keeps_unknown_and_missing_geometry_distinct(self):
        data = read_data_samples(self.catalog, self.inventory)
        rows = {r["id"]: r for r in data["field_mapping_samples"]}
        codes = {e["code"]: e["meaning"] for e in rows["nl_3dbag_roof_type"]["entries"]}
        self.assertEqual(rows["nl_3dbag_roof_type"]["source_field"], "b3_dak_type")
        self.assertNotEqual(codes["no points"], codes["horizontal"])
        self.assertNotEqual(codes["no planes"], codes["unknown"])
        wall = {e["code"]: e["meaning"] for e in rows["dk_bbr_wall_codes"]["entries"]}
        self.assertEqual(wall[80], "none")
        self.assertEqual(wall[90], "other")
        rows["dk_bbr_wall_codes"]["entries"].append({"code": 80, "meaning": "unknown"})
        with self.assertRaises(ValueError):
            validate_data_samples(data, self.catalog, self.inventory)

    def test_bus_shelter_guidance_not_general_default(self):
        records = {r["id"]: r for r in self.catalog["records"]}
        fi = records["fi_bus_shelter_dimensions"]["parameters"]
        self.assertEqual(fi["reference_basis"], "historical_guidance")
        self.assertEqual(fi["interior_length_min_m"], 2)
        self.assertEqual(fi["interior_length_recommended_m"], 3)
        self.assertEqual(records["ie_bus_hardstanding_example"]["parameters"]["reference_basis"],
                         "documented_case")
        self.assertNotIn("gb_edinburgh_bus_pole", {r["id"] for r in lookup(
            self.catalog, self.inventory, "GB", "devon")["records"]})
        bad = copy.deepcopy(self.catalog)
        row = next(r for r in bad["records"] if r["id"] == "fi_bus_shelter_dimensions")
        row["parameters"]["interior_length_recommended_m"] = 1
        with self.assertRaises(ValueError):
            validate(bad, self.inventory)

    def test_postwar_and_road_surface_context(self):
        rows = lookup(self.catalog, self.inventory, "SE", "bromolla", "building")["records"]
        self.assertIn("se_bromolla_1970s", {r["id"] for r in rows})
        self.assertNotIn("se_vatternas_1970s", {r["id"] for r in rows})
        road = lookup(self.catalog, self.inventory, "SE", feature="road_surface")["records"]
        self.assertTrue(all(r["evidence"] == "documented_character" for r in road))
        self.assertTrue(any(r["id"] == "se_y1b_y1g" for r in road))

    def test_road_length_corruption_rejected(self):
        data = read_data_samples(self.catalog, self.inventory)
        data["road_length_samples"][0]["categories"][0]["length"] += 1
        with self.assertRaises(ValueError):
            validate_data_samples(data, self.catalog, self.inventory)

    def test_service_access_case_counts_and_source_scope(self):
        data = read_data_samples(self.catalog, self.inventory)
        rows = data["service_access_samples"]
        self.assertEqual(len(rows), 110)
        groups = {}
        for row in rows:
            groups.setdefault(row["service"], set()).add(row["region"])
        self.assertEqual(len(groups), 5)
        self.assertTrue(all(len(regions) == 22 and "riket" in regions
                            for regions in groups.values()))
        self.assertEqual(len({frozenset(regions) for regions in groups.values()}), 1)
        gotland = next(r for r in rows if r["id"] == "se_full_range_grocery_gotland_2022")
        self.assertEqual(gotland["categories"][0]["percent"], 58.3)
        self.assertEqual(gotland["change_since"], "2012")

    def test_service_missing_cell_is_not_zero(self):
        data = read_data_samples(self.catalog, self.inventory)
        blekinge = next(r for r in data["service_access_samples"]
                        if r["id"] == "se_full_range_grocery_blekinge_2022")
        self.assertIsNone(blekinge["categories"][-1]["percent"])
        self.assertIsNone(blekinge["unreconciled_percentage_points"])
        blekinge["categories"][-1]["percent"] = 0
        with self.assertRaises(ValueError):
            validate_data_samples(data, self.catalog, self.inventory)

    def test_service_access_not_spawn_weights(self):
        data = read_data_samples(self.catalog, self.inventory)
        data["service_access_samples"][0]["weights"] = [1, 0, 0, 0]
        with self.assertRaises(ValueError):
            validate_data_samples(data, self.catalog, self.inventory)

    def test_gerk_and_historical_equipment_codes(self):
        data = read_data_samples(self.catalog, self.inventory)
        mapping = {r["id"]: r for r in data["field_mapping_samples"]}
        a = {r["code"]: r["meaning"] for r in mapping["si_gerk_raba_examples"]["entries"]}
        self.assertEqual(a[1520], "hedgerow")
        self.assertIn("geography", mapping["si_gerk_raba_examples"]["limitations"])
        self.assertIn("Historical", mapping["fr_bpe_2020_typequ"]["limitations"])
        self.assertIn("Historical", mapping["fr_bpe_2021_typequ"]["limitations"])

    def test_local_shop_and_farm_reference_not_country_default(self):
        self.assertTrue(lookup(self.catalog, self.inventory, "IE", "galway",
                               "shopfront")["records"])
        self.assertFalse(lookup(self.catalog, self.inventory, "IE", "unrelated",
                                "shopfront")["records"])
        self.assertTrue(any(r["id"].startswith("r6_farm_") for r in
                            lookup(self.catalog, self.inventory, "SE", feature="farmyard")["records"]))

    def test_built_land_units_and_published_rounding(self):
        data = read_data_samples(self.catalog, self.inventory)
        rows = data["land_use_area_samples"]
        self.assertEqual(len(rows), 22)
        national = next(r for r in rows if r["region"] == "riket")
        self.assertEqual(national["unit"], "hectare")
        self.assertEqual(national["reported_total"], 1282628)
        self.assertEqual(national["unreconciled_value"], -1)
        self.assertEqual(next(c["value"] for c in national["categories"]
                              if c["group"] == "manufacturing_land"), 61033)
        national["unit"] = "building_count"
        with self.assertRaises(ValueError):
            validate_data_samples(data, self.catalog, self.inventory)

    def test_activity_area_count_not_buildings(self):
        data = read_data_samples(self.catalog, self.inventory)
        rows = data["activity_area_samples"]
        self.assertEqual(len(rows), 22)
        national = next(r for r in rows if r["region"] == "riket")
        self.assertEqual(national["area_count"], 3743)
        self.assertIsNone(national["employee_count"])
        self.assertIsNone(national["workplace_count"])
        d = data["activity_area_type_samples"][0]
        self.assertEqual(d["reported_total"], 3743)
        self.assertEqual(d["unit"], "statistical_area_count")
        d["weights"] = [1, 0, 0, 0, 0]
        with self.assertRaises(ValueError):
            validate_data_samples(data, self.catalog, self.inventory)

    def test_cross_regional_field_mappings_no_data_and_mixed_use(self):
        data = read_data_samples(self.catalog, self.inventory)
        mappings = {r["id"]: r for r in data["field_mapping_samples"]}
        a = mappings["eu_ua_2021_code"]
        self.assertNotIn("country", a)
        self.assertEqual(a["scope"], "Europe")
        classes = {e["code"]: e["meaning"] for e in a["entries"]}
        self.assertNotIn("14100", classes)
        self.assertEqual(classes["14130"], "green_urban_unknown_access")
        self.assertEqual(classes["92000"], "no_data_missing_imagery")
        imd = {r["code"]: r["meaning"] for r in mappings["eu_imd_2021_boundary_values"]["entries"]}
        self.assertEqual(imd[0], "non_impervious")
        self.assertEqual(imd[255], "outside_area")
        use = {r["code"]: r["meaning"] for r in mappings["fr_ocs_ge_ng_use"]["entries"]}
        self.assertNotEqual(use["US6.2"], use["US6.6"])
        self.assertNotEqual(use["US235"], use["US5"])
        a["country"] = "SE"
        with self.assertRaises(ValueError):
            validate_data_samples(data, self.catalog, self.inventory)

    def test_culvert_inlet_and_outlet_are_not_collapsed(self):
        data = read_data_samples(self.catalog, self.inventory)
        mappings = {r["id"]: r for r in data["field_mapping_samples"]}
        self.assertNotEqual(mappings["se_culvert_inlet_type"]["source_field"],
                            mappings["se_culvert_outlet_type"]["source_field"])
        k = {r["code"]: r["meaning"] for r in mappings["se_culvert_inlet_type"]["entries"]}
        self.assertEqual(k[6], "arch")
        self.assertEqual(k[7], "likely_location")
        self.assertEqual(k[9], "unknown")
        q = {r["code"]: r["meaning"] for r in mappings["se_culvert_outlet_protection"]["entries"]}
        self.assertNotEqual(q[2], q[3])
        self.assertNotEqual(q[2], q[9])

    def test_fringe_local_scope_and_road_edge_evidence(self):
        rows = lookup(self.catalog, self.inventory, "NL", "elspeet", "industrial_site")["records"]
        self.assertTrue(any(r["id"].startswith("r7_") for r in rows))
        self.assertFalse(any(r["region"] == "elspeet" for r in lookup(
            self.catalog, self.inventory, "NL", "unrelated", "industrial_site")["records"]))
        edge = lookup(self.catalog, self.inventory, "IE", feature="road_edge")["records"]
        self.assertTrue(any(r["id"].startswith("r7_road_edge") for r in edge))
        self.assertTrue(all(r["activation"] == "research_only" for r in edge))



    def test_allotment_stock_published_subsets_and_district_totals(self):
        data = read_data_samples(self.catalog, self.inventory)
        rows = data["allotment_stock_samples"]
        self.assertEqual(len(rows), 13)
        overall = next(r for r in rows if r["region"] == "berlin")
        self.assertEqual((overall["site_count"], overall["parcel_count"], overall["area_hectare"]),
                         (869, 70500, 2879.9))
        districts = [r for r in rows if r is not overall]
        for field in ("site_count", "parcel_count", "area_hectare"):
            self.assertAlmostEqual(sum(r[field] for r in districts), overall[field])
            self.assertAlmostEqual(sum(r["permanent_plan_subset"][field] for r in districts),
                                   overall["permanent_plan_subset"][field])
        pankow = next(r for r in rows if r["region"] == "berlin_pankow")
        self.assertEqual(pankow["parcel_count"], 10219)
        self.assertEqual(pankow["permanent_plan_subset"]["parcel_count"], 0)

    def test_invalid_allotment_subset_and_runtime_rejected(self):
        data = read_data_samples(self.catalog, self.inventory)
        for key, value in (("parcel_count", 999999), ("area_hectare", -1),
                           ("site_count", None)):
            bad = copy.deepcopy(data)
            bad["allotment_stock_samples"][0]["permanent_plan_subset"][key] = value
            with self.assertRaises(ValueError):
                validate_data_samples(bad, self.catalog, self.inventory)
        bad = copy.deepcopy(data)
        bad["allotment_stock_samples"][0]["activation"] = "runtime"
        with self.assertRaises(ValueError):
            validate_data_samples(bad, self.catalog, self.inventory)

    def test_facility_extent_and_component_codes_distinct(self):
        data = read_data_samples(self.catalog, self.inventory)
        mappings = {r["id"]: r for r in data["field_mapping_samples"]}
        a = {e["code"]: e["meaning"] for e in mappings["r8_se_topo10_area_type"]["entries"]}
        b = {e["code"]: e["meaning"] for e in mappings["r8_se_topo10_point_type"]["entries"]}
        self.assertEqual(a[2833], "recreation_area")
        self.assertEqual(a[2835], "sports_pitch_or_track")
        self.assertEqual(b[2844], "sports_pitch_or_track_point")
        self.assertFalse(set(a) & set(b))
        use = {e["code"]: e["meaning"] for e in mappings["r8_se_topo10_civic_use"]["entries"]}
        self.assertEqual(use["Avfallsanläggning"], "waste_facility_excluding_small_recycling_station")

    def test_sport_detail_and_recycling_classes_preserve_unknowns(self):
        data = read_data_samples(self.catalog, self.inventory)
        mappings = {r["id"]: r for r in data["field_mapping_samples"]}
        broad = {e["code"]: e["meaning"] for e in mappings["r8_fr_bdtopo_sport_nature"]["entries"]}
        detail = {e["code"]: e["meaning"] for e in mappings["r8_fr_bdtopo_sport_detail"]["entries"]}
        self.assertEqual(broad["Terrain de tennis"], "tennis_or_padel")
        self.assertEqual(detail["Terrain de padel"], "padel")
        self.assertEqual(detail["Sans valeur"], "no_detail_value")
        waste = {e["code"]: e["meaning"] for e in mappings["r8_nl_imgeo_bak_plus"]["entries"]}
        self.assertEqual(len({waste["afvalbak"], waste["container"], waste["afval apart plaats"]}), 3)

    def test_local_playground_phaseout_is_not_current_absence(self):
        row = next(r for r in lookup(self.catalog, self.inventory, "SE", "vrigstad",
                                     "playground")["records"] if r["id"] == "r8_se_vrigstad_play_phaseout")
        self.assertEqual(row["context"], "planned_change")
        self.assertIn("not evidence", row["limitations"])
        unrelated = lookup(self.catalog, self.inventory, "SE", "moheda", "playground")["records"]
        self.assertFalse(any(r["id"] == row["id"] for r in unrelated))
        pitch = lookup(self.catalog, self.inventory, "SE", "moheda", "sports_facility")["records"]
        self.assertTrue(any("gravel" in r["parameters"]["candidate_traits"][0]
                            for r in pitch if r["id"] == "r8_se_moheda_gravel_pitch"))

    def test_allotment_country_sample_filter_links_sources(self):
        import json
        import subprocess
        import sys
        from pathlib import Path
        script = str(Path(__file__).with_name("lookup.py"))
        def sample(country):
            return json.loads(subprocess.check_output([sys.executable, script, "samples",
                                                       "--country", country], text=True))
        de = sample("DE")
        self.assertEqual(len(de["allotment_stock_samples"]), 13)
        self.assertIn("r8_de_berlin_allotment_stock", {r["id"] for r in de["sources"]})
        se = sample("SE")
        self.assertFalse(se["allotment_stock_samples"])
        self.assertNotIn("r8_de_berlin_allotment_stock", {r["id"] for r in se["sources"]})
        self.assertFalse(de["runtime_enabled"])


    def test_outdoor_codes_distinguish_coverage_and_components(self):
        data = read_data_samples(self.catalog, self.inventory)
        mappings = {r["id"]: {e["code"]: e["meaning"] for e in r["entries"]}
                    for r in data["field_mapping_samples"]}
        pub = mappings["r9_se_nv_published"]
        self.assertEqual(pub["Nej"], "not_approved_no_data_served")
        self.assertEqual(mappings["r9_se_nv_facility_type"]["Rastplats"], "picnic_component")
        self.assertEqual(mappings["r9_se_nv_picnic_subtype"]["Bänkbord"], "picnic_table_with_benches")
        self.assertEqual(mappings["r9_se_lm_facility_purpose"]["Ställplats"], "motorhome_stop_not_collected")
        self.assertNotEqual(mappings["r9_dk_geofa_facilities"][4],
                            mappings["r9_dk_geofa_facilities"][5])

    def test_route_and_water_geometry_semantics_are_distinct(self):
        data = read_data_samples(self.catalog, self.inventory)
        mappings = {r["id"]: {e["code"]: e["meaning"] for e in r["entries"]}
                    for r in data["field_mapping_samples"]}
        trail = mappings["r9_se_nv_trail_type"]
        self.assertEqual(trail["Roddpassage längs vandringsled"], "rowing_crossing")
        self.assertNotEqual(trail["Vinterled"], trail["Vandringsled"])
        hydro = mappings["r9_se_lm_hydro_line"]
        self.assertEqual(len({hydro[1902], hydro[1905], hydro[1907]}), 3)
        row = next(r for r in self.catalog["records"] if r["id"] == "r9_se_jetty_selection")
        self.assertIn("20 m", row["parameters"]["candidate_traits"][0])
        self.assertIn("10 m", row["parameters"]["candidate_traits"][1])

    def test_small_lake_local_records_do_not_leak(self):
        local = lookup(self.catalog, self.inventory, "SE", "vrigstad", "bathing_place")["records"]
        self.assertTrue(any(r["id"] == "r9_se_slattsjon" for r in local))
        self.assertFalse(any(r["id"] == "r9_se_sjoanas" for r in local))
        salka = lookup(self.catalog, self.inventory, "SE", "salka", "outdoor_facility")
        self.assertTrue(any(r["id"] == "r9_se_salka_hut" for r in salka["records"]))
        self.assertFalse(salka["runtime_enabled"])

    def test_nautical_capacity_denominators_and_units(self):
        data = read_data_samples(self.catalog, self.inventory)
        rows = {r["id"]: r for r in data["nautical_capacity_samples"]}
        self.assertEqual(rows["r9_hr_facility_types_2025"]["reported_total"], 216)
        self.assertEqual(rows["r9_hr_sea_mooring_capacity_2025"]["reported_total"], 18850)
        self.assertEqual(rows["r9_hr_sea_mooring_capacity_2024"]["reported_total"], 19073)
        facility = {r["group"]: r["count"] for r in rows["r9_hr_facility_types_2025"]["categories"]}
        self.assertEqual(facility["water_marina"] + facility["land_marina"], 86)
        for key, value in (("unit", "boat_count"), ("reported_total", 216000),
                           ("measure", "sea_mooring_capacity_by_vessel_length"), ("weights", [1])):
            broken = copy.deepcopy(data)
            broken["nautical_capacity_samples"][0][key] = value
            with self.assertRaises(ValueError):
                validate_data_samples(broken, self.catalog, self.inventory)

    def test_nautical_country_filter_includes_linked_source(self):
        import json
        import subprocess
        import sys
        from pathlib import Path
        script = str(Path(__file__).with_name("lookup.py"))
        def sample(country):
            return json.loads(subprocess.check_output([sys.executable, script, "samples",
                                                       "--country", country], text=True))
        hr = sample("HR")
        self.assertEqual(len(hr["nautical_capacity_samples"]), 3)
        self.assertIn("r9_hr_nautical", {r["id"] for r in hr["sources"]})
        se = sample("SE")
        self.assertFalse(se["nautical_capacity_samples"])
        self.assertNotIn("r9_hr_nautical", {r["id"] for r in se["sources"]})
        self.assertFalse(hr["runtime_enabled"])


    def test_fishing_fleet_keeps_chart_and_headline_separate(self):
        data = read_data_samples(self.catalog, self.inventory)
        rows = {r["country"]: r for r in data["fishing_fleet_profile_samples"]}
        self.assertEqual(len(rows), 21)
        self.assertEqual(sum(r["gear_distribution"] is not None for r in rows.values()), 15)
        self.assertEqual(rows["BE"]["profile_stock_total"], 61)
        be = {c["group"]: c["percent"] for c in rows["BE"]["length_distribution"]}
        self.assertEqual(be["12-23 m"], 43.33333)
        self.assertNotAlmostEqual(be["12-23 m"] * 61 / 100,
                                  round(be["12-23 m"] * 61 / 100), places=3)
        self.assertIsNone(rows["BE"]["chart_observation_year"])
        self.assertIsNone(rows["BE"]["gear_distribution"])
        self.assertEqual(rows["SI"]["profile_stock_year"], 2024)
        self.assertEqual(rows["LT"]["profile_stock_total"], 105)
        for key, value in (("chart_observation_year", 2025), ("count_total", 61),
                           ("weights", [1]), ("gear_distribution", [])):
            broken = copy.deepcopy(data)
            broken["fishing_fleet_profile_samples"][0][key] = value
            with self.assertRaises(ValueError):
                validate_data_samples(broken, self.catalog, self.inventory)
        broken = copy.deepcopy(data)
        broken["fishing_fleet_profile_samples"][0]["length_distribution"][0]["percent"] += 1
        with self.assertRaises(ValueError):
            validate_data_samples(broken, self.catalog, self.inventory)

    def test_polish_navigation_length_and_vessel_stock_are_separate(self):
        data = read_data_samples(self.catalog, self.inventory)
        rows = {r["id"]: r for r in data["inland_waterway_samples"]}
        self.assertEqual(rows["r10_pl_network_length_by_type_2023"]["reported_total"], 3767.4)
        self.assertEqual(rows["r10_pl_exploited_length_by_type_2023"]["reported_total"], 3549.2)
        self.assertEqual(rows["r10_pl_network_length_by_class_2023"]["reported_total"], 3767.4)
        stock = {r["id"]: r for r in data["inland_vessel_stock_samples"]}
        self.assertEqual(stock["r10_pl_barge_2023"]["reported_total"], 250)
        self.assertIsNone(stock["r10_pl_barge_2023"]["categories"][-2]["count"])
        self.assertEqual(stock["r10_pl_tug_2023"]["reported_total"], 30)
        for family, key, value in (
                ("inland_waterway_samples", "reported_total", 0),
                ("inland_waterway_samples", "unit", "vessel_count"),
                ("inland_vessel_stock_samples", "reported_total", 100),
                ("inland_vessel_stock_samples", "weights", [1])):
            broken = copy.deepcopy(data)
            broken[family][0][key] = value
            with self.assertRaises(ValueError):
                validate_data_samples(broken, self.catalog, self.inventory)

    def test_canal_structure_semantics_and_local_scope(self):
        data = read_data_samples(self.catalog, self.inventory)
        maps = {r["id"]: {c["code"]: c["meaning"] for c in r["entries"]}
                for r in data["field_mapping_samples"]}
        m = maps["r10_nl_structure_codes"]
        self.assertNotEqual(m["sluis"], m["stuw"])
        self.assertEqual(m["steiger"], "fixed_nonfloating_jetty")
        m = maps["r10_nl_water_fitting_codes"]
        self.assertNotEqual(m["meerpaal"], m["remmingswerk"])
        gr = lookup(self.catalog, self.inventory, "GR", "klima_milos", "coastal_building")
        self.assertTrue(any(r["id"] == "r10_gr_klima" for r in gr["records"]))
        other = lookup(self.catalog, self.inventory, "GR", "crete", "coastal_building")
        self.assertFalse(any(r["id"] == "r10_gr_klima" for r in other["records"]))

    def test_fleet_and_waterway_country_filter_links_sources(self):
        import json
        import subprocess
        import sys
        from pathlib import Path
        script = str(Path(__file__).with_name("lookup.py"))
        def sample(country):
            return json.loads(subprocess.check_output([sys.executable, script, "samples",
                                                       "--country", country], text=True))
        pl = sample("PL")
        self.assertEqual(len(pl["fishing_fleet_profile_samples"]), 1)
        self.assertEqual(len(pl["inland_waterway_samples"]), 4)
        self.assertEqual(len(pl["inland_vessel_stock_samples"]), 8)
        self.assertIn("r10_pl_inland_stats", {r["id"] for r in pl["sources"]})
        ee = sample("EE")
        self.assertFalse(ee["inland_waterway_samples"])
        self.assertFalse(ee["inland_vessel_stock_samples"])
        self.assertEqual(len(ee["fishing_fleet_profile_samples"]), 1)
        self.assertIn("r10_fleet_ee", {r["id"] for r in ee["sources"]})
        self.assertNotIn("r10_pl_inland_stats", {r["id"] for r in ee["sources"]})
        self.assertFalse(pl["runtime_enabled"])

    def test_microregional_polish_roof_typologies(self):
        data = read_data_samples(self.catalog, self.inventory)
        rows = {r["id"]: r for r in data["building_detail_samples"]}
        for region, ratio in (("klodzko", [2, 2.5]),
                              ("jelenia_gora", [2, 3]),
                              ("milicz_barycz", [1.5, 2])):
            self.assertEqual(rows[f"r11_pl_{region}_ratio"]["values"], ratio)
            pitch = rows[f"r11_pl_{region}_pitch"]
            self.assertEqual(pitch["values"], [45])
            self.assertEqual(pitch["relation"], "approximate")
        local = lookup(self.catalog, self.inventory, "PL", "klodzko", "building_detail")
        self.assertTrue(any(r["region"] == "klodzko" for r in local["records"]))
        self.assertFalse(any(r["region"] == "milicz_barycz" for r in local["records"]))

    def test_eaves_and_gable_verge_are_distinct(self):
        data = read_data_samples(self.catalog, self.inventory)
        rows = {r["id"]: r for r in data["building_detail_samples"]}
        eave = rows["r11_ro_dambovita_eaves"]
        verge = rows["r11_ro_dambovita_verge"]
        self.assertEqual(eave["values"], [0.8, 1.2])
        self.assertEqual(verge["values"], [0.15, 0.4])
        self.assertNotEqual(eave["measure"], verge["measure"])
        self.assertEqual(eave["basis"], "design_guidance")
        self.assertEqual(rows["r11_ro_teleorman_eaves"]["basis"], "documented_typology")

    def test_mapping_selection_and_artificial_model_are_not_building_dimensions(self):
        data = read_data_samples(self.catalog, self.inventory)
        rows = {r["id"]: r for r in data["building_detail_samples"]}
        for name, value, relation in (("fence_length", 10, "min_inclusive"),
                                      ("fence_height", 1, "min_inclusive"),
                                      ("openings", 1, "less_than")):
            row = rows[f"r11_nl_bgt_{name}"]
            self.assertEqual(row["values"], [value])
            self.assertEqual(row["relation"], relation)
            self.assertEqual(row["basis"], "mapping_selection")
        roof = rows["r11_ch_solid_thickness"]
        self.assertEqual(roof["values"], [0.2])
        self.assertEqual(roof["basis"], "dataset_modeling")
        for key, value in (("basis", "documented_typology"),
                           ("measure", "eave_projection")):
            broken = copy.deepcopy(data)
            next(r for r in broken["building_detail_samples"]
                 if r["id"] == roof["id"])[key] = value
            with self.assertRaises(ValueError):
                validate_data_samples(broken, self.catalog, self.inventory)

    def test_invalid_building_detail_rejected(self):
        data = read_data_samples(self.catalog, self.inventory)
        for rid, key, value in (
                ("r11_pl_klodzko_ratio", "values", [2.5, 2]),
                ("r11_pl_klodzko_ratio", "values", [0.5, 2]),
                ("r11_pl_klodzko_ratio", "weights", [0.5, 0.5]),
                ("r11_pl_klodzko_pitch", "values", [45, 50]),
                ("r11_pl_klodzko_pitch", "values", [95]),
                ("r11_pl_klodzko_pitch", "unit", "m"),
                ("r11_pl_klodzko_pitch", "source_ids", ["plonkit_se"]),
                ("r11_nl_bgt_openings", "relation", "min_inclusive")):
            broken = copy.deepcopy(data)
            next(r for r in broken["building_detail_samples"]
                 if r["id"] == rid)[key] = value
            with self.assertRaises(ValueError):
                validate_data_samples(broken, self.catalog, self.inventory)

    def test_danish_material_area_counts_and_regional_denominator(self):
        data = read_data_samples(self.catalog, self.inventory)
        rows = {r["id"]: r for r in data["building_stock_samples"]}
        roof = rows["r11_dk_detached_roof_report"]
        walls = rows["r11_dk_detached_wall_report"]
        self.assertEqual(roof["reported_total"], 1125207)
        self.assertEqual(walls["reported_total"], 1125207)
        self.assertEqual(roof["unit"], "building_count")
        self.assertEqual({r["group"]: r["value"] for r in roof["categories"]}
                         ["fibre_cement_including_asbestos"], 484936)
        self.assertEqual(rows["r11_dk_roof_area_2026"]["unit"], "million_m2_roof_area")
        thatch = rows["r11_dk_thatch_region_2026"]
        self.assertEqual(thatch["reported_total"], 52509)
        self.assertEqual(thatch["categories"][-1]["group"], "remaining_regions_derived")
        self.assertEqual(thatch["categories"][-1]["value"], 32361)

    def test_portuguese_roof_labels_and_unreported_shares(self):
        data = read_data_samples(self.catalog, self.inventory)
        rows = {r["id"]: r for r in data["building_stock_samples"]}
        roof = rows["r11_pt_roof_2011"]
        values = {r["group"]: r["value"] for r in roof["categories"]}
        self.assertEqual(values["terrace_flat"], 105563)
        self.assertEqual(values["pitched_other_covering"], 65129)
        self.assertEqual(roof["reported_total"], 3544389)
        for region, residual in (("algarve", 2.0), ("madeira", 1.6)):
            row = rows[f"r11_pt_roof_{region}_2011"]
            self.assertEqual(row["unreconciled_value"], residual)
            self.assertEqual(row["unit"], "percent_buildings")
            self.assertNotIn("other", {r["group"] for r in row["categories"]})

    def test_building_detail_country_filter_and_linked_sources(self):
        import json
        import subprocess
        import sys
        from pathlib import Path
        script = str(Path(__file__).with_name("lookup.py"))
        def sample(country):
            return json.loads(subprocess.check_output([sys.executable, script, "samples",
                                                       "--country", country], text=True))
        ro = sample("RO")
        self.assertEqual(len(ro["building_detail_samples"]), 19)
        self.assertTrue(all(r["country"] == "RO" for r in ro["building_detail_samples"]))
        self.assertIn("r11_ro_dambovita", {r["id"] for r in ro["sources"]})
        ch = sample("CH")
        self.assertEqual(len(ch["building_detail_samples"]), 1)
        self.assertIn("r11_ch_roof", {r["id"] for r in ch["sources"]})
        self.assertNotIn("r11_ro_dambovita", {r["id"] for r in ch["sources"]})
        self.assertFalse(sample("ZZ")["building_detail_samples"])


if __name__ == "__main__":
    unittest.main()

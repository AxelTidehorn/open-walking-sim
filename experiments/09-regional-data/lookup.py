#!/usr/bin/env python3
"""Offline research-catalogue lookup; never produces a gameplay profile."""

import argparse
import json
import math
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent
EVIDENCE = {"normative_reference", "documented_character", "community_hypothesis"}


def require(condition, message):
    if not condition:
        raise ValueError(message)


def unique_index(rows, key):
    result = {}
    for row in rows:
        value = row[key]
        require(isinstance(value, str) and value, f"invalid {key}: {value!r}")
        require(value not in result, f"duplicate {key}: {value}")
        result[value] = row
    return result


def positive_number(value):
    return (type(value) in (float, int) and math.isfinite(value) and value > 0)


def read_catalog(root=ROOT):
    with (root / "catalog.json").open(encoding="utf-8") as file:
        catalog = json.load(file)
    with (root / "road_sign_inventory.json").open(encoding="utf-8") as file:
        inventory = json.load(file)
    validate(catalog, inventory)
    return catalog, inventory


def read_landscape_index(root=ROOT):
    with (root / "landscape_index.json").open(encoding="utf-8") as file:
        index = json.load(file)
    validate_landscape_index(index)
    return index


def validate_landscape_index(index):
    require(index["schema_version"] == 1 and index["status"] == "research_index"
            and index["runtime_enabled"] is False, "invalid landscape research index")
    unique_index(index["collections"] + index["additional_collections"], "id")
    for collection in index["collections"]:
        entries = collection["entries"]
        require(collection["source_url"].startswith("https://") and
                collection["boundary_reference"].startswith("https://"),
                "missing landscape source")
        require(len(entries) == collection["reported_count"] and
                sorted(r["id"] for r in entries) == list(range(1, len(entries) + 1)),
                f'{collection["id"]}: incomplete or duplicate IDs')
        require(all(type(r["id"]) is int and isinstance(r["name"], str) and
                    r["name"].strip() for r in entries), "invalid landscape label")
    for lead in index["additional_collections"]:
        require(lead["status"] == "source_lead_only" and "entries" not in lead
                and lead["source_url"].startswith("https://") and
                type(lead["reported_count"]) is int and lead["reported_count"] > 0,
                "invalid landscape source lead")


def read_data_samples(catalog, inventory, root=ROOT):
    with (root / "data_samples.json").open(encoding="utf-8") as file:
        data = json.load(file)
    validate_data_samples(data, catalog, inventory)
    return data


def validate_data_samples(data, catalog, inventory):
    require(data["schema_version"] == 1 and data["status"] == "research_samples"
            and data["runtime_enabled"] is False, "invalid sample research status")
    source_types = {row["id"]: row["type"] for row in catalog["sources"]}
    source_ids = set(source_types)
    countries = {row["country"] for row in inventory["countries"]}

    def sources(row):
        ids = row["source_ids"]
        require(ids and len(ids) == len(set(ids)) and set(ids) <= source_ids,
                "missing or unknown sample source")
        require(bool(row["limitations"]), "missing sample limitation")

    unique_index(data["distributions"] + data["road_length_samples"] +
                 data["dataset_candidates"] + data["building_stock_samples"] +
                 data["building_detail_samples"] +
                 data["field_mapping_samples"] + data["service_access_samples"] +
                 data["land_use_area_samples"] + data["activity_area_samples"] +
                 data["activity_area_type_samples"] + data["allotment_stock_samples"] +
                 data["nautical_capacity_samples"] + data["fishing_fleet_profile_samples"] +
                 data["inland_waterway_samples"] + data["inland_vessel_stock_samples"], "id")
    for row in data["distributions"]:
        sources(row)
        require(row["country"] in countries and row["region"] and row["population"]
                and row["observed_on"] and row["activation"] == "research_only",
                "invalid distribution scope or activation")
        require(row["measure"] in {"tree_group", "age_group"}, "invalid sample measure")
        categories = row["categories"]
        unique_index(categories, "group")
        require(bool(categories), "empty categories")
        if row["basis"] == "counts":
            require(type(row["count_total"]) is int and row["count_total"] > 0
                    and all(set(c) == {"group", "count"} and type(c["count"]) is int
                            and c["count"] >= 0 for c in categories)
                    and sum(c["count"] for c in categories) == row["count_total"],
                    "invalid distribution denominator or counts")
        else:
            require(row["basis"] == "percent" and "count_total" not in row
                    and all(set(c) == {"group", "percent"} and
                            type(c["percent"]) in (int, float) and
                            0 <= c["percent"] <= 100 for c in categories)
                    and abs(sum(c["percent"] for c in categories) - 100) <= 0.1,
                    "invalid reported percentages")
    for row in data["road_length_samples"]:
        sources(row)
        require(row["country"] in countries and row["region"] and row["population"]
                and row["observed_on"] and row["activation"] == "research_only",
                "invalid road length scope or activation")
        require(row["unit"] in {"km", "mile"} and row["measure"] in
                {"surface_length", "condition_length", "gravel_by_traffic_length",
                 "road_class_length"}, "invalid road length measure")
        categories = row["categories"]
        unique_index(categories, "group")
        require(categories and all(set(c) == {"group", "length"} and
                type(c["length"]) in (int, float) and math.isfinite(c["length"])
                and c["length"] >= 0 for c in categories), "invalid road lengths")
        total, residual = row["reported_total"], row["unreconciled_length"]
        if total is None:
            require(residual is None, "unknown total must not have a residual")
        else:
            require(positive_number(total) and type(residual) in (int, float)
                    and math.isfinite(residual) and math.isclose(
                        total - sum(c["length"] for c in categories), residual,
                        rel_tol=0, abs_tol=0.00001), "road length total mismatch")
        require("weights" not in row, "aggregate lengths are not spawn weights")
    for row in data["building_stock_samples"]:
        sources(row)
        require(row["country"] in countries and row["region"] and row["population"]
                and row["observed_on"] and row["activation"] == "research_only",
                "invalid building stock scope or activation")
        measures = {
            "construction_period": {"dwelling_count", "household_count", "building_count"},
            "dwelling_type": {"dwelling_count", "household_count", "percent_dwellings"},
            "roof_material": {"million_m2_roof_area", "building_count"},
            "roof_category": {"building_count", "percent_buildings"},
            "exterior_material": {"building_count"},
            "structural_material": {"building_count"},
            "thatch_region": {"building_count"},
            "building_use": {"million_m2_floor_area"},
        }
        require(row["unit"] in measures.get(row["measure"], set()),
                "incompatible stock measure/unit")
        categories = row["categories"]
        unique_index(categories, "group")
        require(categories and all(set(c) == {"group", "value"} and
                type(c["value"]) in (int, float) and math.isfinite(c["value"])
                and c["value"] >= 0 for c in categories), "invalid stock values")
        total, residual = row["reported_total"], row["unreconciled_value"]
        require(positive_number(total) and type(residual) in (int, float)
                and math.isfinite(residual) and math.isclose(
                    total - sum(c["value"] for c in categories), residual,
                    rel_tol=0, abs_tol=0.00001), "stock total mismatch")
        if row["unit"].endswith("_count"):
            require(type(total) is int and residual == 0 and
                    all(type(c["value"]) is int for c in categories),
                    "stock counts must be integer and reconcile")
        if row["unit"] in {"percent_dwellings", "percent_buildings"}:
            require(total == 100 and residual >= 0, "invalid stock shares")
        require("weights" not in row, "aggregate stock is not spawn weights")
    detail_units = {
        "plan_long_short_ratio": "ratio", "roof_pitch": "degree",
        "eave_projection": "m", "gable_verge_projection": "m",
        "foundation_visible_height": "m", "fence_height": "m",
        "bargeboard_width": "m", "eaves_height": "m", "roof_span": "m",
        "fence_length": "m", "unrecorded_gap_width": "m",
        "synthetic_roof_extrusion": "m",
        "roof_wall_height_ratio": "ratio", "gate_opening_width": "m",
        "gate_opening_height": "m", "facade_width": "m", "storeys": "count",
    }
    selection_measures = {"fence_height", "fence_length", "unrecorded_gap_width"}
    for row in data["building_detail_samples"]:
        sources(row)
        require(set(row) == {"id", "country", "region", "typology", "measure", "unit",
                             "relation", "values", "source_ids", "basis", "limitations",
                             "activation"}, "unexpected building detail field")
        require(row["country"] in countries and row["region"] and row["typology"]
                and row["activation"] == "research_only",
                "invalid building detail scope or activation")
        measure, unit, relation = row["measure"], row["unit"], row["relation"]
        require(detail_units.get(measure) == unit, "incompatible detail measure/unit")
        values = row["values"]
        require(isinstance(values, list) and all(positive_number(v) for v in values),
                "invalid building detail values")
        if relation in {"range", "approximate_range"}:
            require(len(values) == 2 and values[0] <= values[1],
                    "invalid building detail range")
        else:
            require(relation in {"approximate", "greater_than", "max_inclusive",
                                 "nominal", "min_inclusive", "less_than"}
                    and len(values) == 1, "invalid building detail relation")
        if unit == "degree":
            require(all(v <= 90 for v in values), "roof pitch exceeds 90 degrees")
        if unit == "count":
            require(all(type(v) is int for v in values), "storeys must be integer")
        if unit == "ratio":
            require(all(v >= 1 for v in values), "ratio below one")
        kinds = {source_types[sid] for sid in row["source_ids"]}
        if row["basis"] == "mapping_selection":
            require(measure in selection_measures and
                    relation == ("less_than" if measure == "unrecorded_gap_width"
                                 else "min_inclusive") and kinds == {"authority_guide"},
                    "invalid mapping selection criterion")
        elif row["basis"] == "dataset_modeling":
            require(measure == "synthetic_roof_extrusion" and relation == "nominal"
                    and kinds == {"authority_guide"}, "invalid synthetic roof geometry")
        else:
            require(row["basis"] in {"documented_typology", "design_guidance"}
                    and measure not in {"synthetic_roof_extrusion", "unrecorded_gap_width"}
                    and kinds <= {"authority_guide", "heritage_reference",
                                  "landscape_assessment", "research_report"},
                    "detail requires a professional typology or design reference")
    service_groups = {"under_2_km", "2_to_10_km", "10_to_20_km", "over_20_km"}
    service_years = {"full_range_grocery": "2012", "liquid_vehicle_fuel": "2016",
                     "pharmacy": "2012", "postal_agent_or_business_centre": "2016",
                     "cash_withdrawal": "2016"}
    for row in data["service_access_samples"]:
        sources(row)
        require(row["country"] in countries and row["region"] and row["population"]
                and row["observed_on"] == "2022" and row["activation"] == "research_only"
                and row["unit"] == "percent_residents"
                and row["service"] in service_years
                and row["change_since"] == service_years[row["service"]]
                and type(row["population_reported_thousands"]) is int
                and row["population_reported_thousands"] > 0,
                "invalid service access scope or edition")
        categories = row["categories"]
        require(set(unique_index(categories, "group")) == service_groups,
                "missing service distance class")
        for c in categories:
            require(set(c) == {"group", "percent", "change_percentage_points"},
                    "invalid service distance category")
            for key, lower in (("percent", 0), ("change_percentage_points", -100)):
                value = c[key]
                require(value is None or (type(value) in (int, float)
                        and math.isfinite(value) and lower <= value <= 100),
                        "invalid reported service statistic")
        values = [c["percent"] for c in categories]
        residual = row["unreconciled_percentage_points"]
        if None in values:
            require(residual is None, "blank cell must not be interpreted as zero")
        else:
            require(type(residual) in (int, float) and math.isfinite(residual)
                    and math.isclose(100 - sum(values), residual, abs_tol=0.00001)
                    and abs(residual) <= 0.21, "service percentage rounding mismatch")
        require("weights" not in row, "access distances are not spawn weights")
    built_land_groups = {"small_house_land", "multi_dwelling_land", "manufacturing_land",
                         "commerce_business_land", "public_administration_service_land",
                         "recreation_facilities_land", "transport_infrastructure_land",
                         "technical_installations_land", "farm_outbuildings_and_other_buildings_land",
                         "quarries_and_mines_land"}
    for row in data["land_use_area_samples"]:
        sources(row)
        require(row["country"] in countries and row["region"] and row["population"]
                and row["observed_on"] and row["activation"] == "research_only"
                and row["measure"] == "built_and_developed_land_use_area"
                and row["unit"] == "hectare" and re.fullmatch(r"[0-9]{2}", row["region_code"]),
                "invalid land-use area scope or unit")
        categories = row["categories"]
        require(set(unique_index(categories, "group")) == built_land_groups and
                all(set(c) == {"group", "value"} and type(c["value"]) is int and c["value"] >= 0
                    for c in categories), "invalid land-use area classes")
        total, residual = row["reported_total"], row["unreconciled_value"]
        require(type(total) is int and total > 0 and type(residual) is int
                and total - sum(c["value"] for c in categories) == residual
                and abs(residual) <= 5, "invalid whole-hectare rounding residual")
        require("weights" not in row, "aggregate land use is not spawn weights")
    for row in data["activity_area_samples"]:
        sources(row)
        require(row["country"] in countries and row["region"] and row["population"]
                and row["observed_on"] and row["activation"] == "research_only"
                and row["area_type"] == "statistical_activity_area"
                and type(row["area_count"]) is int and row["area_count"] > 0
                and type(row["area_hectare"]) is int and row["area_hectare"] > 0,
                "invalid activity-area scale or measure")
        require(all(row[k] is None or (type(row[k]) is int and row[k] >= 0)
                    for k in ("workplace_count", "employee_count")), "invalid activity-area counts")
        require("weights" not in row, "statistical areas are not spawn weights")
    for row in data["activity_area_type_samples"]:
        sources(row)
        require(row["country"] in countries and row["region"] and row["population"]
                and row["observed_on"] and row["activation"] == "research_only"
                and row["unit"] == "statistical_area_count", "invalid activity-area type scope")
        categories = row["categories"]
        require(categories and len(unique_index(categories, "group")) == len(categories)
                and all(set(c) == {"group", "count"} and type(c["count"]) is int
                        and c["count"] >= 0 for c in categories)
                and type(row["reported_total"]) is int and row["reported_total"] > 0
                and sum(c["count"] for c in categories) == row["reported_total"],
                "invalid statistical-area type counts")
        require("weights" not in row, "statistical areas are not spawn weights")
    for row in data["allotment_stock_samples"]:
        sources(row)
        require(row["country"] in countries and row["region"] and row["population"]
                and row["observed_on"] and row["activation"] == "research_only",
                "invalid allotment stock scope or activation")
        fields = ("site_count", "parcel_count", "area_hectare")
        subset = row["permanent_plan_subset"]
        require(set(subset) == set(fields), "invalid permanent-plan subset")
        for group in (row, subset):
            require(all(type(group[k]) is int and group[k] >= 0
                        for k in ("site_count", "parcel_count"))
                    and type(group["area_hectare"]) in (int, float)
                    and math.isfinite(group["area_hectare"])
                    and group["area_hectare"] >= 0,
                    "invalid allotment counts or area")
            require(group["site_count"] <= group["parcel_count"],
                    "more allotment sites than parcels")
        require(all(subset[k] <= row[k] for k in fields),
                "permanent-plan subset exceeds overall stock")
        require("weights" not in row and "weights" not in subset,
                "allotment stock is not spawn weights")
    for row in data["nautical_capacity_samples"]:
        sources(row)
        require(row["country"] in countries and row["region"] and row["population"]
                and row["observed_on"] and row["activation"] == "research_only"
                and row["unit"] == "count", "invalid nautical sample scope or activation")
        groups = {
            "nautical_tourism_facility_count": {
                "water_marina", "land_marina", "anchorage", "berth_facility", "boat_storage"},
            "sea_mooring_capacity_by_vessel_length": {
                "under_6_m", "6_to_8_m", "8_to_10_m", "10_to_12_m",
                "12_to_15_m", "15_to_20_m", "over_20_m"},
        }
        categories = row["categories"]
        require(row["measure"] in groups and categories
                and set(unique_index(categories, "group")) == groups[row["measure"]]
                and all(set(c) == {"group", "count"} and type(c["count"]) is int
                        and c["count"] >= 0 for c in categories)
                and type(row["reported_total"]) is int and row["reported_total"] > 0
                and sum(c["count"] for c in categories) == row["reported_total"],
                "invalid nautical capacity measure or denominator")
        require("weights" not in row, "nautical capacity is not spawn weights")
    for row in data["fishing_fleet_profile_samples"]:
        sources(row)
        require(set(row) == {"id", "country", "region", "population", "profile_stock_year",
                            "profile_stock_total", "chart_observation_year", "basis", "unit",
                            "length_distribution", "gear_distribution", "source_ids",
                            "limitations", "activation"} and
                row["country"] in countries and row["region"] == "national" and row["population"]
                and row["activation"] == "research_only"
                and row["basis"] == "reported_chart_percent" and row["unit"] == "percent_vessels"
                and row["chart_observation_year"] is None
                and type(row["profile_stock_year"]) is int and 1900 <= row["profile_stock_year"] <= 2100
                and type(row["profile_stock_total"]) is int and row["profile_stock_total"] > 0,
                "invalid fishing fleet scope, unit or unknown chart denominator/year")
        length = row["length_distribution"]
        require(set(unique_index(length, "group")) == {"0-11 m", "12-23 m", "24-39 m", ">40 m"},
                "preserve reported fleet length groups")
        for values in (length, row["gear_distribution"]):
            if values is None:
                continue
            require(values and unique_index(values, "group") and
                    all(set(c) == {"group", "percent"} and c["group"] and
                        type(c["percent"]) in (int, float) and math.isfinite(c["percent"]) and
                        0 <= c["percent"] <= 100 for c in values)
                    and abs(sum(c["percent"] for c in values) - 100) <= 0.001,
                    "invalid reported fishing fleet percentages")
    for row in data["inland_waterway_samples"]:
        sources(row)
        require(row["country"] in countries and row["region"] == "national" and
                row["population"] and row["observed_on"] and row["activation"] == "research_only"
                and row["unit"] == "km" and "weights" not in row,
                "invalid inland waterway scope or unit")
        groups = {
            "network_length_by_type": {"navigable_rivers", "navigable_lakes", "canals",
                                       "canalised_river_sections"},
            "exploited_length_by_type": {"navigable_rivers", "navigable_lakes", "canals",
                                         "canalised_river_sections"},
            "network_length_by_class": {"Ia", "Ib", "II", "III", "IV", "Va", "Vb"},
        }
        categories = row["categories"]
        require(row["measure"] in groups and
                set(unique_index(categories, "group")) == groups[row["measure"]] and
                all(set(c) == {"group", "length_km"} and
                    type(c["length_km"]) in (int, float) and math.isfinite(c["length_km"])
                    and c["length_km"] >= 0 for c in categories)
                and positive_number(row["reported_total"])
                and abs(sum(c["length_km"] for c in categories) - row["reported_total"]) <= 0.001,
                "invalid inland waterway length denominator")
    for row in data["inland_vessel_stock_samples"]:
        sources(row)
        require(row["country"] in countries and row["region"] == "national" and
                row["population"] and row["observed_on"] and row["activation"] == "research_only"
                and row["unit"] == "vessel_count" and "weights" not in row
                and row["vessel_class"] in {"tug", "pusher", "barge", "passenger_vessel"},
                "invalid inland vessel stock scope or unit")
        categories = row["categories"]
        require(set(unique_index(categories, "group")) ==
                {"up_to_1949", "1950_1969", "1970_1979", "1980_1989", "1990_1999",
                 "2000_2009", "2010_and_later"} and
                all(set(c) == {"group", "count"} and
                    (c["count"] is None or (type(c["count"]) is int and c["count"] >= 0))
                    for c in categories)
                and type(row["reported_total"]) is int and row["reported_total"] > 0
                and sum(c["count"] for c in categories if c["count"] is not None) ==
                row["reported_total"], "invalid inland vessel stock categories or total")
    for row in data["field_mapping_samples"]:
        sources(row)
        require((("country" in row and "scope" not in row and row["country"] in countries)
                 or ("country" not in row and row.get("scope") == "Europe"))
                and row["activation"] == "research_only"
                and isinstance(row["source_field"], str) and row["source_field"],
                "invalid field mapping scope or activation")
        entries = row["entries"]
        require(entries and all(set(e) == {"code", "meaning"} and
                (type(e["code"]) is int or (isinstance(e["code"], str) and e["code"]))
                and isinstance(e["meaning"], str) and e["meaning"] for e in entries),
                "invalid source code semantics")
        require(len({e["code"] for e in entries}) == len(entries), "duplicate source code")
        require("weights" not in row, "field semantics are not spawn weights")
    crop = data["crop_validation"]
    sources(crop)
    require(crop["metric"] == "class_f1_percent" and crop["activation"] == "research_only",
            "crop validation is not occurrence data")
    codes = [c["code"] for c in crop["classes"]]
    require(len(codes) == len(set(codes)) and set(codes) ==
            {0, 1110, 1120, 1130, 1140, 1150, 1210, 1220, 1310, 1320, 1410, 1420,
             1430, 1440, 2100, 2200, 2310, 2320, 3100, 3200},
            "invalid or missing crop validation codes")
    for row in crop["classes"]:
        require(type(row["code"]) is int and row["label"] and
                all(type(row[k]) in (float, int) and 0 <= row[k] <= 100
                    for k in ("f1_percent_2022", "f1_percent_2023")), "invalid F1 value")
    for row in data["dataset_candidates"]:
        sources(row)
        require(row["status"] == "metadata_only" and row["reuse"] == "reference_only"
                and row["scope"] and row["data_fields"] and row["possible_use"],
                "invalid dataset metadata status")

def validate(catalog, inventory):
    """Check the experimental records, not the truth of their source claims."""
    require(catalog["schema_version"] == 1 and inventory["schema_version"] == 1,
            "unknown experimental schema")
    require(catalog["status"] == "experiment" and catalog["runtime_enabled"] is False,
            "this catalogue must remain isolated from runtime")
    require(inventory["status"] == "research_inventory", "inventory is research only")
    countries = unique_index(inventory["countries"], "country")
    for code, row in countries.items():
        require(re.fullmatch(r"[A-Z]{2}", code), f"invalid country code: {code}")
        require(row["reuse_status"] == "not_cleared", f"{code}: inventory is not licence clearance")
        require(row["package_status"] in {"empty", "alias_reported", "candidate"},
                f"{code}: unknown package status")
        for field in ("reported_records", "reported_vectors"):
            require(type(row[field]) is int and row[field] >= 0, f"{code}: invalid {field}")
        require(row["reported_vectors"] <= row["reported_records"], f"{code}: inconsistent counts")
        if row["package_status"] == "empty":
            require(row["reported_records"] == row["reported_vectors"] == 0,
                    f"{code}: nonzero empty package")
        for field in ("candidate_package", "authority_reference"):
            require(row[field].startswith("https://"), f"{code}: invalid reference URL")

    sources = unique_index(catalog["sources"], "id")
    unique_index(catalog["records"], "id")
    for sid, source in sources.items():
        require(source["url"].startswith("https://"), f"{sid}: missing HTTPS source")
        require(source["reuse"] == "reference_only", f"{sid}: no redistribution clearance")
        require(source["checked_on"] and source["edition_note"], f"{sid}: missing provenance")
    for record in catalog["records"]:
        rid = record["id"]
        require(record["country"] in countries, f"{rid}: unknown country")
        require(record["region"] is None or
                (isinstance(record["region"], str) and re.fullmatch(r"[a-z0-9_]+", record["region"])),
                f"{rid}: invalid region key")
        require(record["evidence"] in EVIDENCE, f"{rid}: invalid evidence level")
        require(record["activation"] == "research_only", f"{rid}: not runtime-approved")
        require(all(record[key] for key in ("context", "feature", "note", "limitations")),
                f"{rid}: incomplete context or limitations")
        ids = record["source_ids"]
        require(ids and len(ids) == len(set(ids)) and all(sid in sources for sid in ids),
                f"{rid}: missing, duplicate or unknown source")
        params = record["parameters"]
        kinds = {sources[sid]["type"] for sid in ids}
        if record["evidence"] == "normative_reference":
            provider_mailbox = (record["feature"] == "roadside_object" and
                                params.get("kind") == "mailbox" and
                                params.get("reference_basis") == "service_provider_guidance" and
                                kinds == {"service_provider_guide"})
            require(kinds <= {"regulation", "authority_guide"} or provider_mailbox,
                    f"{rid}: normative reference needs primary authority sources")
            if record["feature"] == "road_marking":
                require(params["shape"] in {"broken_line", "solid_line"}, f"{rid}: unexpected marking shape")
                if params["shape"] == "broken_line":
                    require(all(positive_number(params[key]) for key in ("dash_m", "gap_m")),
                            f"{rid}: dash/gap must be positive metre values")
                else:
                    require("dash_m" not in params and "gap_m" not in params,
                            f"{rid}: continuous line must not have a dash/gap")
                width_keys = {"width_options_m", "width_min_m", "width_basis"} & set(params)
                require(len(width_keys) == 1, f"{rid}: exactly one width basis needed")
                if "width_options_m" in params:
                    widths = params["width_options_m"]
                    require(isinstance(widths, list) and widths and
                            all(positive_number(v) for v in widths) and
                            len(widths) == len(set(widths)), f"{rid}: invalid width options")
                elif "width_min_m" in params:
                    require(positive_number(params["width_min_m"]), f"{rid}: invalid minimum width")
                else:
                    require(params["width_basis"] == "not_extracted",
                            f"{rid}: unknown width must be explicit")
                require(params["colour"] and params["code"] and params["role"],
                        f"{rid}: incomplete marking parameters")
            elif record["feature"] == "delineator":
                require(all(params.get(key) for key in ("code", "body_colour", "panel_colour",
                            "reflector_shape", "reflector_colour")) and
                        params.get("side") in {"left", "right"},
                        f"{rid}: incomplete delineator description")
            elif record["feature"] == "warning_sign":
                require(params.get("shape") in {"triangle", "diamond"} and
                        all(params.get(key) for key in ("code", "background", "symbol_colour")),
                        f"{rid}: incomplete warning sign")
            elif record["feature"] == "street_furniture":
                scalar_fields = {"nominal_spacing_m", "wall_thickness_min_m",
                                 "nominal_opening_height_m", "height_m"}
                range_fields = {"spacing_range_m", "seat_height_range_m",
                                "recommended_seat_height_range_m", "opening_height_range_m",
                                "tap_height_range_m"}
                list_fields = {"traits", "materials", "finishes"}
                require(params.get("kind") and set(params) <=
                        {"kind", "tile_size_m"} | scalar_fields | range_fields | list_fields,
                        f"{rid}: unexpected furniture parameter")
                for key in scalar_fields & set(params):
                    require(positive_number(params[key]), f"{rid}: invalid {key}")
                for key in (range_fields | {"tile_size_m"}) & set(params):
                    v = params[key]
                    require(isinstance(v, list) and len(v) == 2 and
                            all(positive_number(x) for x in v) and
                            (key == "tile_size_m" or v[0] <= v[1]), f"{rid}: invalid {key}")
                for key in list_fields & set(params):
                    require(isinstance(params[key], list) and params[key] and
                            all(isinstance(v, str) and v for v in params[key]),
                            f"{rid}: invalid {key}")
                if "recommended_seat_height_range_m" in params:
                    low, high = params["seat_height_range_m"]
                    recommended = params["recommended_seat_height_range_m"]
                    require(low <= recommended[0] <= recommended[1] <= high,
                            f"{rid}: recommendation outside reference range")
            elif record["feature"] in {"road_geometry", "roadside_object"}:
                # Geometry is scoped reference data, not a road-generation policy.
                scalar_fields, range_fields, list_fields = {
                    "road_geometry": (
                        {"road_width_m", "carriageway_width_m", "carriageway_width_min_m",
                         "carriageway_width_max_m", "pavement_width_m", "lane_width_m",
                         "hard_strip_width_each_m", "verge_width_each_m", "crossfall_percent",
                         "curve_crossfall_max_percent", "passing_spacing_nominal_m",
                         "passing_spacing_max_m", "passing_width_m", "passing_length_m",
                         "passing_transition_each_m", "widened_length_m",
                         "width_transition_length_m", "traffic_max_exclusive_vehicles_day"},
                        {"road_width_range_m", "carriageway_width_range_m",
                         "ditch_depth_range_m", "crossfall_range_percent",
                         "verge_width_each_range_m", "central_lane_width_range_m",
                         "side_strip_width_each_range_m"}, {"traits"}),
                    "roadside_object": (
                        {"height_m", "diameter_m", "diameter_min_m", "reflector_height_m",
                         "reflector_bottom_height_m", "spacing_nominal_m", "spacing_max_m",
                         "curve_spacing_max_m", "offset_max_m", "visible_min_each_side",
                         "body_width_min_m", "body_depth_min_m", "body_height_min_m",
                         "interior_length_min_m", "interior_length_recommended_m",
                         "interior_width_min_m", "interior_width_recommended_m",
                         "interior_height_min_m", "platform_length_m", "boarding_kerb_height_m",
                         "flag_to_shelter_nominal_m", "pole_kerb_clearance_m",
                         "boarding_area_length_m", "boarding_area_width_m"},
                        {"reflector_position_height_range_m", "lean_outward_range_deg",
                         "opening_height_range_m", "top_height_range_m", "band_height_range_m",
                         "pole_height_range_m", "hardstanding_length_range_m"},
                        {"traits", "materials", "body_colour_options", "reflector_colour_options"})
                }[record["feature"]]
                date_fields = {"installation_by_mm_dd", "removal_by_mm_dd"} if (
                    record["feature"] == "roadside_object") else set()
                require(params.get("kind") and params.get("reference_basis") in
                        {"historical_guidance", "design_guidance", "maintenance_spec",
                         "documented_case", "funding_criterion", "regulation",
                         "service_provider_guidance"} and
                        (params["reference_basis"] != "service_provider_guidance" or provider_mailbox)
                        and set(params) <= {"kind", "reference_basis"} | scalar_fields |
                        range_fields | list_fields | date_fields and len(params) > 2,
                        f"{rid}: unexpected rural reference parameter")
                for key in scalar_fields & set(params):
                    require(positive_number(params[key]), f"{rid}: invalid {key}")
                for key in range_fields & set(params):
                    v = params[key]
                    require(isinstance(v, list) and len(v) == 2 and
                            all(positive_number(x) for x in v) and v[0] <= v[1],
                            f"{rid}: invalid {key}")
                for key in list_fields & set(params):
                    require(isinstance(params[key], list) and params[key] and
                            all(isinstance(v, str) and v for v in params[key]),
                            f"{rid}: invalid {key}")
                for key in date_fields & set(params):
                    require(isinstance(params[key], str) and
                            re.fullmatch(r"(0[1-9]|1[0-2])-(0[1-9]|[12][0-9]|3[01])", params[key]),
                            f"{rid}: invalid seasonal date")
                if params["kind"] == "bus_shelter":
                    for dimension in ("length", "width"):
                        minimum = f"interior_{dimension}_min_m"
                        preferred = f"interior_{dimension}_recommended_m"
                        if preferred in params:
                            require(minimum in params and params[minimum] <= params[preferred],
                                    f"{rid}: shelter recommendation below minimum")
                if {"passing_length_m", "widened_length_m", "passing_transition_each_m"} <= set(params):
                    require(math.isclose(params["passing_length_m"],
                            params["widened_length_m"] + 2 * params["passing_transition_each_m"]),
                            f"{rid}: inconsistent passing bay geometry")
            else:
                require(record["feature"] == "direction_sign" and params["background"],
                        f"{rid}: unexpected normative feature")
        else:
            require(set(params) == {"candidate_traits"} and
                    isinstance(params["candidate_traits"], list) and params["candidate_traits"] and
                    all(isinstance(v, str) and v for v in params["candidate_traits"]),
                    f"{rid}: observations must be categorical; no invented numeric weights")
            if record["evidence"] == "documented_character":
                require(kinds & {"landscape_assessment", "heritage_reference", "research_report"}
                        or (record["feature"] in {"road_surface", "building", "shopfront", "commercial_building",
                                                   "service_context", "rail_station", "rail_crossing",
                                                   "industrial_site", "parking_area", "residential_fringe",
                                                   "road_edge", "access_crossing", "playground", "sports_facility",
                                                   "cemetery", "allotment", "utility_cabinet", "waste_collection",
                                                   "marina", "waterfront", "bathing_place", "campground",
                                                   "trail", "outdoor_facility", "rest_area", "canal",
                                                   "waterway_structure", "ferry_crossing", "fishing_harbour",
                                                   "coastal_building", "building_detail", "plot_boundary"}
                            and kinds == {"authority_guide"})
                        or (record["feature"] in {"trail", "outdoor_facility"}
                            and kinds == {"service_provider_guide"}),
                        f"{rid}: missing professional character or technical reference")
            else:
                require(kinds & {"community_guide", "forum"}, f"{rid}: missing community source")


def lookup(catalog, inventory, country, region=None, feature=None, evidence=None):
    """Return research records; country-wide leads plus exact requested region.

    With no region, list all regional records for inspection. This is not a
    coordinate resolver, a precedence policy or a place-generation decision.
    """
    country = country.upper()
    entries = [r for r in catalog["records"] if r["country"] == country
               and (region is None or r["region"] in (None, region))
               and (feature is None or r["feature"] == feature)
               and (evidence is None or r["evidence"] == evidence)]
    source_ids = {sid for entry in entries for sid in entry["source_ids"]}
    return {
        "status": "research_only", "runtime_enabled": False,
        "country": country, "region": region,
        "scope_note": ("All recorded regions listed for research; not applicable everywhere."
                       if region is None else "Exact region label plus country-wide research leads; not a geography match."),
        "road_sign_source_lead": next((row for row in inventory["countries"]
                                       if row["country"] == country), None),
        "records": sorted(entries, key=lambda r: r["id"]),
        "sources": sorted((s for s in catalog["sources"] if s["id"] in source_ids),
                          key=lambda s: s["id"]),
    }


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    sub = parser.add_subparsers(dest="command", required=True)
    sub.add_parser("validate", help="check the four local JSON files")
    landscapes = sub.add_parser("landscapes", help="list indexed area identifiers, not a spatial query")
    landscapes.add_argument("--country", required=True, help="two-character country code")
    samples = sub.add_parser("samples", help="list scoped statistical samples and dataset leads")
    samples.add_argument("--country", help="filter distributions and country-specific leads")
    query = sub.add_parser("lookup", help="list scoped research records as JSON")
    query.add_argument("--country", required=True, help="two-character research inventory code")
    query.add_argument("--region", help="exact region key from a record (optional)")
    query.add_argument("--feature", help="record feature, e.g. road_marking or utility_pole")
    query.add_argument("--evidence", choices=sorted(EVIDENCE))
    args = parser.parse_args()
    try:
        catalog, inventory = read_catalog()
        index = read_landscape_index()
        data = read_data_samples(catalog, inventory)
        if args.command == "validate":
            counts = {key: sum(r["evidence"] == key for r in catalog["records"])
                      for key in sorted(EVIDENCE)}
            print(json.dumps({"countries": len(inventory["countries"]),
                              "sources": len(catalog["sources"]),
                              "records": len(catalog["records"]),
                              "evidence_counts": counts,
                              "indexed_landscape_areas": sum(len(c["entries"]) for c in index["collections"]),
                              "measured_distributions": len(data["distributions"]),
                              "road_length_samples": len(data["road_length_samples"]),
                              "building_stock_samples": len(data["building_stock_samples"]),
                              "building_detail_samples": len(data["building_detail_samples"]),
                              "field_mapping_samples": len(data["field_mapping_samples"]),
                              "service_access_samples": len(data["service_access_samples"]),
                              "land_use_area_samples": len(data["land_use_area_samples"]),
                              "activity_area_samples": len(data["activity_area_samples"]),
                              "activity_area_type_samples": len(data["activity_area_type_samples"]),
                              "allotment_stock_samples": len(data["allotment_stock_samples"]),
                              "nautical_capacity_samples": len(data["nautical_capacity_samples"]),
                              "fishing_fleet_profile_samples": len(data["fishing_fleet_profile_samples"]),
                              "inland_waterway_samples": len(data["inland_waterway_samples"]),
                              "inland_vessel_stock_samples": len(data["inland_vessel_stock_samples"]),
                              "crop_validation_classes": len(data["crop_validation"]["classes"]),
                              "dataset_metadata_candidates": len(data["dataset_candidates"]),
                              "record_countries": len({r["country"] for r in catalog["records"]}),
                              "runtime_enabled": False}, indent=2))
        elif args.command == "samples":
            if args.country:
                require(re.fullmatch(r"[A-Za-z]{2}", args.country), "expected two-letter country code")
                country = args.country.upper()
                data = dict(data, distributions=[r for r in data["distributions"]
                                                  if r["country"] == country],
                            road_length_samples=[r for r in data["road_length_samples"]
                                                 if r["country"] == country],
                            building_stock_samples=[r for r in data["building_stock_samples"]
                                                    if r["country"] == country],
                            building_detail_samples=[r for r in data["building_detail_samples"]
                                                     if r["country"] == country],
                            field_mapping_samples=[r for r in data["field_mapping_samples"]
                                                   if r.get("country") == country],
                            land_use_area_samples=[r for r in data["land_use_area_samples"]
                                                   if r["country"] == country],
                            activity_area_samples=[r for r in data["activity_area_samples"]
                                                   if r["country"] == country],
                            activity_area_type_samples=[r for r in data["activity_area_type_samples"]
                                                        if r["country"] == country],
                            allotment_stock_samples=[r for r in data["allotment_stock_samples"]
                                                     if r["country"] == country],
                            nautical_capacity_samples=[r for r in data["nautical_capacity_samples"]
                                                       if r["country"] == country],
                            fishing_fleet_profile_samples=[r for r in data["fishing_fleet_profile_samples"]
                                                           if r["country"] == country],
                            inland_waterway_samples=[r for r in data["inland_waterway_samples"]
                                                    if r["country"] == country],
                            inland_vessel_stock_samples=[r for r in data["inland_vessel_stock_samples"]
                                                        if r["country"] == country],
                            service_access_samples=[r for r in data["service_access_samples"]
                                                    if r["country"] == country],
                            dataset_candidates=[r for r in data["dataset_candidates"]
                                                if r["scope"] == country],
                            crop_validation=None)
            ids = {sid for row in data["distributions"] + data["road_length_samples"] +
                   data["dataset_candidates"] + data["building_stock_samples"] +
                   data["building_detail_samples"] +
                   data["field_mapping_samples"] + data["service_access_samples"] +
                   data["land_use_area_samples"] + data["activity_area_samples"] +
                   data["activity_area_type_samples"] + data["allotment_stock_samples"] +
                   data["nautical_capacity_samples"] + data["fishing_fleet_profile_samples"] +
                   data["inland_waterway_samples"] + data["inland_vessel_stock_samples"]
                   for sid in row["source_ids"]}
            if data["crop_validation"]:
                ids.update(data["crop_validation"]["source_ids"])
            print(json.dumps(dict(data, sources=[r for r in catalog["sources"]
                                                  if r["id"] in ids]), indent=2, ensure_ascii=False))
        elif args.command == "landscapes":
            require(re.fullmatch(r"[A-Za-z]{2}", args.country), "expected two-letter country code")
            print(json.dumps({"status": index["status"], "runtime_enabled": False,
                              "scope_note": index["scope_note"],
                              "collections": [c for c in index["collections"]
                                              if c["country"] == args.country.upper()],
                              "additional_collections": [c for c in index["additional_collections"]
                                                         if c["country"] == args.country.upper()]},
                             indent=2, ensure_ascii=False))
        else:
            require(re.fullmatch(r"[A-Za-z]{2}", args.country), "expected two-letter country code")
            print(json.dumps(lookup(catalog, inventory, args.country, args.region,
                                    args.feature, args.evidence), indent=2, ensure_ascii=False))
    except (OSError, ValueError, KeyError, TypeError) as error:
        print(f"Invalid research catalogue or query: {error}", file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())

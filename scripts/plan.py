"""Check source, plan, coverage and blank evidence forms without a simulator."""
import csv
import re
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
PLAN = ROOT / "verification"


def read_csv(name):
    with (PLAN / name).open(encoding="utf-8-sig", newline="") as handle:
        rows = list(csv.DictReader(handle))
    if not rows or any(None in row or None in row.values() for row in rows):
        raise ValueError("Empty or malformed " + name)
    return rows


def require(condition, message):
    if not condition:
        raise ValueError(message)


def unique(values, name):
    items = list(values)
    require(len(items) == len(set(items)) and all(items), "Duplicate or empty " + name)
    return set(items)


def document(name, prefix):
    text = (ROOT / "docs" / (name + ".md")).read_text(encoding="utf-8")
    ids = re.findall(r"^\| (" + prefix + r"-\d{3}) \|", text, re.M)
    require(ids, "Missing plan rows in " + name)
    return unique(ids, name)


def check_form(name, keys, expected):
    rows = read_csv("templates/" + name + ".csv")
    actual = unique((tuple(row[k] for k in keys) for row in rows), name)
    require(actual == expected, "Mismatched template " + name)
    for row in rows:
        require(all(not v for k, v in row.items() if k not in keys),
                "Keep tracked templates blank. Copy them before entering results.")


def validate():
    rows = read_csv("traceability.csv")
    names = unique((row["test"] for row in rows), "test")
    test_ids = unique((row["test_id"] for row in rows), "test ID")
    require(test_ids == document("test_plan", "TC"), "Test plan ID mismatch")
    test_doc = (ROOT / "docs/test_plan.md").read_text(encoding="utf-8")
    for row in rows:
        require("| {} | `{}` |".format(row["test_id"], row["test"]) in test_doc,
                "Test name mismatch for " + row["test_id"])
        require(row["profile"] in ("both", "xrun"), "Invalid profile")
        require(row["requirements"].split() and row["coverage"].split(),
                "Missing links for " + row["test_id"])
        for key in ("requirements", "coverage"):
            unique(row[key].split(), row["test_id"] + " " + key)
    for field, prefix, doc in (("requirements", "REQ", "requirements"),
                               ("coverage", "COV", "coverage_plan")):
        ids = document(doc, prefix)
        links = {item for row in rows for item in row[field].split()}
        require(ids == links, "Orphan or undefined {} IDs {}".format(field, ids ^ links))
        check_form(field + "_results", ["id"], {(k,) for k in ids})
    check_form("test_results", ["test_id", "test"],
               {(row["test_id"], row["test"]) for row in rows})

    package = (ROOT / "tb/daq_pkg.sv").read_text(encoding="utf-8")
    tests = "\n".join((ROOT / "tb" / path).read_text(encoding="utf-8")
                      for path in re.findall(r'`include "(tests/[^"]+)"', package))
    found = re.findall(r"(?:class\s+|`DAQ_SCENARIO_TEST\()(daq_\w+_test)\b", tests)
    registered = unique(found, "factory class") - {"daq_base_test"}
    require(names == registered, "Unplanned or missing test {}".format(names ^ registered))
    for line in (ROOT / "filelist.f").read_text().splitlines():
        require((ROOT / line.replace("+incdir+", "")).exists(), "Missing source " + line)
    return rows

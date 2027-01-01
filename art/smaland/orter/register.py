"""Generate one short page per place. Run from any working directory."""

from pathlib import Path
import sys, unicodedata

folder = Path(__file__).resolve().parent
base = folder.parent
revision = "87ccd84f11eb88ff4185aaa41b6fb336c2dda58f"
world = f"https://github.com/AxelTidehorn/open-walking-sim/blob/{revision}/game/world/"


def slug(s):
    return (
        unicodedata.normalize("NFKD", s.lower())
        .encode("ascii", "ignore")
        .decode()
        .replace(" ", "-")
    )


def search(query):
    """Only print matching names, without loading assets or generating pages."""
    query = slug(query)
    matches = {}
    for line in (folder / "kallor.tsv").read_text(encoding="utf-8").splitlines():
        town, ref, label = line.split("\t")
        if query in slug(town + " " + label + " " + ref):
            key = (town, "kod" if ref.endswith(".gd") else "GLB")
            matches.setdefault(key, []).append(label)
    for (town, kind), names in matches.items():
        print(f"{town} [{kind}] " + " · ".join(names))
    if not matches:
        print("Ingen registerträff. Kontrollera även närliggande orter och nyare kod.")


def generate():
    pages = {}
    files = set()
    for line in (folder / "kallor.tsv").read_text(encoding="utf-8").splitlines():
        town, ref, label = line.split("\t")
        if ref.endswith(".gd"):
            mode = "Spelkod"
            links = f"[{ref}]({world}{ref})"
        else:
            mode = "GLB"
            directory, names = ref.split("/")
            paths = [directory + "/" + name + ".glb" for name in names.split()]
            files.update(paths)
            links = ", ".join(f"[{Path(p).stem}](../{p})" for p in paths)
        pages.setdefault(town, []).append((mode, label, links))
    actual = {
        p.relative_to(base).as_posix()
        for p in base.rglob("*.glb")
        if "ref" not in p.parts
    }
    # Standalone vehicle, no building. The station scene is indexed separately.
    actual.discard("virserum/Railbus.glb")
    if files != actual:
        raise SystemExit(
            f"Saknas i registret: {sorted(actual-files)}. Saknas i repot: {sorted(files-actual)}"
        )
    index = [
        "# Byggnader och landmärken per ort",
        "",
        "Öppna en ort före nybygge. Sök även på närliggande orter och stadsdelar. Exempelvis ligger Sandagymnasiet under Huskvarna.",
        "",
        "Ortsfilerna skiljer fristående GLB-filer från namngivna modeller i spelkoden. En byggnad kan finnas i båda. Kartans generiska hus, fordon och interiörer ingår inte. Antalen nedan avser registerrader, inte unika byggnader.",
        "",
        "Ortsfil | GLB | Spelkod",
        "---|---:|---:",
    ]
    outputs = {}
    for town, rows in pages.items():
        path = folder / (slug(town) + ".md")
        if path in outputs:
            raise ValueError(town)
        n = sum(m == "GLB" for m, _, _ in rows)
        index.append(f"[{town}](orter/{path.name}) | {n} | {len(rows)-n}")
        body = [f"# {town} · [alla orter](../ORTER.md)", ""]
        for mode in ["GLB", "Spelkod"]:
            items = [f"- {label} · {links}" for m, label, links in rows if m == mode]
            if items:
                body.extend(["## " + mode, *items, ""])
        outputs[path] = "\n".join(body)
    index += [
        "",
        "## Snabbsökning",
        "",
        "Från repots rot söker `python art/smaland/orter/register.py jonkoping` på ort, byggnad och filnamn. Sök exempelvis på `hovratt` för bara de raderna. Å, ä och ö fungerar även som a, a och o. Åsens by ligger under Haurida.",
        "",
        f"Spelkoden är inventerad på [main {revision[:7]}](https://github.com/AxelTidehorn/open-walking-sim/tree/{revision}/game/world). Uppdatera [kallor.tsv](orter/kallor.tsv) vid nya modeller. Ange ort, källa och motiv med tabbar emellan. Kör `python art/smaland/orter/register.py` för att bygga om registret. Med `--check` kontrolleras filerna utan ändringar. Nya kodmodeller behöver registreras manuellt.",
        "",
    ]
    outputs[base / "ORTER.md"] = "\n".join(index)
    for path, body in outputs.items():
        if "--check" in sys.argv:
            if not path.exists() or path.read_text(encoding="utf-8") != body:
                raise SystemExit("Uppdatera " + path.name)
        else:
            path.write_text(body, encoding="utf-8")
    print(len(pages), "orter,", len(files), "GLB-filer")


if __name__ == "__main__":
    if len(sys.argv) > 1 and sys.argv[1] != "--check":
        search(" ".join(sys.argv[1:]))
    else:
        generate()

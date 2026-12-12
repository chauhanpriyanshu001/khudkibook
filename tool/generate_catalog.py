import re
import sys
import urllib.request
from html.parser import HTMLParser
from pathlib import Path

BASE = "https://gtu.ac.in/syllabus/{page}.aspx?tp={tp}"
HEADERS = {"User-Agent": "Mozilla/5.0 (compatible; KhudkibookCatalogGenerator/1.0)"}
PROGRAMS = ("BE", "DI", "ME")


class GridParser(HTMLParser):
    def __init__(self):
        super().__init__()
        self.depth = 0
        self.in_cell = False
        self.buffer = []
        self.rows = []
        self.row = []

    def handle_starttag(self, tag, attrs):
        if tag == "table":
            self.depth += 1
        elif tag == "tr" and self.depth == 1:
            self.row = []
        elif tag == "td" and self.depth == 1:
            self.in_cell = True
            self.buffer = []

    def handle_endtag(self, tag):
        if tag == "td" and self.in_cell:
            self.row.append("".join(self.buffer))
            self.in_cell = False
        elif tag == "tr" and self.depth == 1 and self.row:
            self.rows.append(self.row)
            self.row = []
        elif tag == "table":
            self.depth -= 1

    def handle_data(self, data):
        if self.in_cell:
            self.buffer.append(data)


def fetch(page, tp):
    url = BASE.format(page=page, tp=tp)
    request = urllib.request.Request(url, headers=HEADERS)
    with urllib.request.urlopen(request, timeout=30) as response:
        html = response.read().decode("utf-8", errors="replace")
    parser = GridParser()
    parser.feed(html)
    return parser.rows


def clean(value):
    return re.sub(r"\s+", " ", value.replace("\xa0", " ")).strip()


def valid_code(code, length):
    return len(code) == length and bool(re.fullmatch(r"[0-9A-Z]+", code))


def build_map(page, tp, length, code_index, name_index):
    result = {}
    for row in fetch(page, tp):
        if len(row) <= name_index:
            continue
        code = clean(row[code_index]).upper()
        name = clean(row[name_index])
        if not valid_code(code, length) or not name or code in {"NA", "NB", "NC"}:
            continue
        if code not in result or len(name) > len(result[code]):
            result[code] = name
    return dict(sorted(result.items()))


def dart_string(value):
    return "'" + value.replace("\\", "\\\\").replace("'", "\\'") + "'"


def dart_map(name, values):
    lines = [f"const Map<String, String> {name} = <String, String>{{"]
    lines.extend(f"  {dart_string(code)}: {dart_string(label)}," for code, label in values.items())
    lines.append("};")
    return "\n".join(lines)


def main():
    data = {}
    for program in PROGRAMS:
        data[f"{program}_institutes"] = build_map(
            "Institute", program, 3, 3, 4
        )
        data[f"{program}_branches"] = build_map(
            "Branch", program, 2, 1, 2
        )
        print(
            f"{program}: {len(data[f'{program}_institutes'])} institutes, "
            f"{len(data[f'{program}_branches'])} branches",
            file=sys.stderr,
        )

    output = [
        dart_map("kBeInstitutes", data["BE_institutes"]),
        dart_map("kDiInstitutes", data["DI_institutes"]),
        dart_map("kMeInstitutes", data["ME_institutes"]),
        dart_map("kBeBranches", data["BE_branches"]),
        dart_map("kDiBranches", data["DI_branches"]),
        dart_map("kMeBranches", data["ME_branches"]),
    ]
    target = Path(__file__).resolve().parent.parent / "lib/utils/gtu_catalog_data.dart"
    target.write_text("\n\n".join(output) + "\n", encoding="utf-8")
    print(f"Wrote {target}", file=sys.stderr)


if __name__ == "__main__":
    main()

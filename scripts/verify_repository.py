"""Check shared repository contracts without external services."""
from __future__ import annotations

import json
import re
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]


def read_json(path: Path):
    return json.loads(path.read_text(encoding="utf-8-sig"))


def main() -> None:
    errors: list[str] = []
    shared = ROOT / "shared"
    json_files = sorted(shared.rglob("*.json"))
    for path in json_files:
        try:
            read_json(path)
        except (OSError, ValueError) as exc:
            errors.append(f"{path.relative_to(ROOT)}: {exc}")

    classes = read_json(shared / "constants/plant-classes.json")["classes"]
    identifiers = {value["plant_identifier"] for value in classes.values()}
    if len(identifiers) != len(classes):
        errors.append("Duplicate plant identifiers in the shared registry")
    mapping = read_json(ROOT / "ai-service/artifacts/models/class_mapping.json")
    aliases = {"Aloe_Vera": "Aloevera"}
    for index, name in mapping.items():
        if aliases.get(name, name) not in identifiers:
            errors.append(f"Model class {index} has no shared plant identifier")
    if len(mapping) != len(classes):
        errors.append("Model mapping and shared registry have different sizes")

    languages = {
        item["code"] for item in read_json(shared / "constants/supported-languages.json")["languages"]
    }
    backend = (ROOT / "backend/src/main/java/com/dravya/setu/common/LanguageService.java").read_text(encoding="utf-8-sig")
    knowledge = (ROOT / "knowledge-service/app/language/config.py").read_text(encoding="utf-8-sig")
    backend_codes = set(re.findall(r'Map\.of\("code",\s*"([a-z]+)"', backend))
    knowledge_codes = set(re.findall(r'^\s*"([a-z]{2})":', knowledge, re.MULTILINE))
    if languages != backend_codes or languages != knowledge_codes:
        errors.append("Shared, backend and knowledge language codes differ")

    migrations = ROOT / "backend/src/main/resources/db/migration"
    versions: dict[int, str] = {}
    for path in sorted(migrations.glob("V*__*.sql")):
        match = re.match(r"V(\d+)__", path.name)
        if match:
            version = int(match.group(1))
            if version in versions:
                errors.append(f"Duplicate Flyway version: {path.name} and {versions[version]}")
            versions[version] = path.name
    if not versions:
        errors.append("No Flyway migrations found")

    ai_schema = read_json(shared / "contracts/ai-response.schema.json")
    heatmaps = ai_schema["properties"]["explanation"]["properties"]["heatmaps"]["items"]
    if not {"image_index", "image_data", "media_type"} <= set(heatmaps["required"]):
        errors.append("AI heatmap schema is missing required fields")

    if errors:
        raise SystemExit("\n".join(errors))
    print(f"Validated {len(json_files)} shared JSON files, {len(classes)} plants, "
          f"{len(languages)} languages and {len(versions)} migrations.")


if __name__ == "__main__":
    main()

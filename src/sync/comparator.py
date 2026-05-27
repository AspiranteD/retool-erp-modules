"""
Comparator: deployed platform state vs local development files.

Compares an inventory (JSON export from the deployed platform)
against local SQL/JS files and their name mappings to produce
a synchronization report showing:
  - Synchronized: exist in both places
  - Only in platform: deployed but no local file (may be intentional)
  - Only in local: developed but not yet deployed (ACTION NEEDED)
  - Unmapped: local files not in the mapping table

The inventory JSON is treated as the source of truth for what's deployed.
"""
import json
import logging
from collections import defaultdict
from datetime import datetime
from pathlib import Path
from typing import Any, Dict, List, Optional, Set, Tuple

logger = logging.getLogger(__name__)


class SyncReport:
    """Structured sync comparison report."""

    def __init__(self):
        self.queries = {
            "in_platform": [],
            "in_local": [],
            "synchronized": [],
            "only_platform": [],
            "only_local": [],
            "unmapped": [],
        }
        self.scripts = {
            "in_platform": [],
            "in_local": [],
            "synchronized": [],
            "only_platform": [],
            "only_local": [],
            "unmapped": [],
        }
        self.ui_components: Dict[str, Dict] = {}
        self.ui_by_screen: Dict[str, Dict[str, List[str]]] = {}
        self.generated_at: str = datetime.now().isoformat()

    @property
    def has_pending(self) -> bool:
        return bool(self.queries["only_local"] or self.scripts["only_local"])

    def summary(self) -> Dict[str, Any]:
        return {
            "queries": {
                "platform": len(self.queries["in_platform"]),
                "local": len(self.queries["in_local"]),
                "synchronized": len(self.queries["synchronized"]),
                "only_platform": len(self.queries["only_platform"]),
                "only_local": len(self.queries["only_local"]),
            },
            "scripts": {
                "platform": len(self.scripts["in_platform"]),
                "local": len(self.scripts["in_local"]),
                "synchronized": len(self.scripts["synchronized"]),
                "only_platform": len(self.scripts["only_platform"]),
                "only_local": len(self.scripts["only_local"]),
            },
            "ui_components": len(self.ui_components),
            "has_pending": self.has_pending,
        }


def load_inventory(inventory_path: Path) -> Dict[str, Any]:
    """Load platform inventory JSON."""
    with open(inventory_path, "r", encoding="utf-8") as f:
        return json.load(f)


def scan_local_files(
    base_path: Path,
    queries_dir: str = "queries",
    scripts_dir: str = "scripts",
) -> Tuple[Dict[str, Path], Dict[str, Path]]:
    """Scan local directory for .sql and .js files."""
    local_queries = {}
    local_scripts = {}

    q_path = base_path / queries_dir
    if q_path.exists():
        for f in q_path.rglob("*.sql"):
            local_queries[f.stem] = f

    s_path = base_path / scripts_dir
    if s_path.exists():
        for f in s_path.rglob("*.js"):
            local_scripts[f.stem] = f

    return local_queries, local_scripts


def compare(
    inventory: Dict[str, Any],
    local_queries: Dict[str, Path],
    local_scripts: Dict[str, Path],
    query_mappings: Optional[Dict[str, str]] = None,
    script_mappings: Optional[Dict[str, str]] = None,
) -> SyncReport:
    """
    Compare platform inventory against local files.

    Args:
        inventory: Platform export with 'queries', 'scripts', 'ui_components' keys
        local_queries: {stem: path} of local .sql files
        local_scripts: {stem: path} of local .js files
        query_mappings: {local_path: platform_name} mappings
        script_mappings: {local_path: platform_name} mappings
    """
    report = SyncReport()

    platform_q = set(inventory.get("queries", {}).keys())
    platform_s = set(inventory.get("scripts", {}).keys())
    local_q = set(local_queries.keys())
    local_s = set(local_scripts.keys())

    mapped_q_names = set((query_mappings or {}).values())
    mapped_s_names = set((script_mappings or {}).values())

    # Queries
    report.queries["in_platform"] = sorted(platform_q)
    report.queries["in_local"] = sorted(local_q)
    report.queries["synchronized"] = sorted(platform_q & local_q)
    report.queries["only_platform"] = sorted(platform_q - local_q)
    report.queries["only_local"] = sorted(local_q - platform_q)
    report.queries["unmapped"] = sorted(local_q - mapped_q_names)

    # Scripts
    report.scripts["in_platform"] = sorted(platform_s)
    report.scripts["in_local"] = sorted(local_s)
    report.scripts["synchronized"] = sorted(platform_s & local_s)
    report.scripts["only_platform"] = sorted(platform_s - local_s)
    report.scripts["only_local"] = sorted(local_s - platform_s)
    report.scripts["unmapped"] = sorted(local_s - mapped_s_names)

    # UI components grouped by screen
    report.ui_components = inventory.get("ui_components", {})
    ui_by_screen: Dict[str, Dict[str, List[str]]] = defaultdict(lambda: defaultdict(list))
    for comp_id, comp in report.ui_components.items():
        screen = comp.get("screen") or comp.get("folder") or "unassigned"
        subtype = comp.get("subtype", "Unknown")
        ui_by_screen[screen][subtype].append(comp_id)
    report.ui_by_screen = {k: dict(v) for k, v in ui_by_screen.items()}

    return report


def generate_markdown_report(report: SyncReport, inventory: Dict[str, Any]) -> str:
    """Generate a Markdown comparison report."""
    lines = [
        "# Sync Comparison: Platform vs Local\n",
        f"*Generated: {report.generated_at}*\n",
        "## Summary\n",
        "| Type | Platform | Local | Synced | Only Platform | Only Local |",
        "|------|----------|-------|--------|---------------|------------|",
    ]

    q = report.queries
    sync_q = len(q["synchronized"])
    total_q = len(q["in_platform"])
    pct_q = (sync_q / total_q * 100) if total_q else 0
    lines.append(
        f"| **SQL Queries** | {total_q} | {len(q['in_local'])} | "
        f"{sync_q} ({pct_q:.0f}%) | {len(q['only_platform'])} | {len(q['only_local'])} |"
    )

    s = report.scripts
    sync_s = len(s["synchronized"])
    total_s = len(s["in_platform"])
    pct_s = (sync_s / total_s * 100) if total_s else 0
    lines.append(
        f"| **JS Scripts** | {total_s} | {len(s['in_local'])} | "
        f"{sync_s} ({pct_s:.0f}%) | {len(s['only_platform'])} | {len(s['only_local'])} |"
    )

    lines.append(f"| **UI Components** | {len(report.ui_components)} | - | - | - | - |")
    lines.append("")

    # Detail sections
    for section_name, data, sync_key in [
        ("SQL Queries", q, "synchronized"),
        ("JS Scripts", s, "synchronized"),
    ]:
        lines.append(f"## {section_name}\n")

        if data[sync_key]:
            lines.append(f"### Synchronized ({len(data[sync_key])})\n")
            for item in data[sync_key]:
                info = inventory.get("queries" if "SQL" in section_name else "scripts", {}).get(item, {})
                folder = info.get("folder", "?")
                lines.append(f"- `{item}` (folder: `{folder}`)")
            lines.append("")

        if data["only_platform"]:
            lines.append(f"### Only in Platform ({len(data['only_platform'])})\n")
            for item in data["only_platform"]:
                lines.append(f"- `{item}`")
            lines.append("")

        if data["only_local"]:
            lines.append(f"### Only in Local ({len(data['only_local'])})\n")
            lines.append("**ACTION NEEDED**: These need to be deployed:\n")
            for item in data["only_local"]:
                lines.append(f"- [ ] `{item}`")
            lines.append("")

    return "\n".join(lines)

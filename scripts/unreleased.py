#!/usr/bin/env python3
"""Pin this repository's consumers to the library commits in unreleased.toml.

Rewrites each consumer's gleam.toml, locks it again with Gleam and registers the
source hash of every locked commit in nix/git-sources.nix. A library that only
another library needs is added to the consumer too: Gleam would take its last
release from Hex otherwise.
"""

import json
import re
import subprocess
import sys
import tomllib
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
COMMITS = tomllib.loads((ROOT / "scripts/unreleased.toml").read_text())["commits"]
# Packages that are not at the root of the repository of the same name.
NESTED = {
    "correio_mailbox": ("correio", "adapters/correio_mailbox"),
    "decisions_fabric": ("decisions", "integrations/decisions_fabric"),
    "decisions_otp": ("decisions", "integrations/decisions_otp"),
    "decisions_postgres": ("decisions", "integrations/decisions_postgres"),
    "fabric_postgres": ("fabric", "integrations/fabric_postgres"),
    "fabric_sandbox": ("fabric", "integrations/fabric_sandbox"),
    "saga_postgres": ("saga", "integrations/saga_postgres"),
}
PLAYGROUND = (
    "archive_release", "ecosystem_pilot", "erasure_campaign",
    "instrument_replay", "relay_admission",
)
INDIRECT = "# Only other libraries need these; without a pin they come from Hex.\n"


def url(repository: str) -> str:
    return f"https://github.com/gleam-dream/{repository}.git"


def requirement(package: str) -> str | None:
    repository, path = NESTED.get(package, (package, None))
    if repository not in COMMITS:
        return None
    nested = f', path = "{path}"' if path else ""
    return f'{package} = {{ git = "{url(repository)}", ref = "{COMMITS[repository]}"{nested} }}'


def locked(project: Path) -> list[dict]:
    return tomllib.loads((project / "manifest.toml").read_text())["packages"]


def pin(project: Path) -> None:
    config = project / "gleam.toml"
    text = re.sub(
        r'(?m)^(\w+) = (?:"[^"\n]*"|\{[^\n]*\})$',
        lambda line: requirement(line[1]) or line[0],
        config.read_text(),
    )
    config.write_text(text)
    subprocess.run(["gleam", "deps", "download"], cwd=project, check=True)
    indirect = [p["name"] for p in locked(project) if p["source"] == "hex" and requirement(p["name"])]
    if indirect:
        lines = "".join(f"{requirement(name)}\n" for name in indirect)
        text = re.sub(r"\n+\[dev-dependencies\]", f"\n{INDIRECT}{lines}\n[dev-dependencies]", text, count=1)
        if lines not in text:
            text = f"{text.rstrip()}\n{INDIRECT}{lines}"
        config.write_text(text)
        subprocess.run(["gleam", "deps", "download"], cwd=project, check=True)
    for package in locked(project):
        repository = NESTED.get(package["name"], (package["name"],))[0]
        if repository in COMMITS and package.get("commit") != COMMITS[repository]:
            sys.exit(f"{project}: {package['name']} is locked to {package}")


def register(projects: list[Path]) -> None:
    """nix/git-sources.nix holds the hash of each commit an application locks."""
    registry = ROOT / "nix/git-sources.nix"
    known = dict(re.findall(r'"([0-9a-f]{40})" = "([^"]+)"', registry.read_text()))
    sources: dict[str, set[str]] = {}
    for project in projects:
        for package in locked(project):
            if package["source"] == "git":
                sources.setdefault(package["repo"], set()).add(package["commit"])
    lines = ["{"]
    for repository in sorted(sources):
        lines.append(f'  "{repository}" = {{')
        for commit in sorted(sources[repository]):
            if commit not in known:
                fetched = subprocess.check_output(
                    ["nix", "flake", "prefetch", "--json", f"git+{repository}?rev={commit}&allRefs=1"]
                )
                known[commit] = json.loads(fetched)["hash"]
            lines.append(f'    "{commit}" = "{known[commit]}";')
        lines.append("  };")
    registry.write_text("\n".join([*lines, "}"]) + "\n")


def main(names: list[str]) -> None:
    applications = sorted(path.parent for path in ROOT.glob("apps/*/gleam.toml"))
    projects = [*applications, *(ROOT / "playground" / name for name in PLAYGROUND)]
    unresolved = []
    for project in projects:
        if not names or project.name in names:
            print(f"== {project.relative_to(ROOT)}", flush=True)
            try:
                pin(project)
            except subprocess.CalledProcessError:
                unresolved.append(project.name)
    register(applications)
    if unresolved:
        sys.exit(f"Gleam refused: {', '.join(unresolved)}")


if __name__ == "__main__":
    main(sys.argv[1:])

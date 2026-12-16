import os
import re
from pathlib import Path

import yaml

root = Path(__file__).resolve().parents[1]
repository = yaml.safe_load((root / "repository.yaml").read_text())
config = yaml.safe_load((root / "fedora_shell/config.yaml").read_text())

assert repository["name"] and repository["url"].startswith("https://")
assert re.fullmatch(r"[0-9]+\.[0-9]+\.[0-9]+", config["version"])
assert config["slug"] == "fedora_shell"
assert set(config["arch"]) == {"amd64", "aarch64"}
assert config["image"] == "ghcr.io/locoxella/ha-fedora-container"
assert config["ingress"] and config["panel_admin"] and config["init"]
assert config["ingress_port"] == 8099 and not config.get("ports")
assert config["options"].keys() == config["schema"].keys()

tag = os.environ.get("RELEASE_TAG")
if tag and tag != f"v{config['version']}":
    raise SystemExit(f"Tag {tag} must match config.yaml version {config['version']}")

with open(os.environ.get("GITHUB_OUTPUT", os.devnull), "a") as output:
    print(f"image={config['image']}", f"version={config['version']}", sep="\n", file=output)
print(f"Validated {config['image']}:{config['version']} ({', '.join(config['arch'])})")

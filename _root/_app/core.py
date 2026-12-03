from __future__ import annotations

import importlib
import json
from functools import lru_cache
from pathlib import Path
from typing import Final


def _module_settings() -> tuple[type, ...]:
    # Any _app module whose settings.py exports `app_settings` joins the app-wide
    # Settings, so adding or deleting a module folder needs no change here.
    found = []
    for settings_py in sorted(Path(__file__).parent.glob("_*/settings.py")):
        module = importlib.import_module(f"_app.{settings_py.parent.name}.settings")
        cls = getattr(module, "app_settings", None)
        if cls is not None:
            found.append(cls)
    return tuple(found)


Settings = type("Settings", _module_settings(), {})


@lru_cache(maxsize=1)
def get_settings() -> Settings:
    return Settings()


settings: Final[Settings] = get_settings()


def _lifecycle_modules() -> list:
    # Any _app module may ship a lifecycle.py with async startup() and an
    # optional async shutdown(). Order: dependencies first (product.json
    # "dependencies"), core modules before others, then by folder name.
    found = {}
    for lifecycle_py in Path(__file__).parent.glob("_*/lifecycle.py"):
        manifest_path = lifecycle_py.parent / "product.json"
        manifest = json.loads(manifest_path.read_text()) if manifest_path.exists() else {}
        found[manifest.get("id", lifecycle_py.parent.name)] = (lifecycle_py.parent.name, manifest)

    ordered, seen = [], set()

    def visit(pid, stack=()):
        if pid in seen or pid not in found or pid in stack:
            return
        for dep in found[pid][1].get("dependencies", []):
            visit(dep, stack + (pid,))
        seen.add(pid)
        ordered.append(importlib.import_module(f"_app.{found[pid][0]}.lifecycle"))

    def rank(pid):
        folder, manifest = found[pid]
        return (not manifest.get("capabilities", {}).get("core", False), folder)

    for pid in sorted(found, key=rank):
        visit(pid)
    return ordered


async def startup():
    for module in _lifecycle_modules():
        await module.startup()


async def shutdown():
    for module in reversed(_lifecycle_modules()):
        if hasattr(module, "shutdown"):
            await module.shutdown()


__all__ = ["Settings", "get_settings", "settings", "startup", "shutdown"]

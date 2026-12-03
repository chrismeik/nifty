import json
from pathlib import Path
from _app._graphiti.client import get_driver, get_graphiti
from _app._graphiti.seed import seed_product, seed_relationship

ROOT_DIR = Path("/root-product")


async def startup():
    await get_graphiti().build_indices_and_constraints()

    relationships: list[tuple[str, str, str]] = []
    await _walk(ROOT_DIR, relationships)

    for source_id, target_id, kind in relationships:
        await seed_relationship(get_driver(), source_id, target_id, kind)

    print("✅ Graph bootstrap complete")


async def _walk(product_dir: Path, relationships: list):
    manifest_path = product_dir / "product.json"
    if not manifest_path.exists():
        # The project home (e.g. veratree/bot) has no manifest of its own,
        # so start from the products in its subfolders.
        if product_dir == ROOT_DIR:
            for sub_dir in sorted(product_dir.iterdir()):
                if sub_dir.is_dir() and not sub_dir.name.startswith("."):
                    if (sub_dir / "product.json").exists():
                        await _walk(sub_dir, relationships)
        return

    manifest = json.loads(manifest_path.read_text())
    product_id = manifest.get("id")
    if not product_id:
        return

    await _seed_manifest(manifest, relationships)

    for sub_dir in sorted(product_dir.iterdir()):
        if sub_dir.is_dir() and not sub_dir.name.startswith("."):
            if (sub_dir / "product.json").exists():
                await _walk(sub_dir, relationships)


async def _seed_manifest(manifest: dict, relationships: list):
    # Same edges as _postgres/lifecycle.py: string children are folder products
    # (the walker seeds them); dict children are inline products seeded here.
    product_id = manifest.get("id")
    if not product_id:
        return

    await seed_product(get_driver(), manifest)

    for child in manifest.get("children", []):
        if isinstance(child, str):
            relationships.append((product_id, child, "child"))
        elif child.get("id"):
            await _seed_manifest(child, relationships)
            relationships.append((product_id, child["id"], "child"))

    for dep_id in manifest.get("dependencies", []):
        if isinstance(dep_id, str):
            relationships.append((product_id, dep_id, "dependency"))


async def shutdown():
    from _app._graphiti import client

    if client._graphiti is not None:
        await client._graphiti.close()
        client._graphiti = None
    if client._driver is not None:
        await client._driver.close()
        client._driver = None

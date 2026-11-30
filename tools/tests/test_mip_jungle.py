"""Tests for tools/mip-jungle.py: monkey.jungle's MIP palette mapping (#39)."""
import importlib.util
import json
from pathlib import Path

import pytest

REPO = Path(__file__).resolve().parents[2]
_spec = importlib.util.spec_from_file_location("mip_jungle", REPO / "tools" / "mip-jungle.py")
mj = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(mj)


def definitions(tmp_path, defs):
    root = tmp_path / "Devices"
    for product, d in defs.items():
        (root / product).mkdir(parents=True)
        (root / product / "compiler.json").write_text(json.dumps(d))
    return str(root)


MIP = {"pixelFormat": "ARGB2222", "alphaBlendingSupport": False, "displayType": "mip"}
AMOLED = {"alphaBlendingSupport": True, "displayType": "amoled"}


def test_mip_is_64_colours():
    assert mj.is_mip(MIP)
    assert mj.is_mip({"pixelFormat": "ARGB2222"})
    assert mj.is_mip({"bitsPerPixel": 8, "alphaBlendingSupport": False})
    assert not mj.is_mip(AMOLED)
    # No pixelFormat and no word on alpha: an AMOLED definition of today's shape, not MIP.
    assert not mj.is_mip({})


def test_other_screens_without_alpha_blending_are_not_64_colours():
    # The 1-bit Instincts, the 4-bit Forerunners, a 16-bit LCD (the review of #176).
    assert not mj.is_mip({"alphaBlendingSupport": False, "bitsPerPixel": 1})
    assert not mj.is_mip({"alphaBlendingSupport": False, "bitsPerPixel": 4})
    assert not mj.is_mip({"alphaBlendingSupport": False, "bitsPerPixel": 16})
    assert not mj.is_mip({"pixelFormat": "ARGB8888", "alphaBlendingSupport": False, "bitsPerPixel": 8})


def test_the_mip_products_sorted(tmp_path):
    root = definitions(tmp_path, {"fenix7x": MIP, "epix2pro47mm": AMOLED, "enduro3": MIP})
    assert mj.mip_products(root, ["fenix7x", "epix2pro47mm", "enduro3"]) == ["enduro3", "fenix7x"]


def test_a_product_without_a_definition_is_an_error(tmp_path):
    root = definitions(tmp_path, {"fenix7x": MIP})
    with pytest.raises(SystemExit):
        mj.mip_products(root, ["fenix7x", "nowatch"])


def test_the_mapping_appends_after_the_rest_then_replaces_itself():
    text = "base.sourcePath = source\n"
    once = mj.replaced(text, ["fenix7x"])
    assert once.startswith(text)
    assert "fenix7x.resourcePath = $(fenix7x.resourcePath);resources-mip\n" in once
    twice = mj.replaced(once, ["enduro3"])
    assert "fenix7x" not in twice and "enduro3.resourcePath" in twice
    assert twice.count(mj.BEGIN) == 1
    assert mj.replaced(twice, ["enduro3"]) == twice


def test_a_mapping_without_its_end_is_an_error():
    with pytest.raises(SystemExit):
        mj.replaced(mj.BEGIN + "\nfenix7x.resourcePath = x\n", ["fenix7x"])


def test_the_repository_jungle_has_the_mapping_after_the_icons():
    text = (REPO / "monkey.jungle").read_text()
    assert text.index("# END generated launcher icon mapping") < text.index(mj.BEGIN) < text.index(mj.END)
    lines = text[text.index(mj.BEGIN):text.index(mj.END)].splitlines()
    assert "fenix7x.resourcePath = $(fenix7x.resourcePath);resources-mip" in lines
    assert not any(line.startswith("epix2pro47mm.") for line in lines)

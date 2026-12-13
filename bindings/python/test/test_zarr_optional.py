"""geozl does not depend on Zarr: only geozl.zarr_codec imports it.

Each check runs in a fresh interpreter, so modules this test session already
imported cannot hide an import, and Zarr is blocked there whether or not it is
installed.
"""

import subprocess
import sys
import textwrap

# Setting sys.modules["zarr"] to None makes every `import zarr...` fail as if
# the package were not installed.
_BLOCK_ZARR = "import sys\nsys.modules['zarr'] = None\n"


def _run(code: str) -> subprocess.CompletedProcess[str]:
    return subprocess.run([sys.executable, "-c", _BLOCK_ZARR + textwrap.dedent(code)],
                          capture_output=True, text=True, check=False)


def test_geozl_imports_without_zarr():
    result = _run("""
        import importlib
        import pkgutil

        import geozl

        for module in pkgutil.walk_packages(geozl.__path__, "geozl."):
            if module.name != "geozl.zarr_codec":
                try:
                    importlib.import_module(module.name)
                except ModuleNotFoundError as exc:
                    # openzl is optional too, and some platforms lack it.
                    if exc.name != "openzl":
                        raise
        assert not any(name == "zarr" or name.startswith("zarr.")
                       for name, mod in sys.modules.items() if mod is not None)
    """)
    assert result.returncode == 0, result.stderr


def test_the_zarr_codec_says_it_needs_zarr():
    result = _run("""
        try:
            import geozl.zarr_codec
        except ModuleNotFoundError as exc:
            assert exc.name == "zarr", exc.name
            print(exc)
        else:
            raise AssertionError("geozl.zarr_codec imported without zarr")
    """)
    assert result.returncode == 0, result.stderr
    assert "pip install zarr" in result.stdout

import json
import struct
import tempfile
import unittest
from pathlib import Path

from tools.verify_card_catalog import RECORD_FORMAT, git_blob_sha1, validate_catalog


class CardCatalogVerificationTests(unittest.TestCase):
    def _fixture(self, root: Path):
        scripts = root / "scripts"
        scripts.mkdir()
        script_bytes = b"-- deterministic test script\\n"
        (scripts / "official").mkdir()
        (scripts / "official/c123.lua").write_bytes(script_bytes)
        cdb = root / "cards.cdb"
        cdb_bytes = b"test-cdb-database"
        cdb.write_bytes(cdb_bytes)
        manifest = {
            "format_version": 1,
            "source_projects": {"database": {"database_blob_sha": git_blob_sha1(cdb_bytes)}},
            "cards": [{
                "id": "123",
                "name": "Test Card",
                "zone": "main",
                "script_expected": True,
                "script_path": "official/c123.lua",
                "script_blob_sha": git_blob_sha1(script_bytes),
            }],
        }
        legacy = [{"id": 123, "name": "Test Card", "has_script": True}]
        (root / "manifest.json").write_text(json.dumps(manifest), encoding="utf-8")
        (root / "legacy.json").write_text(json.dumps(legacy), encoding="utf-8")
        record = struct.pack(RECORD_FORMAT, 123, 0, 1, 4, 1, 1, 100, 100, 0, 0, 0, 0)
        (root / "cards.bin").write_bytes(b"OCGD" + struct.pack("<I", 1) + record)
        return root / "manifest.json", root / "legacy.json", root / "cards.bin", scripts, cdb

    def test_valid_catalog_matches_all_sources(self):
        with tempfile.TemporaryDirectory() as tmp:
            args = self._fixture(Path(tmp))
            self.assertEqual([], validate_catalog(*args))

    def test_missing_cdb_passcode_is_rejected(self):
        with tempfile.TemporaryDirectory() as tmp:
            args = list(self._fixture(Path(tmp)))
            record = struct.pack(RECORD_FORMAT, 124, 0, 1, 4, 1, 1, 100, 100, 0, 0, 0, 0)
            args[2].write_bytes(b"OCGD" + struct.pack("<I", 1) + record)
            errors = validate_catalog(*args)
            self.assertTrue(any("does not resolve" in e for e in errors))
            strict_errors = validate_catalog(*args, strict_legacy_pool=True)
            self.assertTrue(any("legacy passcodes do not resolve" in e for e in strict_errors))

    def test_name_mismatch_with_legacy_pool_is_rejected(self):
        with tempfile.TemporaryDirectory() as tmp:
            args = list(self._fixture(Path(tmp)))
            manifest = json.loads(args[0].read_text())
            manifest["cards"][0]["name"] = "Wrong Name"
            args[0].write_text(json.dumps(manifest))
            self.assertTrue(any("does not match legacy pool" in e for e in validate_catalog(*args)))

    def test_script_blob_mismatch_is_rejected(self):
        with tempfile.TemporaryDirectory() as tmp:
            args = list(self._fixture(Path(tmp)))
            manifest = json.loads(args[0].read_text())
            manifest["cards"][0]["script_blob_sha"] = "0" * 40
            args[0].write_text(json.dumps(manifest))
            self.assertTrue(any("blob mismatch" in e for e in validate_catalog(*args)))

    def test_missing_legacy_script_is_reported_and_can_be_strict(self):
        with tempfile.TemporaryDirectory() as tmp:
            args = list(self._fixture(Path(tmp)))
            manifest = json.loads(args[0].read_text())
            manifest["cards"][0]["script_expected"] = False
            args[0].write_text(json.dumps(manifest))
            (args[3] / "official/c123.lua").unlink()
            errors = validate_catalog(*args)
            self.assertEqual([], errors)
            strict_errors = validate_catalog(*args, strict_legacy_scripts=True)
            self.assertTrue(any("legacy cards marked has_script=true" in e for e in strict_errors))

    def test_database_blob_mismatch_is_rejected(self):
        with tempfile.TemporaryDirectory() as tmp:
            args = list(self._fixture(Path(tmp)))
            args[4].write_bytes(b"different-cdb")
            self.assertTrue(any("BabelCDB Git blob SHA mismatch" in e for e in validate_catalog(*args)))

    def test_duplicate_manifest_passcodes_are_rejected(self):
        with tempfile.TemporaryDirectory() as tmp:
            args = list(self._fixture(Path(tmp)))
            manifest = json.loads(args[0].read_text())
            manifest["cards"].append(dict(manifest["cards"][0]))
            args[0].write_text(json.dumps(manifest))
            self.assertTrue(any("duplicate passcode" in e for e in validate_catalog(*args)))


if __name__ == "__main__":
    unittest.main()

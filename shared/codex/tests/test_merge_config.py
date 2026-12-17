import os
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest

import tomlkit

SCRIPT = Path(os.environ.get("CODEX_MERGE_SCRIPT", Path(__file__).resolve().parents[1] / "merge-config.py"))


class MergeCodexConfigTest(unittest.TestCase):
    def test_merge_preserves_host_settings_and_is_idempotent(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            shared = Path(os.environ.get("CODEX_SHARED_CONFIG", SCRIPT.with_name("config.shared.toml")))
            config = root / "config.toml"
            config.write_text('# host comment\napproval_policy = "never"\n[projects.local]\ntrust_level = "trusted"\n[mcp_servers.local]\nurl = "local"\n')
            config.chmod(0o600)
            command = [sys.executable, str(SCRIPT), str(shared), str(config)]
            subprocess.run(command, check=True)
            first = config.read_text()
            data = tomlkit.parse(first)
            self.assertEqual(data["approval_policy"], "on-request")
            self.assertEqual(data["approvals_reviewer"], "auto_review")
            self.assertEqual(data["projects"]["local"]["trust_level"], "trusted")
            self.assertEqual(data["mcp_servers"]["local"]["url"], "local")
            self.assertEqual(data["mcp_servers"]["cloudflare"], {"url": "https://mcp.cloudflare.com/mcp"})
            self.assertEqual(data["mcp_servers"]["notion"], {"url": "https://mcp.notion.com/mcp"})
            self.assertIn("# host comment", first)
            self.assertEqual(config.stat().st_mode & 0o777, 0o600)
            subprocess.run(command, check=True)
            self.assertEqual(config.read_text(), first)

    def test_read_only_config_becomes_writable_even_without_changes(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            shared = root / "shared.toml"
            config = root / "config.toml"
            shared.write_text('model = "example"\n')
            config.write_text(shared.read_text())
            config.chmod(0o444)
            subprocess.run([sys.executable, str(SCRIPT), str(shared), str(config)], check=True)
            self.assertTrue(config.stat().st_mode & 0o200)
            self.assertEqual(config.read_text(), shared.read_text())

    @unittest.skipUnless(os.environ.get("CODEX_STORE_FIXTURE"), "requires Nix store fixture")
    def test_nix_store_symlink_becomes_writable_and_preserves_settings(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            shared = root / "shared.toml"
            shared.write_text('model = "new"\n')
            config = root / "config.toml"
            config.symlink_to(os.environ["CODEX_STORE_FIXTURE"])
            subprocess.run([sys.executable, str(SCRIPT), str(shared), str(config)], check=True)
            self.assertFalse(config.is_symlink())
            self.assertTrue(config.stat().st_mode & 0o200)
            data = tomlkit.parse(config.read_text())
            self.assertEqual(data["model"], "new")
            self.assertEqual(data["projects"]["local"]["trust_level"], "trusted")

    def test_symlink_is_not_replaced(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            shared = root / "shared.toml"
            shared.write_text('model = "example"\n')
            target = root / "target.toml"
            target.write_text('model = "old"\n')
            config = root / "config.toml"
            os.symlink(target, config)
            result = subprocess.run([sys.executable, str(SCRIPT), str(shared), str(config)], capture_output=True)
            self.assertNotEqual(result.returncode, 0)
            self.assertTrue(config.is_symlink())
            self.assertEqual(target.read_text(), 'model = "old"\n')


if __name__ == "__main__":
    unittest.main()

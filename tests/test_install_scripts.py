import os
import shutil
import subprocess
import tempfile
import unittest
from pathlib import Path
import shlex


ROOT = Path(__file__).resolve().parents[1]


class InstallScriptTests(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory(prefix="isadora-install-test-")
        self.addCleanup(self.temp.cleanup)
        base = Path(self.temp.name)
        self.home = base / "home"
        self.bin = base / "bin"
        self.home.mkdir()
        self.bin.mkdir()
        self.hypr = self.home / ".config/hypr"
        self.hypr.mkdir(parents=True)
        self.hypr_config = self.hypr / "hyprland.lua"
        self.log = base / "hyprctl.log"
        self._stub("omarchy", "exit 0\n")
        self._stub("omarchy-shell", "echo ok\n")
        self._stub("yt-dlp", "exit 0\n")
        self._stub("systemctl", "exit 0\n")
        self._stub("hyprctl", 'printf "%s\\n" "$*" >> "$TEST_HYPRCTL_LOG"\n')
        self.env = dict(os.environ, HOME=str(self.home), PATH=f"{self.bin}:/usr/bin:/bin",
                        TEST_HYPRCTL_LOG=str(self.log), XDG_STATE_HOME=str(self.home / ".local/state"))
        self.env.pop("ISADORA_ENABLE_HYPR_BLUR", None)

    def _stub(self, name, body):
        path = self.bin / name
        path.write_text("#!/bin/sh\n" + body, encoding="utf-8")
        path.chmod(0o755)

    def _run_install(self, answer=None, consent=None):
        env = dict(self.env)
        if consent is not None:
            env["ISADORA_ENABLE_HYPR_BLUR"] = consent
        command = ["bash", str(ROOT / "scripts/install.sh")]
        if answer is None:
            return subprocess.run(command, env=env, text=True, capture_output=True, timeout=90)
        # script(1) gives install.sh a real terminal so its consent prompt runs.
        wrapped = " ".join(shlex.quote(part) for part in command)
        return subprocess.run(["script", "-qec", wrapped, "/dev/null"], env=env,
                              input=answer, text=True, capture_output=True, timeout=90)

    def _run_uninstall(self):
        return subprocess.run(["bash", str(ROOT / "scripts/uninstall.sh")], env=self.env,
                              text=True, capture_output=True, timeout=90)

    def test_no_consent_installs_plugin_without_touching_hyprland(self):
        original = "local user_config = true\n-- user-owned content\n"
        self.hypr_config.write_text(original, encoding="utf-8")
        result = self._run_install(answer="n\n")
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertIn("Deseja habilitar o blur personalizado", result.stdout)
        self.assertEqual(self.hypr_config.read_text(encoding="utf-8"), original)
        self.assertFalse((self.hypr / "isadora-radar.lua").exists())
        self.assertFalse((self.home / ".local/state/isadora-radar/hyprland-backups").exists())
        self.assertTrue((self.home / ".config/omarchy/plugins/community.isadora-radar/manifest.json").exists())
        removed = self._run_uninstall()
        self.assertEqual(removed.returncode, 0, removed.stderr)
        self.assertEqual(self.hypr_config.read_text(encoding="utf-8"), original)

    def test_noninteractive_install_defaults_to_no_blur(self):
        original = "local user_config = true\n"
        self.hypr_config.write_text(original, encoding="utf-8")
        result = self._run_install()
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertIn("Blur personalizado não habilitado", result.stdout)
        self.assertEqual(self.hypr_config.read_text(encoding="utf-8"), original)
        self.assertFalse((self.hypr / "isadora-radar.lua").exists())

    def test_symlinked_module_is_not_claimed_or_removed(self):
        self.hypr_config.write_text("local user_config = true\n", encoding="utf-8")
        real_module = self.hypr / "user-module.lua"
        original_module = "-- user-owned symlink target\nreturn {}\n"
        real_module.write_text(original_module, encoding="utf-8")
        module = self.hypr / "isadora-radar.lua"
        module.symlink_to(real_module.name)
        result = self._run_install(consent="yes")
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertTrue(module.is_symlink())
        self.assertEqual(module.read_text(encoding="utf-8"), original_module)
        self.assertEqual(self.hypr_config.read_text(encoding="utf-8"), "local user_config = true\n")
        removed = self._run_uninstall()
        self.assertEqual(removed.returncode, 0, removed.stderr)
        self.assertTrue(module.is_symlink())
        self.assertTrue(real_module.exists())
        self.assertEqual(self.hypr_config.read_text(encoding="utf-8"), "local user_config = true\n")

    def test_yes_is_backed_up_idempotent_and_uninstall_removes_only_owned_block(self):
        original = "local user_config = true"  # Deliberately lacks a final newline.
        self.hypr_config.write_text(original, encoding="utf-8")
        result = self._run_install(answer="y\n")
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertIn("Isadora Radar managed blur import", self.hypr_config.read_text(encoding="utf-8"))
        self.assertTrue((self.hypr / "isadora-radar.lua").is_file())
        backups = list((self.home / ".local/state/isadora-radar/hyprland-backups").glob("*.bak"))
        self.assertEqual(len(backups), 1)
        self.assertEqual(backups[0].read_text(encoding="utf-8"), original)

        after_first_install = self.hypr_config.read_text(encoding="utf-8")
        repeated = self._run_install(consent="yes")
        self.assertEqual(repeated.returncode, 0, repeated.stderr)
        self.assertEqual(self.hypr_config.read_text(encoding="utf-8"), after_first_install)
        self.assertEqual(len(list((self.home / ".local/state/isadora-radar/hyprland-backups").glob("*.bak"))), 1)

        user_edit = "-- added by user after plugin install\nrequire(\"hypr.user\")\n"
        with self.hypr_config.open("a", encoding="utf-8") as config:
            config.write(user_edit)
        removed = self._run_uninstall()
        self.assertEqual(removed.returncode, 0, removed.stderr)
        final = self.hypr_config.read_text(encoding="utf-8")
        self.assertTrue(final.startswith(original))
        self.assertIn(user_edit, final)
        self.assertNotIn("Isadora Radar managed blur import", final)
        self.assertNotIn('require("hypr.isadora-radar")', final)
        self.assertFalse((self.hypr / "isadora-radar.lua").exists())
        self.assertGreaterEqual(len(list((self.home / ".local/state/isadora-radar/hyprland-backups").glob("*.bak"))), 2)

    def test_existing_user_module_and_import_are_never_overwritten_or_removed(self):
        original_config = 'require("hypr.isadora-radar")\n-- personal config\n'
        original_module = "-- user-owned module\nreturn {}\n"
        self.hypr_config.write_text(original_config, encoding="utf-8")
        module = self.hypr / "isadora-radar.lua"
        module.write_text(original_module, encoding="utf-8")
        result = self._run_install(consent="yes")
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertIn("já existe e não pertence", result.stderr)
        self.assertEqual(self.hypr_config.read_text(encoding="utf-8"), original_config)
        self.assertEqual(module.read_text(encoding="utf-8"), original_module)
        removed = self._run_uninstall()
        self.assertEqual(removed.returncode, 0, removed.stderr)
        self.assertEqual(self.hypr_config.read_text(encoding="utf-8"), original_config)
        self.assertEqual(module.read_text(encoding="utf-8"), original_module)

    def test_preexisting_import_is_not_claimed_or_removed(self):
        original_config = 'require("hypr.isadora-radar")\n-- user-owned import\n'
        self.hypr_config.write_text(original_config, encoding="utf-8")
        result = self._run_install(consent="yes")
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(self.hypr_config.read_text(encoding="utf-8"), original_config)
        self.assertTrue((self.hypr / "isadora-radar.lua").is_file())
        removed = self._run_uninstall()
        self.assertEqual(removed.returncode, 0, removed.stderr)
        self.assertEqual(self.hypr_config.read_text(encoding="utf-8"), original_config)
        self.assertTrue((self.hypr / "isadora-radar.lua").is_file())

    def test_uninstall_removes_only_the_legacy_marked_import_pair(self):
        user_import = 'require("hypr.isadora-radar")\n-- user-owned content\n'
        legacy_block = '-- Glass blur scoped to Isadora Radar notifications.\nrequire("hypr.isadora-radar")\n'
        self.hypr_config.write_text(user_import + legacy_block, encoding="utf-8")
        shutil.copy2(ROOT / "scripts/hyprland-layer-rule.lua", self.hypr / "isadora-radar.lua")
        removed = self._run_uninstall()
        self.assertEqual(removed.returncode, 0, removed.stderr)
        self.assertEqual(self.hypr_config.read_text(encoding="utf-8"), user_import)
        self.assertTrue((self.hypr / "isadora-radar.lua").exists())
        self.assertTrue(list((self.home / ".local/state/isadora-radar/hyprland-backups").glob("*.bak")))


if __name__ == "__main__":
    unittest.main()

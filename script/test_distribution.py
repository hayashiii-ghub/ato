#!/usr/bin/env python3
"""Check metadata rejection and distribution trust gates without accessing accounts."""
import importlib.util
import base64
import os
from pathlib import Path
import plistlib
import subprocess
import tempfile
import unittest
from unittest.mock import patch

ROOT = Path(__file__).resolve().parent.parent
spec = importlib.util.spec_from_file_location("distribution", ROOT / "script/package.py")
distribution = importlib.util.module_from_spec(spec)
spec.loader.exec_module(distribution)
PUBLIC_KEY = base64.b64encode(bytes(32)).decode()
SPARKLE_CONFIGURATION = {
    "feed_url": "https://github.com/hayashiii-ghub/ato/releases/latest/download/appcast.xml",
    "public_ed_key": PUBLIC_KEY,
    "keychain_account": "work.hayashigoto.ato",
}


class BuildMetadataTests(unittest.TestCase):
    def validate(self, **overrides):
        revision = subprocess.check_output(["git", "rev-parse", "HEAD"], cwd=ROOT, text=True).strip()
        environment = dict(os.environ, APP_VERSION="0.1.1", APP_BUILD="2", CONFIGURATION="release",
                           CODE_SIGN_IDENTITY="-", SOURCE_REVISION=revision,
                           SPARKLE_PUBLIC_ED_KEY=PUBLIC_KEY, SPARKLE_FEED_URL=SPARKLE_CONFIGURATION["feed_url"])
        environment.update(overrides)
        if environment["CODE_SIGN_IDENTITY"] is None:
            del environment["CODE_SIGN_IDENTITY"]
        return subprocess.run(["bash", "-euo", "pipefail", "-c",
                               'source script/build-metadata.sh; echo "${SIGNING_ARGS[*]}"'],
                              cwd=ROOT, env=environment, capture_output=True, text=True)

    def test_valid_metadata(self):
        self.assertEqual(self.validate().returncode, 0)

    def test_selects_exact_certificate_even_when_not_a_trusted_anchor(self):
        with tempfile.TemporaryDirectory() as directory:
            tool = Path(directory) / "security"
            tool.write_text('#!/bin/bash\n[[ "$*" == "find-identity -p codesigning" ]] || exit 1\n'
                            'echo "  1) $TEST_CERT \\"nee Code Signing\\" (CSSMERR_TP_NOT_TRUSTED)"\n')
            tool.chmod(0o755)
            for cert, expected in [(distribution.RELEASE_CERT, distribution.RELEASE_CERT), ("B" * 40, "-")]:
                result = self.validate(PATH=directory + ":" + os.environ["PATH"], TEST_CERT=cert,
                                       CODE_SIGN_IDENTITY=None)
                self.assertEqual(result.returncode, 0, result.stderr)
                self.assertEqual(result.stdout.strip(), f"--force --sign {expected}")

    def test_rejects_unsafe_or_misleading_inputs_before_build(self):
        for values in ({"APP_VERSION": "0.1.1</string>"}, {"APP_VERSION": ""},
                       {"APP_BUILD": "-1"}, {"APP_BUILD": "10000"},
                       {"CONFIGURATION": "--skip-build"}, {"SOURCE_REVISION": "main"},
                       {"SOURCE_REVISION": "0" * 40}, {"CODE_SIGN_IDENTITY": "Developer ID Application: guessed"},
                       {"SPARKLE_PUBLIC_ED_KEY": ""}, {"SPARKLE_PUBLIC_ED_KEY": "not-a-key"},
                       {"SPARKLE_FEED_URL": "http://example.com/appcast.xml"},
                       {"SPARKLE_FEED_URL": "https://user:password@example.com/appcast.xml"}):
            with self.subTest(values=values):
                self.assertNotEqual(self.validate(**values).returncode, 0)

    def test_unconfigured_debug_builds_are_allowed_without_a_product_key(self):
        self.assertEqual(self.validate(CONFIGURATION="debug", SPARKLE_PUBLIC_ED_KEY="").returncode, 0)


class PackageTests(unittest.TestCase):
    def setUp(self):
        self.temporary = tempfile.TemporaryDirectory()
        self.addCleanup(self.temporary.cleanup)
        self.app = Path(self.temporary.name) / "ato?.app"
        self.widget = self.app / "Contents/PlugIns/ato? Widget.appex"
        self.host = {
            "CFBundleIdentifier": "work.hayashigoto.ato", "CFBundleExecutable": "ato?",
            "CFBundleIconFile": "AppIcon", "CFBundleIconName": "AppIcon",
            "CFBundleShortVersionString": "0.1.1", "CFBundleVersion": "2",
            "LSMinimumSystemVersion": "26.0", "AtoSourceRevision": "a" * 40,
            "AtoSourceDirty": False, "AtoBuildConfiguration": "release",
            "SUFeedURL": SPARKLE_CONFIGURATION["feed_url"], "SUPublicEDKey": PUBLIC_KEY,
        }
        self.extension = dict(self.host, CFBundleIdentifier="work.hayashigoto.ato.Widget",
                              CFBundleExecutable="ato? Widget")
        self.write_metadata()
        framework = self.app / "Contents/Frameworks/Sparkle.framework"
        version = framework / "Versions/Current"
        for path in (self.app / "Contents/MacOS/ato?", self.widget / "Contents/MacOS/ato? Widget",
                     self.app / "Contents/Helpers/ato-statusline", self.app / "Contents/Helpers/ato",
                     self.app / "Contents/Helpers/ato-budget-hook",
                     framework / "Sparkle",
                     version / "Autoupdate", version / "Updater.app/Contents/MacOS/Updater",
                     version / "XPCServices/Downloader.xpc/Contents/MacOS/Downloader",
                     version / "XPCServices/Installer.xpc/Contents/MacOS/Installer"):
            path.parent.mkdir(parents=True, exist_ok=True)
            path.write_bytes(b"fixture")
        for resource in ("LICENSE", "THIRD_PARTY_NOTICES.md", "AppIcon.icns", "Assets.car", "Skills/ato-budget/SKILL.md"):
            path = self.app / "Contents/Resources" / resource
            path.parent.mkdir(parents=True, exist_ok=True)
            path.write_bytes(b"fixture")
        self.details = "Authority=nee Code Signing\nCodeDirectory flags=0x0(none)\nTeamIdentifier=not set\n"
        self.details_overrides = {}
        self.architecture_override = None
        self.cli_architecture_override = None
        self.sparkle_architecture_override = None
        self.missing_rpath = False
        self.missing_sparkle_link = False
        self.failed_command = None
        self.failed_signature = None
        self.debug_entitlement = False
        self.mock = patch.object(distribution, "run", side_effect=self.fake_run).start()
        patch.object(distribution, "read_sparkle_configuration", return_value=SPARKLE_CONFIGURATION).start()
        self.addCleanup(patch.stopall)

    def write_metadata(self):
        for bundle, metadata in ((self.app, self.host), (self.widget, self.extension)):
            path = bundle / "Contents/Info.plist"
            path.parent.mkdir(parents=True, exist_ok=True)
            path.write_bytes(plistlib.dumps(metadata))

    def fake_run(self, *args):
        if self.failed_command and self.failed_command in args:
            raise ValueError("fixture trust check failed")
        if self.failed_signature == args[-1] and args[0].endswith("codesign") and "--verify" in args:
            raise ValueError("fixture signature check failed")
        stdout, stderr = "", ""
        if args[0].endswith("lipo"):
            if "Sparkle.framework" in args[-1]:
                stdout = self.sparkle_architecture_override or "arm64 x86_64"
            elif args[-1].endswith("/Contents/Helpers/ato"):
                stdout = self.cli_architecture_override or "arm64"
            else:
                stdout = self.architecture_override if self.architecture_override and args[-1].endswith("/MacOS/ato? Widget") else "arm64"
        elif args[0].endswith("otool"):
            if "-L" in args:
                stdout = "" if self.missing_sparkle_link else "@rpath/Sparkle.framework/Versions/B/Sparkle"
            else:
                stdout = "" if self.missing_rpath else "path @executable_path/../Frameworks"
        elif "--verbose=4" in args:
            stderr = self.details_overrides.get(args[-1], self.details)
        elif "--entitlements" in args:
            entitlements = {"com.apple.security.get-task-allow": True} if self.debug_entitlement else {}
            if args[-1].endswith(".appex"):
                entitlements.update({"com.apple.security.app-sandbox": True, "com.apple.security.network.client": True})
            stdout = plistlib.dumps(entitlements).decode()
        return subprocess.CompletedProcess(args, 0, stdout, stderr)

    def developer_id(self):
        self.details = ("Authority=Developer ID Application: Fixture (TESTTEAM01)\n"
                        "CodeDirectory flags=0x10000(runtime)\nTimestamp=Oct 7, 2026\nTeamIdentifier=TESTTEAM01\n")

    def test_missing_finder_background_rejects_the_compressed_dmg(self):
        staging = Path(self.temporary.name)
        mount = staging / "dmg-mount"

        def fake_image(*args):
            if "-readonly" in args:
                (mount / ".background").mkdir()
                (mount / ".background/background.png").write_bytes(b"image")
                (mount / ".DS_Store").write_bytes(b"no background reference")
            return self.fake_run(*args)

        self.mock.side_effect = fake_image
        with self.assertRaisesRegex(ValueError, "Finder background"):
            distribution.create_disk_image(self.app, staging, staging / "ato.dmg", "unnotarized")
        self.assertTrue(any(str(ROOT / "script/layout_dmg.sh") in call.args for call in self.mock.call_args_list))
        self.assertEqual(self.mock.call_args.args, ("/usr/bin/hdiutil", "detach", str(mount)))

    def test_disk_image_rejects_extra_visible_files(self):
        staging = Path(self.temporary.name)
        mount = staging / "dmg-mount"

        def fake_image(*args):
            if "-readonly" in args:
                (mount / ".background").mkdir()
                (mount / ".background/background.png").write_bytes(b"image")
                (mount / ".DS_Store").write_bytes(b"background.png")
                (mount / "Applications").symlink_to("/Applications")
                (mount / "ato?.app").mkdir()
                (mount / "extra.txt").touch()
            return self.fake_run(*args)

        self.mock.side_effect = fake_image
        with self.assertRaisesRegex(ValueError, "should show only"):
            distribution.create_disk_image(self.app, staging, staging / "ato.dmg", "unnotarized")
        self.assertEqual(self.mock.call_args.args, ("/usr/bin/hdiutil", "detach", str(mount)))

    def test_rejects_unexpected_executable_names(self):
        for metadata, unexpected_name in ((self.host, "AtoApp"), (self.extension, "AtoWidget")):
            with self.subTest(name=unexpected_name), patch.dict(metadata, CFBundleExecutable=unexpected_name):
                self.write_metadata()
                with self.assertRaisesRegex(ValueError, "executable name"):
                    distribution.read_metadata(self.app)

    def test_draft_reports_unnotarized_and_actual_architecture(self):
        self.details = "Signature=adhoc\n"
        manifest = distribution.inspect_bundle(self.app, "draft-unnotarized")
        self.assertEqual(manifest["distribution"], "draft-unnotarized")
        self.assertEqual(manifest["architectures"], ["arm64"])
        self.assertTrue(all(item["type"] == "ad-hoc" for item in manifest["signatures"].values()))
        self.assertIn("cli", manifest["signatures"])
        self.assertIn("budget-hook", manifest["signatures"])
        self.assertFalse(any("stapler" in call.args or "--assess" in call.args for call in self.mock.call_args_list))

    def test_explicit_unnotarized_mode_preserves_integrity_checks(self):
        manifest = distribution.inspect_bundle(self.app, "unnotarized")
        self.assertEqual(manifest["distribution"], "unnotarized")
        self.assertEqual(manifest["notarization"], "not-verified")
        verified = {call.args[-1] for call in self.mock.call_args_list if distribution.RELEASE_REQUIREMENT in call.args}
        self.assertEqual(verified, {str(self.app), str(self.widget), *(str(path) for path in (self.app / "Contents/Helpers").iterdir() if not path.is_symlink())})
        self.assertEqual(manifest["signatures"]["app"]["type"], "self-signed")
        self.assertEqual(manifest["signatures"]["cli"]["certificate_sha1"], distribution.RELEASE_CERT)
        self.failed_command = distribution.RELEASE_REQUIREMENT
        with self.assertRaisesRegex(ValueError, "trust check"):
            distribution.inspect_bundle(self.app, "unnotarized")

    def test_distribution_rejects_ad_hoc_app_or_helper(self):
        for component in (self.app, self.widget, self.app / "Contents/Helpers/ato"):
            self.details_overrides = {str(component): "Signature=adhoc\n"}
            with self.subTest(component=component), self.assertRaisesRegex(ValueError, "Release certificate"):
                distribution.inspect_bundle(self.app, "unnotarized")

    def test_rejects_unknown_distribution_mode(self):
        with self.assertRaisesRegex(ValueError, "Unknown distribution mode"):
            distribution.inspect_bundle(self.app, "automatic")

    def test_runtime_is_reported_with_combined_signature_flags(self):
        for flags, expected in (("adhoc,runtime", True), ("runtime,adhoc", True), ("adhoc", False)):
            self.details = f"Signature=adhoc\nCodeDirectory flags=0x10002({flags})\n"
            with self.subTest(flags=flags):
                manifest = distribution.inspect_bundle(self.app, "draft-unnotarized")
                self.assertTrue(all(item["hardened_runtime"] == expected for item in manifest["signatures"].values()))

    def test_notarized_packaging_rejects_ad_hoc(self):
        self.details = "Signature=adhoc\n"
        with self.assertRaisesRegex(ValueError, "Developer ID"):
            distribution.inspect_bundle(self.app, "notarized")

    def test_notarized_packaging_requires_runtime_timestamp_ticket_and_gatekeeper(self):
        self.developer_id()
        for missing in ("(runtime)", "Timestamp=Oct 7, 2026"):
            original = self.details
            self.details = original.replace(missing, "")
            with self.subTest(missing=missing), self.assertRaisesRegex(ValueError, "Developer ID"):
                distribution.inspect_bundle(self.app, "notarized")
            self.details = original
        for failed in ("stapler", "--assess"):
            self.failed_command = failed
            with self.subTest(failed=failed), self.assertRaisesRegex(ValueError, "trust check"):
                distribution.inspect_bundle(self.app, "notarized")
        self.failed_command = None
        self.assertEqual(distribution.inspect_bundle(self.app, "notarized")["distribution"], "notarized")

    def test_rejects_different_cpu_or_debugging_entitlements(self):
        self.architecture_override = "x86_64"
        with self.assertRaisesRegex(ValueError, "architectures differ"):
            distribution.inspect_bundle(self.app, "draft-unnotarized")
        self.architecture_override = None
        self.debug_entitlement = True
        with self.assertRaisesRegex(ValueError, "Debugging entitlement"):
            distribution.inspect_bundle(self.app, "draft-unnotarized")

    def test_notarized_packaging_rejects_a_mixed_team_or_unsigned_nested_component(self):
        self.developer_id()
        for name in ("ato-statusline", "ato", "ato-budget-hook"):
            helper = str(self.app / "Contents/Helpers" / name)
            self.details_overrides[helper] = "Signature=adhoc\n"
            with self.subTest(helper=name, signature="ad-hoc"), self.assertRaisesRegex(ValueError, "Developer ID"):
                distribution.inspect_bundle(self.app, "notarized")
            self.details_overrides[helper] = self.details.replace("TESTTEAM01", "OTHERTEAM1")
            with self.subTest(helper=name, signature="different team"), self.assertRaisesRegex(ValueError, "same developer team"):
                distribution.inspect_bundle(self.app, "notarized")
            self.details_overrides.pop(helper)

    def test_rejects_extra_helper_links(self):
        (self.app / "Contents/Helpers/extra").symlink_to("ato")
        with self.assertRaisesRegex(ValueError, "Unexpected helper"):
            distribution.inspect_bundle(self.app, "unnotarized")

    def test_requires_bundled_cli(self):
        (self.app / "Contents/Helpers/ato").unlink()
        with self.assertRaisesRegex(ValueError, "Missing executable: cli"):
            distribution.inspect_bundle(self.app, "unnotarized")

    def test_requires_signed_native_budget_hook(self):
        helper = self.app / "Contents/Helpers/ato-budget-hook"
        self.failed_signature = str(helper)
        with self.assertRaisesRegex(ValueError, "signature check failed"):
            distribution.inspect_bundle(self.app, "unnotarized")
        self.failed_signature = None
        helper.unlink()
        with self.assertRaisesRegex(ValueError, "Missing executable: budget-hook"):
            distribution.inspect_bundle(self.app, "unnotarized")

    def test_requires_budget_skill(self):
        (self.app / "Contents/Resources/Skills/ato-budget/SKILL.md").unlink()
        with self.assertRaisesRegex(ValueError, "Missing bundled resource: Skills/ato-budget/SKILL.md"):
            distribution.inspect_bundle(self.app, "unnotarized")

    def test_requires_appearance_aware_icon_resources_and_metadata(self):
        self.host.pop("CFBundleIconName")
        self.write_metadata()
        with self.assertRaisesRegex(ValueError, "appearance-aware app icon"):
            distribution.inspect_bundle(self.app, "unnotarized")
        self.host["CFBundleIconName"] = "AppIcon"
        self.write_metadata()
        (self.app / "Contents/Resources/Assets.car").unlink()
        with self.assertRaisesRegex(ValueError, "Missing bundled resource: Assets.car"):
            distribution.inspect_bundle(self.app, "unnotarized")

    def test_cli_architecture_must_match_the_app(self):
        self.cli_architecture_override = "x86_64"
        with self.assertRaisesRegex(ValueError, "architectures differ"):
            distribution.inspect_bundle(self.app, "unnotarized")

    def test_cli_signature_must_verify(self):
        self.failed_signature = str(self.app / "Contents/Helpers/ato")
        with self.assertRaisesRegex(ValueError, "signature check failed"):
            distribution.inspect_bundle(self.app, "unnotarized")

    def test_rejects_mismatched_metadata_dirty_source_and_debug_builds(self):
        for key, value in (("CFBundleVersion", "3"), ("AtoSourceRevision", "b" * 40)):
            original = self.extension[key]
            self.extension[key] = value
            self.write_metadata()
            with self.subTest(key=key), self.assertRaisesRegex(ValueError, "mismatched"):
                distribution.read_metadata(self.app)
            self.extension[key] = original
        for key, value in (("AtoSourceDirty", True), ("AtoBuildConfiguration", "debug")):
            original = self.host[key]
            self.host[key] = self.extension[key] = value
            self.write_metadata()
            with self.subTest(key=key), self.assertRaises(ValueError):
                distribution.read_metadata(self.app)
            self.host[key] = self.extension[key] = original

    def test_requires_matching_update_configuration(self):
        for key, value in (("SUFeedURL", "https://example.com/appcast.xml"),
                           ("SUPublicEDKey", ""), ("SUEnableAutomaticChecks", False)):
            original = self.host.get(key)
            self.host[key] = value
            self.write_metadata()
            with self.subTest(key=key), self.assertRaisesRegex(ValueError, "Sparkle"):
                distribution.read_metadata(self.app)
            if original is None:
                self.host.pop(key)
            else:
                self.host[key] = original

    def test_sparkle_may_be_universal_but_must_include_the_host_architecture(self):
        self.assertEqual(distribution.inspect_bundle(self.app, "unnotarized")["architectures"], ["arm64"])
        self.sparkle_architecture_override = "x86_64"
        with self.assertRaisesRegex(ValueError, "Sparkle architecture"):
            distribution.inspect_bundle(self.app, "unnotarized")

    def test_requires_sparkle_code_and_host_linkage(self):
        self.missing_rpath = True
        with self.assertRaisesRegex(ValueError, "locate embedded Sparkle"):
            distribution.inspect_bundle(self.app, "unnotarized")
        self.missing_rpath = False
        self.missing_sparkle_link = True
        with self.assertRaisesRegex(ValueError, "does not link"):
            distribution.inspect_bundle(self.app, "unnotarized")
        self.missing_sparkle_link = False
        (self.app / "Contents/Frameworks/Sparkle.framework/Versions/Current/Updater.app/Contents/MacOS/Updater").unlink()
        with self.assertRaisesRegex(ValueError, "sparkle-updater"):
            distribution.inspect_bundle(self.app, "unnotarized")

    def test_notarized_mode_checks_the_sparkle_team_and_nested_signatures(self):
        self.developer_id()
        installer = str(self.app / "Contents/Frameworks/Sparkle.framework/Versions/Current/XPCServices/Installer.xpc")
        self.details_overrides[installer] = self.details.replace("TESTTEAM01", "OTHERTEAM1")
        with self.assertRaisesRegex(ValueError, "same developer team"):
            distribution.inspect_bundle(self.app, "notarized")


if __name__ == "__main__":
    unittest.main()

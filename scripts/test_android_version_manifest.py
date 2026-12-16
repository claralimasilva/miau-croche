import unittest
from android_version_manifest import APK, ROOT, create, published


class ManifestTests(unittest.TestCase):
    def test_create(self):
        data = create("v1.10.0", "Novidades", "A" * 64 + "  miau-croche.apk", 42)
        self.assertEqual(data["sha256"], "a" * 64)
        self.assertEqual(data["versionCode"], 42)
        self.assertEqual(data["apkUrl"], ROOT + "v1.10.0/" + APK)
        self.assertEqual(data["app"], "miau-croche")

    def test_invalid(self):
        for tag, checksum in [("v1.0.0-beta", "a" * 64), ("v1.0.0", "invalid")]:
            with self.assertRaises(ValueError):
                create(tag, "", checksum)

    def test_published(self):
        def release(tag, **kwargs):
            result = {"tag_name": tag, "published_at": "2026-01-01",
                      "assets": [{"name": name, "browser_download_url": ROOT + tag + "/" + name,
                                  "size": 12, "state": "uploaded"}
                                 for name in [APK, APK + ".sha256"]]}
            result.update(kwargs)
            return result
        self.assertEqual(published([[release("v1.9.0"), release("v1.10.0"),
                                     release("v2.0.0", draft=True),
                                     release("v3.0.0", prerelease=True),
                                     release("v4.0.0", assets=[])]])["tag_name"], "v1.10.0")
        with self.assertRaises(ValueError):
            published([[release("v2.0.0", assets=[])]])


if __name__ == "__main__":
    unittest.main()

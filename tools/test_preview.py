"""Exercise the exact preview download path without depending on the CDN."""
import hashlib
from io import BytesIO
from pathlib import Path
import tempfile
import unittest
from unittest.mock import patch

import preview


class IconTests(unittest.TestCase):
    def setUp(self):
        cache = tempfile.TemporaryDirectory()
        self.addCleanup(cache.cleanup)
        self.addCleanup(preview.icon.cache_clear)
        self.cache = Path(cache.name)
        self.good = b"reviewed artwork"
        self.name = "inv_misc_powder_purple"
        self.path = self.cache / (self.name + ".jpg")
        for mock in (patch.object(preview, "CACHE", self.cache),
                     patch.dict(preview.MANIFEST["sha256"], {self.name: hashlib.sha256(self.good).hexdigest()})):
            mock.start()
            self.addCleanup(mock.stop)

    @patch("preview.urlopen")
    def test_bad_origin_then_verified_mirror(self, get):
        get.side_effect = [BytesIO(b"wrong bytes"), TimeoutError(), BytesIO(self.good)]
        self.assertEqual(preview.icon(self.name).read_bytes(), self.good)
        self.assertEqual(len({call.args[0] for call in get.call_args_list}), 3)
        preview.icon.cache_clear()
        self.assertEqual(preview.icon(self.name), self.path)
        self.assertEqual(get.call_count, 3)

    @patch("preview.urlopen")
    def test_never_cache_a_mismatch(self, get):
        get.side_effect = lambda *args, **kwargs: BytesIO(b"unreviewed")
        with self.assertRaisesRegex(ValueError, self.name):
            preview.icon(self.name)
        self.assertFalse(self.path.exists())

    @patch("preview.urlopen")
    def test_bad_cache_is_not_trusted_or_silently_replaced(self, get):
        self.path.write_bytes(b"unexpected")
        with self.assertRaisesRegex(ValueError, self.name):
            preview.icon(self.name)
        get.assert_not_called()


if __name__ == "__main__":
    unittest.main()

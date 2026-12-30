"""Run with python3 -m unittest discover -s tests from the repository root."""
from pathlib import Path
import runpy
import unittest

calculate = runpy.run_path(str(Path("custom_components/readynas_nv/metrics.py")))["calculate"]
FIRST = dict(uptime=600, total=60000, busy=1200, wait=30, rx=100, tx=200, load100=12)
NEXT = dict(uptime=660, total=66000, busy=1800, wait=90, rx=61540, tx=123080,
            load100=25, health_time=630, fan=1800, volume_ok=1, redundant=1,
            disk1_ok=0, disk1_temp=28, capacity=8*2**30, used=2**30, available=7*2**30)


class MetricsTests(unittest.TestCase):
    def test_intervals(self):
        values = calculate(NEXT, FIRST)
        self.assertEqual((values["cpu"], values["iowait"]), (10, 1))
        self.assertEqual((values["rx_rate"], values["tx_rate"]), (1, 2))
        self.assertEqual(values["usage"], 12.5)
        self.assertEqual(values["available"], 7)

    def test_reset(self):
        for current, previous in [(FIRST, None), (FIRST, NEXT), (NEXT, NEXT)]:
            self.assertNotIn("cpu", calculate(current, previous))
        self.assertNotIn("rx_rate", calculate(dict(NEXT, rx=0), FIRST))

    def test_health(self):
        values = calculate(NEXT, FIRST)
        self.assertEqual(values["health_age"], 30)
        self.assertEqual(values["volume_ok"], "OK")
        self.assertEqual(values["disk1_ok"], "Check FrontView")
        stale = calculate(dict(NEXT, uptime=1600), None)
        for key in ("volume_ok", "fan", "disk1_temp", "redundant"):
            self.assertNotIn(key, stale)

    def test_inventory(self):
        values = calculate(dict(NEXT, music_files=25, music_bytes=2**30), None)
        self.assertEqual(values["music_bytes"], 1)
        self.assertEqual(values["music_files"], 25)

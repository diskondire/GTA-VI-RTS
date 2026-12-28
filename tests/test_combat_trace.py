"""Synthetic captures only. No real logs or temporary files."""

from contextlib import redirect_stderr, redirect_stdout
from io import StringIO
from pathlib import Path
import sys
import unittest
from unittest.mock import patch

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "tools"))
import combat_trace


def trace(*rows):
    return "".join("prefix [RTS Trace] " + row + "\n" for row in rows)


SAMPLE = ("sample t=37.15 id=22 s=1 p=1.1,2.3,3.2 f=0.01,-1.00 v=1.7 hp=140 "
          "o=AttackMove m=1 a=31 n=0 b=31 q=0.0,3.2,3.0 d=1.4 c=.9 l=1 k=0 "
          "w=3 g=1 ammo=24 x=0 y=0 z=0")
INCIDENT = "incident t=37.15 id=22 peer=31 kind=overrun since=36.8"


class CombatTraceTests(unittest.TestCase):
    def cli(self, data, *args):
        out, err = StringIO(), StringIO()
        with patch("sys.stdin", StringIO(data)), redirect_stdout(out), redirect_stderr(err):
            try:
                code = combat_trace.main(args)
            except SystemExit as exc:
                code = exc.code
        return code, out.getvalue(), err.getvalue()

    def test_last_capture_only_with_mixed_compact_and_full_samples(self):
        first = trace("start v=1 t=0", "sample t=1 id=51 x=1", "end t=2 samples=1")
        data = first + "unrelated private line\n" + trace(
            "start v=1 t=35.2", SAMPLE, INCIDENT,
            "sample t=38 id=31 target=22 native=22 peer=22 shot=1 weapon=3 ammo=2",
            "sample t=39 id=22 target=0 native=? shot=0 weapon=3 ammo=20 hp=130",
            "end t=45.1 samples=3 incidents=1")
        code, out, err = self.cli(data, "-", "--actor", "22")
        self.assertEqual((code, err), (0, ""))
        self.assertIn("35.2 to 45.1 s | closed", out)
        self.assertIn("samples 3 | actors 2 | assigned samples 2 | shooting samples 1", out)
        self.assertIn("same-weapon ammo decreases 1", out)
        self.assertIn("overrun=1", out)
        self.assertEqual(out.count("id=22 "), 2)
        self.assertNotIn("id=31 ", out)
        self.assertNotIn("id=51", out)
        self.assertIn("pos=1.1,2.3,3.2 dir=0.01,-1.00 speed=1.7 peer=31 peerPos=0.0,3.2,3.0", out)
        self.assertIn("d=1.4 facingDot=.9 los=1 order=AttackMove move=1 assigned=31 native=0", out)
        self.assertIn("combat=0 weapon=3 drawn=1 shot=0 ammo=24 reload=0 down=0 hp=140", out)
        self.assertIn("assigned=0 native=?", out)
        self.assertNotIn("damage", out.lower())

    def test_fire_modes_and_permission_are_typed_and_optional(self):
        for mode, permitted in (("W", "1"), ("R", "0"), ("H", "0"), ("R", "1")):
            data = trace("start t=35", SAMPLE + f" e={mode} j={permitted}", SAMPLE)
            code, out, _ = self.cli(data, "--actor", "22")
            self.assertEqual(code, 0)
            self.assertIn(f"mode={mode} permitted={permitted}", out)
            self.assertIn("mode=? permitted=?", out)
        for token in ("e=never", "j=2", "e=R mode=H", "e=0xDEAD"):
            with self.assertRaises(ValueError):
                combat_trace.parse("sample", ("t=1 id=2 " + token).split())

    def test_incident_list_and_recorder_fault(self):
        data = trace("start t=35", SAMPLE, INCIDENT,
                     "end t=38 samples=1 incidents=1 skipped=2 reason=fault")
        code, out, _ = self.cli(data, "--list")
        self.assertEqual(code, 0)
        self.assertIn("partial (recorder stopped on fault)", out)
        self.assertIn("skipped probes 2", out)
        self.assertIn("#1 overrun id=22 peer=31 since=36.8 t=37.15", out)

    def test_incident_index_filters_time_and_participants(self):
        data = trace("start t=0", "incident t=1 id=3 kind=quiet", "sample t=34.79 id=22",
                     "sample t=34.8 id=31", SAMPLE, INCIDENT, "sample t=38 id=65",
                     "sample t=39.15 id=22", "sample t=39.16 id=31")
        code, out, _ = self.cli(data, "--incident", "2")
        self.assertEqual(code, 0)
        self.assertIn("quiet=1 overrun=1", out)
        self.assertIn("Incident #2 overrun id=22 peer=31", out)
        self.assertIn("t=34.8 id=31", out)
        self.assertIn("t=39.15 id=22", out)
        self.assertEqual(out.count("pos="), 3)
        self.assertNotIn("id=65", out)
        for args in [("--incident", "0"), ("--incident", "3"), ("--actor", "35")]:
            self.assertEqual(self.cli(data, *args)[0], 1)
        self.assertEqual(self.cli(data, "--actor", "22", "--incident", "1")[0], 2)

    def test_partial_capture_boundaries_and_unknowns(self):
        data = trace("start t=1", "sample t=2 id=22 w=3 ammo=100", "start t=35", SAMPLE)
        _, out, _ = self.cli(data)
        self.assertIn("partial (missing end)", out)
        self.assertIn("same-weapon ammo decreases 0", out)
        data = trace(SAMPLE, "sample t=38 id=22 w=3 ammo=? x=?",
                     "sample t=39 id=22 w=3 ammo=12", "sample t=40 id=22 w=2 ammo=1",
                     "end t=45 samples=5 incidents=1")
        _, out, _ = self.cli(data)
        self.assertIn("missing start", out)
        self.assertIn("end reported 5 samples", out)
        self.assertIn("end reported 1 incidents", out)
        self.assertIn("same-weapon ammo decreases 0", out)
        self.assertEqual(self.cli("no records\n" + trace("sample missing"))[0], 1)

    def test_truncated_trailer_cannot_report_closed(self):
        _, out, _ = self.cli(trace("start t=0", SAMPLE, "end t=40"))
        self.assertIn("partial (missing samples count, missing incidents count)", out)

    def test_malformed_rows_and_handles_are_never_echoed(self):
        secret = "0xAABBCCDDEEFF0011"
        data = secret + trace("start t=35", SAMPLE + " handle=" + secret,
                              "sample t=38 id=22 n=" + secret, "sample t=39 id=22 x=1 shot=1",
                              "sample t=40 id=22 hp=", "incident t=41 id=22 kind=" + secret,
                              "end t=44 samples=5 incidents=1")
        code, out, err = self.cli(data, "--actor", "22")
        self.assertEqual(code, 0)
        self.assertIn("4 malformed records", out)
        self.assertNotIn(secret, out + err)
        self.assertEqual(out.count("pos="), 1)

    def test_file_input_and_errors_without_disk_io(self):
        with patch("builtins.open", return_value=StringIO(trace(SAMPLE))) as read:
            self.assertEqual(self.cli("", "local.log")[0], 0)
            read.assert_called_once_with("local.log", encoding="utf-8-sig", errors="replace")
        with patch("builtins.open", side_effect=OSError("private path")) as read:
            code, _, err = self.cli("", "not-readable.log")
            self.assertEqual(code, 2)
            self.assertNotIn("private path", err)
            self.assertEqual(self.cli("", "//remote/log")[0], 2)
            self.assertEqual(read.call_count, 1)


if __name__ == "__main__":
    unittest.main()

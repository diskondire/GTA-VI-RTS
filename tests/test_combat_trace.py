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
    def test_profile_is_limited_to_the_selected_actor(self):
        data = trace("start t=1", SAMPLE,
                     "profile t=37.15 id=22 role=2 variant=1 personality=3456789123 cop=1",
                     "profile t=37.16 id=23 role=2 variant=2 personality=300 cop=1",
                     "end t=38 samples=1 incidents=0 skipped=0 reason=reset")
        code, out, _ = self.cli(data, "--actor", "22")
        self.assertEqual(code, 0)
        self.assertIn("Profile id=22 role=2 variant=1 personality=3456789123 cop=1", out)
        self.assertNotIn("personality=300", out)

    def test_model_indices_are_typed_and_optional(self):
        row = combat_trace.last_capture(trace("start t=1", SAMPLE + " r=3 i=2").splitlines())["samples"][0]
        self.assertEqual((row["role"], row["variant"]), ("3", "2"))
        old = combat_trace.last_capture(trace("start t=1", SAMPLE).splitlines())["samples"][0]
        self.assertNotIn("variant", old)
        invalid = combat_trace.last_capture(trace("start t=1", SAMPLE + " i=0x1234").splitlines())
        self.assertEqual(invalid["invalid"], 1)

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

    def test_stationary_silence_context_excludes_peer_and_unknown_observations(self):
        for kind in ("stationary", "hurtquiet"):
            data = trace("start t=10", "sample t=10.5 id=22 l=1 k=1 hp=150",
                         "sample t=11 id=22 l=0 k=0 hp=120", "sample t=11.5 id=22 l=1 k=?",
                         "sample t=12 id=31 l=1 k=1", "sample t=12.5 id=22 l=? k=?",
                         "sample t=13 id=22 l=0 k=0 hp=120",
                         f"incident t=13 id=22 peer=31 kind={kind} since=11",
                         "sample t=13.5 id=22 l=1 k=1", "end t=14 samples=7 incidents=1")
            code, out, err = self.cli(data, "--incident", "1")
            self.assertEqual((code, err), (0, ""))
            self.assertIn(f"Incident #1 {kind} id=22 peer=31", out)
            self.assertIn("Review window 2.00 s | actor samples 4 | clear sight 1/3 known | "
                          "native combat 0/2 known", out)
            if kind == "hurtquiet":
                self.assertIn("The shooter is unknown", out)
            else:
                self.assertIn("no observed native combat against that peer", out)
            self.assertIn("t=10.5 id=22", out)
            self.assertIn("t=13.5 id=22", out)
            self.assertIn("t=12 id=31", out)
            self.assertIn(f"#1 {kind} id=22", self.cli(data, "--list")[1])

    def test_incomplete_quiet_window_does_not_infer_measurements(self):
        for since in ("?", "50"):
            data = trace(SAMPLE, f"incident t=37.15 id=22 peer=31 kind=hurtquiet since={since}")
            code, out, _ = self.cli(data, "--incident", "1")
            self.assertEqual(code, 0)
            self.assertIn("The shooter is unknown", out)
            self.assertNotIn("Review window", out)

    def test_silent_native_turn_does_not_attribute_a_shot_or_hp_loss(self):
        data = trace("start t=1", "sample t=2 id=8 l=1 k=1 hp=150 v=2.5",
                     "sample t=3 id=8 l=1 k=1", "sample t=4 id=8 l=0 k=1",
                     "sample t=5 id=8 l=0 k=1 hp=150 v=2.4",
                     "incident t=5 id=8 peer=9 kind=silentturn since=2",
                     "sample t=5.3 id=8 hp=80", "end t=6 samples=5 incidents=1")
        code, out, _ = self.cli(data, "--incident", "1")
        self.assertEqual(code, 0)
        self.assertIn("silentturn id=8 peer=9", out)
        self.assertIn("Native combat stayed active", out)
        self.assertIn("clear sight 2/4 known | native combat 4/4 known", out)
        self.assertNotIn("after observed HP loss", out)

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

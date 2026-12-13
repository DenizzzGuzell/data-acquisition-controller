"""Host-side contract tests. All simulator arguments are intercepted."""
import contextlib
import io
import os
import unittest
from unittest.mock import patch

import daq
import plan


class AutomationTests(unittest.TestCase):
    def test_traceability(self):
        rows = plan.validate()
        self.assertEqual(20, len(rows))
        self.assertEqual(18, sum(r["profile"] == "both" for r in rows))

    def test_bad_link_is_rejected(self):
        original = plan.read_csv

        def broken(name):
            rows = original(name)
            if name == "traceability.csv":
                rows[0]["coverage"] += " COV-999"
            return rows

        with patch.object(plan, "read_csv", broken), self.assertRaises(ValueError):
            plan.validate()

    def test_transcript(self):
        text = ("UVM_INFO test [DAQ_END] daq_capture_test completed\n"
                "UVM_ERROR :    0\nUVM_FATAL :    0\n")
        daq.check_log(text, "daq_capture_test")
        for corrupt in (text * 2, text.split("UVM_FATAL")[0], text.replace("0", "1"),
                        text + "xmsim: *E,ASRTST\n", text + "Assertion failed\n",
                        text.replace("daq_capture_test", "daq_service_test")):
            with self.assertRaises(ValueError):
                daq.check_log(corrupt, "daq_capture_test")

    def preview(self, target, **options):
        env = dict(DRY_RUN="1", UVM_HOME="/example/uvm", **options)
        with patch.dict(os.environ, env, clear=True), patch.object(daq, "dispatch") as build, \
                patch.object(daq, "record") as run, patch.object(daq.subprocess, "run") as exe, \
                contextlib.redirect_stdout(io.StringIO()):
            daq.run_suite(target, plan.validate(), "2")
            exe.assert_not_called()
            return build.call_args_list, run.call_args_list

    def test_cadence_matrix(self):
        builds, runs = self.preview("regress-xrun", SEEDS="17,83", COV="1")
        self.assertEqual((0, 40), (len(builds), len(runs)))
        args = runs[0][0][0]
        self.assertIn("+define+DAQ_UVM12", args)
        self.assertIn("-coverage", args)
        self.assertIn("-svseed", args)
        self.assertIn("+incdir+" + str(plan.ROOT / "tb"), args)
        self.assertEqual(40, len({call[0][1] for call in runs}))

    def test_portable_matrix(self):
        builds, runs = self.preview("regress-verilator")
        self.assertEqual((1, 18), (len(builds), len(runs)))
        self.assertIn("+define+DAQ_PORTABLE", builds[0][0][0])
        for invalid in (dict(TEST="daq_counter_boundary_test"), dict(TEST="daq_backdoor_test"),
                        dict(COV="1"), dict(SEEDS="17,17"), dict(ITERS="0")):
            with self.assertRaises(ValueError):
                self.preview("verilator", **invalid)


if __name__ == "__main__":
    unittest.main()

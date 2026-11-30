import unittest
import json
import os
import subprocess
import sys
import tempfile
from datetime import datetime, timezone, timedelta
from pathlib import Path
from backend.live_scheduler import reconcile
from backend.state_manager import pending_notifications
from backend.video_monitor import update_videos
from backend.timezone_manager import parse_utc, format_local, scheduled_timezone_times

class ConfigurationTests(unittest.TestCase):
    def run_config(self, state_home, key, value):
        env = dict(os.environ, XDG_STATE_HOME=str(state_home))
        return subprocess.run([sys.executable, "-m", "backend.configure", key, value],
                              cwd=Path(__file__).resolve().parents[1], env=env,
                              capture_output=True, text=True)

    def test_settings_controls_persist_all_supported_preferences(self):
        with tempfile.TemporaryDirectory() as temp:
            values = {"monitorLives":"false", "monitorVideos":"true", "intervalSeconds":"630",
                      "referenceTimezone":"America/Belem", "autoRotate":"false", "rotationSpeed":"7",
                      "initialZoom":"1.4", "animationsEnabled":"false", "glassOpacity":"0.85"}
            for key, value in values.items():
                result = self.run_config(temp, key, value)
                self.assertEqual(result.returncode, 0, (key, result.stderr))
            actual = json.loads((Path(temp) / "isadora-radar" / "settings.json").read_text())
            self.assertEqual(actual, {"monitorLives":False, "monitorVideos":True, "intervalSeconds":630,
                                      "referenceTimezone":"America/Belem", "autoRotate":False,
                                      "rotationSpeed":7, "initialZoom":1.4,
                                      "animationsEnabled":False, "glassOpacity":0.85})

    def test_invalid_visual_settings_are_rejected(self):
        with tempfile.TemporaryDirectory() as temp:
            self.assertEqual(self.run_config(temp, "initialZoom", "3").returncode, 2)
            self.assertEqual(self.run_config(temp, "glassOpacity", "0.2").returncode, 2)
            self.assertFalse((Path(temp) / "isadora-radar" / "settings.json").exists())

class VideoTests(unittest.TestCase):
    def test_first_run_is_baseline(self):
        ids, notes, initialized = update_videos([{"id":"a"}], [], False)
        self.assertEqual(ids, ["a"]); self.assertEqual(notes, []); self.assertTrue(initialized)
    def test_new_video_notifies_once(self):
        item = {"id":"b","title":"ISA","url":"https://www.youtube.com/watch?v=b","thumbnail":"https://i.ytimg.com/vi/b/hqdefault.jpg"}
        ids, notes, _ = update_videos([item], ["a"], True)
        self.assertEqual(len(notes), 1); self.assertIn("ANUNCIO DA ISINHA: NOVO VIDEO: ISA", notes[0]["message"])
        self.assertEqual(notes[0]["thumbnail"], item["thumbnail"])
        self.assertEqual(update_videos([item], ids, True)[1], [])

class LiveTests(unittest.TestCase):
    def test_each_prestart_alert_crossing_emits_the_exact_message_once(self):
        thresholds = [
            (7200, "A ISA FALA: FALTA 2 HORAS PRA LIVE"),
            (3600, "A ISA FALA: FALTA 1 HORA PRA LIVE"),
            (1800, "A ISA FALA: FALTA 30 MINUTOS PRA LIVE"),
            (900, "A ISA FALA: FALTA 15 MINUTOS PRA LIVE"),
            (300, "A ISA FALA: FALTA 5 MINUTOS PRA LIVE"),
        ]
        base = datetime(2026, 1, 1, tzinfo=timezone.utc)
        for threshold, message in thresholds:
            with self.subTest(threshold=threshold):
                live = {"id":"x", "title":"Live", "url":"https://www.youtube.com/watch?v=x",
                        "scheduledStartTime":(base + timedelta(seconds=threshold + 1)).isoformat()}
                initial, _ = reconcile([live], {}, base)
                _, notices = reconcile([live], initial, base + timedelta(seconds=2))
                self.assertEqual([n["message"] for n in notices], [message])

    def test_new_schedule_marks_old_thresholds_missed(self):
        now = datetime(2026,1,1,tzinfo=timezone.utc)
        live = {"id":"x","title":"Live","url":"https://www.youtube.com/watch?v=x","scheduledStartTime":(now+timedelta(minutes=10)).isoformat()}
        result, notices = reconcile([live], {}, now)
        self.assertEqual(notices, [])
        self.assertTrue(result["lives"]["x"]["sent"]["7200"])
    def test_no_duplicate_for_same_threshold(self):
        now = datetime(2026,1,1,tzinfo=timezone.utc)
        live = {"id":"x","title":"Live","url":"https://www.youtube.com/watch?v=x","scheduledStartTime":(now+timedelta(hours=3)).isoformat()}
        a, _ = reconcile([live], {}, now+timedelta(minutes=59))
        previous = a
        b, _ = reconcile([live], previous, now+timedelta(minutes=61))
        self.assertFalse(any(x["id"].endswith(":7200") for x in reconcile([live], b, now+timedelta(minutes=62))[1]))
    def test_alerts_crossed_during_long_offline_gap_are_not_replayed(self):
        now=datetime(2026,1,1,tzinfo=timezone.utc)
        live={"id":"x","title":"Live","url":"https://www.youtube.com/watch?v=x","scheduledStartTime":(now+timedelta(hours=3)).isoformat()}
        state,_=reconcile([live],{},now)
        result,notes=reconcile([live],state,now+timedelta(hours=2,minutes=59),max_live_gap=600)
        # 2h was crossed between polls, but the 2h59 gap must not replay it.
        self.assertEqual(notes,[])
    def test_reagendamento_resets_threshold_state(self):
        now = datetime(2026,1,1,tzinfo=timezone.utc)
        old = {"id":"x","title":"Live","url":"https://www.youtube.com/watch?v=x","scheduledStartTime":(now+timedelta(hours=3)).isoformat()}
        state, _ = reconcile([old], {}, now)
        changed = dict(old, scheduledStartTime=(now+timedelta(days=1)).isoformat())
        new, notices = reconcile([changed], {"lives":state["lives"]}, now)
        self.assertEqual(notices, []); self.assertNotIn("7200", new["lives"]["x"]["sent"])
    def test_reagendamento_does_not_replay_crossed_alerts(self):
        now=datetime(2026,1,1,tzinfo=timezone.utc)
        old={"id":"x","title":"Live","url":"https://www.youtube.com/watch?v=x","scheduledStartTime":(now+timedelta(hours=3)).isoformat()}
        state,_=reconcile([old],{},now)
        shifted=dict(old,scheduledStartTime=(now+timedelta(hours=1)).isoformat())
        result,notices=reconcile([shifted],state,now+timedelta(seconds=1))
        self.assertEqual(notices,[])
    def test_live_seen_for_first_time_does_not_simulate_start(self):
        live={"id":"x","title":"Live","url":"https://www.youtube.com/watch?v=x","isLive":True}
        state, notices = reconcile([live], {})
        self.assertEqual(notices, [])
    def test_observed_upcoming_transition_sends_start_once(self):
        now=datetime(2026,1,1,tzinfo=timezone.utc)
        scheduled={"id":"x","title":"Live","url":"https://www.youtube.com/watch?v=x","scheduledStartTime":(now+timedelta(minutes=1)).isoformat()}
        prior,_=reconcile([scheduled],{},now)
        live=dict(scheduled,isLive=True)
        state, notices = reconcile([live], prior, now+timedelta(seconds=90))
        self.assertEqual(notices[0]["message"], "A ISA TÁ AO VIVO!")
        self.assertEqual(reconcile([live], state, now+timedelta(seconds=91))[1], [])
    def test_live_transition_after_scheduled_time_is_still_observed(self):
        now=datetime(2026,1,1,tzinfo=timezone.utc)
        scheduled={"id":"x","title":"Live","url":"https://www.youtube.com/watch?v=x","scheduledStartTime":(now+timedelta(seconds=1)).isoformat()}
        waiting,_=reconcile([scheduled],{},now)
        waiting,_=reconcile([scheduled],waiting,now+timedelta(seconds=2))
        self.assertEqual(waiting["lives"]["x"]["status"],"awaiting_live")
        live=dict(scheduled,isLive=True)
        _,notices=reconcile([live],waiting,now+timedelta(seconds=3))
        self.assertEqual([n["message"] for n in notices],["A ISA TÁ AO VIVO!"])
    def test_cancelled_removed_from_active_list(self):
        now=datetime(2026,1,1,tzinfo=timezone.utc)
        old={"x":{"id":"x","status":"upcoming","scheduledStartTime":"2026-01-02T00:00:00+00:00"}}
        result,_=reconcile([], {"lives":old}, now)
        self.assertEqual(result["lives"]["x"]["status"], "cancelled")
    def test_threshold_crossing_alerts_once(self):
        now=datetime(2026,1,1,tzinfo=timezone.utc)
        live={"id":"x","title":"Live","url":"https://www.youtube.com/watch?v=x","scheduledStartTime":(now+timedelta(hours=3)).isoformat()}
        state,_=reconcile([live],{},now+timedelta(minutes=59))
        at_two_hours=now+timedelta(minutes=61)
        state,notes=reconcile([live],state,at_two_hours)
        self.assertEqual([n["message"] for n in notes],["A ISA FALA: FALTA 2 HORAS PRA LIVE"])
        self.assertEqual(reconcile([live],state,at_two_hours+timedelta(seconds=1))[1],[])
    def test_startup_inside_five_minute_window_sends_only_start(self):
        now=datetime(2026,1,1,tzinfo=timezone.utc)
        live={"id":"x","title":"Live","url":"https://www.youtube.com/watch?v=x","scheduledStartTime":(now+timedelta(minutes=3)).isoformat()}
        state,notes=reconcile([live],{},now)
        self.assertEqual(notes,[])
        self.assertTrue(state["lives"]["x"]["sent"]["300"])

class TimeTests(unittest.TestCase):
    def test_utc_to_user_zone(self):
        self.assertEqual(parse_utc("2026-01-01T12:00:00Z").hour,12)
        self.assertIn("-03:00",format_local("2026-01-01T12:00:00Z","America/Belem"))
    def test_live_start_time_is_projected_to_timezone_reference_cities(self):
        clocks = scheduled_timezone_times("2026-01-01T12:00:00Z")
        times = {item["timezone"]: item["localTime"] for item in clocks}
        self.assertGreaterEqual(len(clocks), 60)
        self.assertEqual(times["America/Belem"], "09:00")
        self.assertEqual(times["Europe/London"], "12:00")
        self.assertEqual(times["Asia/Tokyo"], "21:00")

class NotificationTests(unittest.TestCase):
    def test_pending_queue_deduplicates_without_dropping_old_notices(self):
        existing = [{"id":f"video:{i}", "createdAt":f"2026-01-{i%28+1:02d}T00:00:00Z"} for i in range(150)]
        repeated = [dict(existing[0], title="updated")]
        pending = pending_notifications(existing, repeated, {"video:1"})
        self.assertEqual(len(pending), 149)
        self.assertEqual(len({n["id"] for n in pending}), 149)
        self.assertNotIn("video:1", {n["id"] for n in pending})

    def test_manual_dismissal_removes_notice_and_persists_id(self):
        notice_id = "live:test:300"
        with tempfile.TemporaryDirectory() as temp:
            state = Path(temp) / "isadora-radar"
            state.mkdir()
            (state / "notifications.json").write_text(json.dumps([{"id": notice_id}]))
            env = dict(os.environ, XDG_STATE_HOME=temp)
            dismiss_script = Path(__file__).resolve().parents[1] / "backend" / "dismiss.py"
            subprocess.run([sys.executable, str(dismiss_script), notice_id], env=env, check=True)
            self.assertEqual(json.loads((state / "notifications.json").read_text()), [])
            self.assertEqual(json.loads((state / "dismissed.json").read_text()), [notice_id])
            history = json.loads((state / "history.json").read_text())
            self.assertEqual(history[0]["id"], notice_id)
            self.assertTrue(history[0]["dismissedAt"])

    def test_dismissing_one_notice_keeps_other_notice_pending(self):
        closed_id = "video:test-closed"
        remaining_id = "live:test-stays"
        with tempfile.TemporaryDirectory() as temp:
            state = Path(temp) / "isadora-radar"
            state.mkdir()
            notices = [{"id": closed_id}, {"id": remaining_id}]
            (state / "notifications.json").write_text(json.dumps(notices))
            env = dict(os.environ, XDG_STATE_HOME=temp)
            dismiss_script = Path(__file__).resolve().parents[1] / "backend" / "dismiss.py"
            subprocess.run([sys.executable, str(dismiss_script), closed_id], env=env, check=True)
            pending = json.loads((state / "notifications.json").read_text())
            self.assertEqual([n["id"] for n in pending], [remaining_id])

if __name__ == "__main__": unittest.main()

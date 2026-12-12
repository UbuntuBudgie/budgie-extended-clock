// SPDX-License-Identifier: GPL-2.0-or-later

/* Decides when alarms and timers ring. One timeout to the soonest one,
 * recomputed whenever alarms.ini changes; after a suspend, anything that
 * came due in the last 15 minutes still rings. */

namespace ExtendedClock {

    public class AlarmEngine : Object {
        private const int64 MISSED_GRACE = 15 * 60;

        public signal void started (Alarm a);
        public signal void stopped (string id);
        public signal void ringing_changed ();

        private Config cfg;
        private AlarmStore store;
        private Ringer ringer = new Ringer ();

        /* unix times, by alarm id */
        private HashTable<string, int64?> next_due = new HashTable<string, int64?> (str_hash, str_equal);
        private HashTable<string, int64?> snoozed = new HashTable<string, int64?> (str_hash, str_equal);
        private GenericArray<string> ringing = new GenericArray<string> ();
        private uint wake_id = 0;
        private uint auto_stop_id = 0;
        private uint test_id = 0;

        public AlarmEngine (Config cfg, AlarmStore store) {
            this.cfg = cfg;
            this.store = store;
            store.changed.connect (on_store_changed);
            reschedule ();
        }

        public string[] ringing_ids () { return ringing.data; }
        public bool busy () { return ringing.length > 0 || snoozed.length > 0 || test_id != 0; }

        private bool is_ringing (string id) { return ringing.find_with_equal_func (id, str_equal); }

        private static int64 now_unix () { return new DateTime.now_utc ().to_unix (); }

        private void on_store_changed () {
            /* an alarm deleted or switched off while ringing stops ringing */
            string[] now_ringing = ringing.data;   /* a copy: finish () edits the array */
            foreach (var id in now_ringing) {
                var a = store.find (id);
                if (a == null || (!a.enabled && a.repeats ())) finish (id, false);
            }
            snoozed.foreach_remove ((id) => store.find (id) == null);
            reschedule ();
        }

        /* Ring whatever is due, then plan the next wake-up. Call on resume
         * too: next_due still holds the times from before the suspend. */
        public void check () {
            int64 now = now_unix ();
            string[] due = {};
            string[] missed = {};
            next_due.foreach ((id, t) => {
                if (t > now) return;
                if (now - t <= MISSED_GRACE) due += id; else missed += id;
            });
            foreach (var id in missed) {
                /* too late to be useful: treat as rung and dismissed */
                var a = store.find (id);
                snoozed.remove (id);
                if (a == null) continue;
                if (a.is_timer ()) store.remove (id);
                else if (!a.repeats ()) a.enabled = false;
            }
            foreach (var id in due) ring (id);
            reschedule ();
        }

        public void reschedule () {
            next_due.remove_all ();
            var now = new DateTime.now_local ();
            store.alarms.foreach ((id, a) => {
                if (is_ringing (id)) return;
                var snooze = snoozed.lookup (id);
                if (snooze != null) { next_due.insert (id, snooze); return; }
                var t = a.next_after (now);
                if (t != null) next_due.insert (id, t.to_unix ());
            });

            Timers.cancel (ref wake_id);
            int64 soonest = int64.MAX;
            next_due.foreach ((id, t) => { if (t < soonest) soonest = t; });
            if (soonest == int64.MAX) return;
            /* never sleep longer than a minute, in case the clock is changed */
            int64 wait_ms = ((soonest * TimeSpan.SECOND - get_real_time ()) / 1000).clamp (0, 60000);
            wake_id = Timeout.add ((uint) wait_ms + 5, () => { wake_id = 0; check (); return Source.REMOVE; });
        }

        private void ring (string id) {
            var a = store.find (id);
            if (a == null) return;
            snoozed.remove (id);
            if (is_ringing (id)) return;
            ringing.add (id);
            /* one-off alarms and timers switch themselves off once they ring */
            if (!a.repeats ()) a.enabled = false;

            if (ringing.length == 1) {
                var wanted = a.sound != "" ? a.sound : (a.is_timer () ? cfg.timer_sound : cfg.alarm_sound);
                ringer.start (Sounds.resolve (wanted, a.is_timer ()), cfg.fade_in_seconds, cfg.pause_media);
            }
            Timers.cancel (ref auto_stop_id);
            auto_stop_id = Timeout.add_seconds ((uint) int.max (1, cfg.ring_minutes) * 60, () => {
                auto_stop_id = 0;
                string[] all = ringing.data;   /* a copy, as above */
                foreach (var r in all) dismiss (r);
                return Source.REMOVE;
            });
            started (a);
            ringing_changed ();
        }

        /* a few seconds of the sound, at full volume, unless something is ringing */
        public void test_sound (string path) {
            if (ringing.length > 0) return;
            ringer.start (Sounds.resolve (path != "" ? path : cfg.alarm_sound), 0, false);
            Timers.cancel (ref test_id);
            test_id = Timeout.add_seconds (4, () => {
                test_id = 0;
                if (ringing.length == 0) ringer.stop ();
                ringing_changed ();   /* lets the service notice it may be idle */
                return Source.REMOVE;
            });
        }

        public void snooze (string id) {
            if (!is_ringing (id)) return;
            snoozed.insert (id, now_unix () + int.max (1, cfg.snooze_minutes) * 60);
            finish (id, true);
        }

        public void dismiss (string id) {
            snoozed.remove (id);
            finish (id, true);
            var a = store.find (id);
            if (a != null && a.is_timer ()) store.remove (id);
        }

        private void finish (string id, bool plan) {
            uint idx;
            if (ringing.find_with_equal_func (id, str_equal, out idx)) ringing.remove_index (idx);
            if (ringing.length == 0) {
                ringer.stop ();
                Timers.cancel (ref auto_stop_id);
            }
            stopped (id);
            ringing_changed ();
            if (plan) reschedule ();
        }
    }
}

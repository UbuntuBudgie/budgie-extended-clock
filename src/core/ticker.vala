// SPDX-License-Identifier: GPL-2.0-or-later

/* Fires right after each minute (or second) turns over, and again on resume
 * from suspend, when timers have been frozen. */

namespace ExtendedClock {

    [DBus (name = "org.freedesktop.login1.Manager")]
    public interface Login1Manager : Object {
        public signal void prepare_for_sleep (bool start);
    }

    namespace Timers {
        /* remove a pending GLib source, if any, and forget its id */
        public void cancel (ref uint id) {
            if (id != 0) {
                Source.remove (id);
                id = 0;
            }
        }
    }

    /* One logind proxy per process, shared by every ticker */
    internal class SleepWatch : Object {
        public signal void resumed ();

        private Login1Manager? login1 = null;
        private static SleepWatch? instance = null;

        public static SleepWatch get_default () {
            if (instance == null) instance = new SleepWatch ();
            return instance;
        }

        private SleepWatch () {
            Bus.get_proxy.begin<Login1Manager> (BusType.SYSTEM, "org.freedesktop.login1",
                                                "/org/freedesktop/login1", 0, null, (o, res) => {
                try {
                    login1 = Bus.get_proxy.end<Login1Manager> (res);
                    login1.prepare_for_sleep.connect ((start) => { if (!start) resumed (); });
                } catch (Error e) {
                    debug ("logind not available: %s", e.message);
                }
            });
        }
    }

    public class Ticker : Object {
        public bool seconds { get; set; default = false; }
        public signal void tick ();
        /* after resume, before the tick */
        public signal void resumed ();

        private uint tick_id = 0;
        private bool running = false;

        public Ticker (bool seconds, bool start = true) {
            this.seconds = seconds;
            notify["seconds"].connect (schedule);
            /* a method, so it is dropped when the ticker goes */
            SleepWatch.get_default ().resumed.connect (on_resume);
            if (start) this.start ();
        }

        private void on_resume () {
            if (!running) return;
            resumed ();
            fire ();
        }

        /* tick now and restart the schedule */
        public void fire () {
            tick ();
            schedule ();
        }

        public void start () {
            running = true;
            schedule ();
        }

        /* The pending timeout keeps the ticker alive; owners that go away
         * (a removed applet) must stop it. */
        public void stop () {
            running = false;
            Timers.cancel (ref tick_id);
        }

        private void schedule () {
            Timers.cancel (ref tick_id);
            if (!running) return;
            int64 period = seconds ? TimeSpan.SECOND : TimeSpan.MINUTE;
            int64 wait_ms = (period - get_real_time () % period) / 1000 + 15;
            tick_id = Timeout.add ((uint) wait_ms, () => {
                tick_id = 0;
                fire ();
                return Source.REMOVE;
            });
        }
    }
}

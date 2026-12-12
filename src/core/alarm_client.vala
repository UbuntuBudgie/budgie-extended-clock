// SPDX-License-Identifier: GPL-2.0-or-later

/* The panel side's view of the service: which alarms are ringing, and
 * snooze/dismiss. Follows the service as it starts and stops.
 *
 * Every call is asynchronous: this runs inside budgie-panel, which must
 * never wait on the service. */

namespace ExtendedClock {

    public class AlarmClient : Object {
        private const string IFACE = "io.github.BudgieExtendedClock.Alarms";

        public signal void ringing_changed ();

        private DBusConnection? conn = null;
        private bool service_up = false;
        /* calls waiting for the service to start */
        private string[] pending_tests = {};
        private GenericSet<string> ringing = new GenericSet<string> (str_hash, str_equal);

        private static AlarmClient? instance = null;

        public static AlarmClient get_default () {
            if (instance == null) instance = new AlarmClient ();
            return instance;
        }

        private AlarmClient () {
            Bus.get.begin (BusType.SESSION, null, (o, res) => {
                try {
                    conn = Bus.get.end (res);
                } catch (Error e) {
                    warning ("Extended Clock: no session bus: %s", e.message);
                    return;
                }
                conn.signal_subscribe (APP_ID, IFACE, "RingingChanged", OBJECT_PATH, null,
                                       DBusSignalFlags.NONE, () => refresh.begin ());
                Bus.watch_name_on_connection (conn, APP_ID, BusNameWatcherFlags.NONE,
                    () => {
                        service_up = true;
                        foreach (var p in pending_tests) call.begin ("TestSound", new Variant ("(s)", p));
                        pending_tests = {};
                        refresh.begin ();
                    },
                    () => { service_up = false; refresh.begin (); });
            });
        }

        private async void refresh () {
            var now = new GenericSet<string> (str_hash, str_equal);
            if (service_up) {
                var reply = yield call ("GetRinging", null);
                if (reply != null)
                    foreach (var id in reply.get_child_value (0).get_strv ()) now.add (id);
            }
            ringing = now;
            ringing_changed ();
        }

        private async Variant? call (string method, Variant? args) {
            if (conn == null) return null;
            try {
                return yield conn.call (APP_ID, OBJECT_PATH, IFACE, method, args, null,
                                        DBusCallFlags.NO_AUTO_START, 5000, null);
            } catch (Error e) {
                debug ("%s: %s", method, e.message);
                return null;
            }
        }

        public bool is_ringing (string id) { return ringing.contains (id); }
        public bool any_ringing () { return ringing.length > 0; }

        public void snooze (string id) { call.begin ("Snooze", new Variant ("(s)", id)); }
        public void dismiss (string id) { call.begin ("Dismiss", new Variant ("(s)", id)); }

        public void test_sound (string path) {
            if (service_up) {
                call.begin ("TestSound", new Variant ("(s)", path));
            } else {
                pending_tests += path;
                Service.ensure_running ();
            }
        }
    }
}

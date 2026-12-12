// SPDX-License-Identifier: GPL-2.0-or-later

/* Names shared by every part, the D-Bus contract between the panel side and
 * the background service, and how the panel side starts the service. */

namespace ExtendedClock {

    public const string APP_ID = "io.github.BudgieExtendedClock";
    public const string OBJECT_PATH = "/io/github/BudgieExtendedClock";
    public const string SERVICE_BINARY = "budgie-extended-clock";

    namespace Paths {
        /* ~/.config/budgie-extended-clock, taking over Sun Clock's settings once */
        public string config_dir () {
            var dir = Path.build_filename (Environment.get_user_config_dir (), "budgie-extended-clock");
            DirUtils.create_with_parents (dir, 0755);
            var cfg = Path.build_filename (dir, "config.ini");
            var old = Path.build_filename (Environment.get_user_config_dir (), "budgie-sun-clock", "config.ini");
            if (!FileUtils.test (cfg, FileTest.EXISTS) && FileUtils.test (old, FileTest.EXISTS)) {
                try {
                    File.new_for_path (old).copy (File.new_for_path (cfg), FileCopyFlags.NONE);
                } catch (Error e) {
                    warning ("could not copy %s: %s", old, e.message);
                }
            }
            return dir;
        }
    }

    /* What the service offers on the session bus, at OBJECT_PATH under APP_ID.
     * Alarms themselves are edited through alarms.ini (AlarmStore); this is
     * only for what exists while something is ringing. */
    [DBus (name = "io.github.BudgieExtendedClock.Alarms")]
    public interface AlarmsBus : Object {
        /* ids of the alarms ringing right now */
        public abstract string[] get_ringing () throws GLib.Error;
        public abstract void snooze (string id) throws GLib.Error;
        public abstract void dismiss (string id) throws GLib.Error;
        /* play a sound for a few seconds; empty = the default */
        public abstract void test_sound (string path) throws GLib.Error;
        public signal void ringing_changed ();
    }

    namespace Service {
        /* Start the background service if it isn't running (a second copy just
         * hands over to the first and exits). Detached, so it isn't a child of
         * budgie-panel. */
        public void ensure_running () {
            string[] argv = { Path.build_filename (LIBEXECDIR, SERVICE_BINARY) };
            try {
                Process.spawn_async (null, argv, null,
                                     SpawnFlags.STDOUT_TO_DEV_NULL | SpawnFlags.STDERR_TO_DEV_NULL,
                                     null, null);
            } catch (SpawnError e) {
                warning ("Extended Clock: could not run %s: %s", argv[0], e.message);
            }
        }
    }
}

// SPDX-License-Identifier: GPL-2.0-or-later

/* The sound of a ringing alarm: looped with GStreamer, fading in, with any
 * playing media paused for the duration (and only that media resumed). */

namespace ExtendedClock {

    public class Ringer : Object {
        private const uint FADE_STEP_MS = 250;

        private Gst.Element? player = null;
        private uint bus_watch = 0;
        private uint fade_id = 0;
        private MediaPauser media = new MediaPauser ();

        /* path: an existing file (see Sounds.resolve), null when there is none */
        public void start (string? path, int fade_seconds, bool pause_media) {
            stop_sound ();
            if (pause_media) media.pause_all.begin ();

            if (path == null) {
                warning ("no alarm sound found");
                return;
            }
            player = Gst.ElementFactory.make ("playbin", "alarm");
            if (player == null) {
                warning ("GStreamer playbin is missing");
                return;
            }
            try {
                player.set ("uri", Filename.to_uri (path));
            } catch (ConvertError e) {
                warning ("bad sound path %s: %s", path, e.message);
                return;
            }
            /* loop: back to the start at the end of the stream */
            bus_watch = player.get_bus ().add_watch (Priority.DEFAULT, (bus, msg) => {
                if (msg.type == Gst.MessageType.EOS && player != null)
                    player.seek_simple (Gst.Format.TIME, Gst.SeekFlags.FLUSH, 0);
                else if (msg.type == Gst.MessageType.ERROR) {
                    Error err; string dbg;
                    msg.parse_error (out err, out dbg);
                    warning ("alarm sound: %s", err.message);
                }
                return Source.CONTINUE;
            });

            if (fade_seconds > 0) {
                int steps = int.max (1, fade_seconds * 1000 / (int) FADE_STEP_MS);
                int step = 0;
                set_volume (0.0);
                fade_id = Timeout.add (FADE_STEP_MS, () => {
                    step++;
                    set_volume ((double) step / steps);
                    if (step < steps) return Source.CONTINUE;
                    fade_id = 0;
                    return Source.REMOVE;
                });
            } else {
                set_volume (1.0);
            }
            player.set_state (Gst.State.PLAYING);
        }

        /* f = 0..1 of the way up; cubic, so it sounds even to the ear */
        private void set_volume (double f) {
            double v = 0.03 + 0.97 * Math.pow (f.clamp (0, 1), 3);
            player?.set ("volume", v);
        }

        private void stop_sound () {
            Timers.cancel (ref fade_id);
            Timers.cancel (ref bus_watch);
            if (player != null) {
                player.set_state (Gst.State.NULL);
                player = null;
            }
        }

        public void stop () {
            stop_sound ();
            media.resume.begin ();
        }
    }

    /* Pauses MPRIS players that are playing, and later resumes just those */
    public class MediaPauser : Object {
        private const string MPRIS_PREFIX = "org.mpris.MediaPlayer2.";
        private const string MPRIS_PATH = "/org/mpris/MediaPlayer2";
        private const string PLAYER_IFACE = "org.mpris.MediaPlayer2.Player";

        private string[] paused = {};
        /* false once resume () ran, so a pause that lands late is undone */
        private bool active = false;

        private static async Variant? call (DBusConnection conn, string dest, string path, string iface,
                                            string method, Variant? args) {
            try {
                return yield conn.call (dest, path, iface, method, args, null, DBusCallFlags.NONE, 2000, null);
            } catch (Error e) {
                debug ("%s.%s on %s: %s", iface, method, dest, e.message);
                return null;
            }
        }

        public async void pause_all () {
            active = true;
            DBusConnection conn;
            try { conn = yield Bus.get (BusType.SESSION); } catch (Error e) { return; }
            var names = yield call (conn, "org.freedesktop.DBus", "/org/freedesktop/DBus",
                                    "org.freedesktop.DBus", "ListNames", null);
            if (names == null) return;
            foreach (var n in names.get_child_value (0).get_strv ()) {
                if (!n.has_prefix (MPRIS_PREFIX) || n in paused) continue;
                var status = yield call (conn, n, MPRIS_PATH, "org.freedesktop.DBus.Properties", "Get",
                                         new Variant ("(ss)", PLAYER_IFACE, "PlaybackStatus"));
                if (status == null) continue;
                var v = status.get_child_value (0).get_variant ();
                if (v.get_string () != "Playing") continue;
                if ((yield call (conn, n, MPRIS_PATH, PLAYER_IFACE, "Pause", null)) == null) continue;
                if (active) paused += n;
                else yield call (conn, n, MPRIS_PATH, PLAYER_IFACE, "Play", null);
            }
        }

        public async void resume () {
            active = false;
            var list = paused;
            paused = {};
            if (list.length == 0) return;
            DBusConnection conn;
            try { conn = yield Bus.get (BusType.SESSION); } catch (Error e) { return; }
            foreach (var n in list) yield call (conn, n, MPRIS_PATH, PLAYER_IFACE, "Play", null);
        }
    }
}

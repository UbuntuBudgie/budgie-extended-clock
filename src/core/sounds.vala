// SPDX-License-Identifier: GPL-2.0-or-later

/* Sounds already on the system (/usr/share/sounds: the freedesktop theme and
 * any others), for the alarm sound picker and the default. */

namespace ExtendedClock.Sounds {

    /* used when no sound is picked, first one found wins */
    private const string[] PREFERRED = {
        "/usr/share/sounds/freedesktop/stereo/alarm-clock-elapsed.oga",
        "/usr/share/sounds/freedesktop/stereo/phone-incoming-call.oga",
        "/usr/share/sounds/freedesktop/stereo/bell.oga",
        "/usr/share/sounds/freedesktop/stereo/complete.oga",
    };

    /* timers default to something shorter and calmer */
    private const string[] PREFERRED_TIMER = {
        "/usr/share/sounds/freedesktop/stereo/complete.oga",
        "/usr/share/sounds/freedesktop/stereo/bell.oga",
    };

    public string? default_sound (bool timer = false) {
        if (timer) foreach (var p in PREFERRED_TIMER) if (FileUtils.test (p, FileTest.IS_REGULAR)) return p;
        foreach (var p in PREFERRED) if (FileUtils.test (p, FileTest.IS_REGULAR)) return p;
        var all = list ();
        return all.length > 0 ? all[0] : null;
    }

    /* the sound to play: the wanted file if it exists, else the default */
    public string? resolve (string wanted, bool timer = false) {
        if (wanted != "" && FileUtils.test (wanted, FileTest.IS_REGULAR)) return wanted;
        return default_sound (timer);
    }

    /* "phone-incoming-call.oga" → "Phone incoming call" */
    public string title_for (string path) {
        var name = Path.get_basename (path);
        var dot = name.last_index_of (".");
        if (dot > 0) name = name.substring (0, dot);
        name = name.replace ("-", " ").replace ("_", " ");
        return name.length > 0 ? name.get_char (0).toupper ().to_string () + name.substring (name.index_of_nth_char (1)) : name;
    }

    /* paths of every .oga/.ogg/.wav under /usr/share/sounds, sorted by
     * title, minus the speaker-test clips; one per title */
    public string[] list () {
        var found = new HashTable<string, string> (str_hash, str_equal);   /* title → path */
        scan ("/usr/share/sounds", 0, found);
        var titles = found.get_keys ();
        titles.sort ((a, b) => a.collate (b));
        string[] paths = {};
        foreach (var t in titles) paths += found.lookup (t);
        return paths;
    }

    private void scan (string dir, int depth, HashTable<string, string> found) {
        if (depth > 3) return;
        Dir d;
        try { d = Dir.open (dir); } catch (FileError e) { return; }
        string? name;
        while ((name = d.read_name ()) != null) {
            var path = Path.build_filename (dir, name);
            if (FileUtils.test (path, FileTest.IS_DIR)) {
                scan (path, depth + 1, found);
                continue;
            }
            var low = name.down ();
            if (!(low.has_suffix (".oga") || low.has_suffix (".ogg") || low.has_suffix (".wav"))) continue;
            if (low.has_prefix ("audio-channel-") || low.has_prefix ("audio-test-")) continue;
            var title = title_for (path);
            /* same sound in several themes: keep the first */
            if (!found.contains (title)) found.insert (title, path);
        }
    }
}

// SPDX-License-Identifier: GPL-2.0-or-later

/* An object kept in an INI file under ~/.config/budgie-extended-clock.
 * The service and budgie-panel both hold one and both watch the file, so a
 * change made in one process shows up in the other. Subclasses say how to
 * read and write themselves; edits to their properties are saved on their own. */

namespace ExtendedClock {

    public abstract class SyncedFile : Object {
        /* Something changed, here or in the other process. Coalesced, so
         * setting three properties at once emits it once. */
        public signal void changed ();
        /* the file was changed by the other process or by hand */
        public signal void reloaded ();

        protected string path;
        private FileMonitor? file_monitor = null;
        private string? last_written = null;
        private uint save_id = 0;
        private uint changed_id = 0;
        private bool loading = false;

        protected abstract void read (KeyFile kf);
        protected abstract void write (KeyFile kf);

        /* call once from the subclass constructor, after its own fields are set up */
        protected void setup (string filename) {
            path = Path.build_filename (Paths.config_dir (), filename);
            load ();
            notify.connect (edited);
            watch ();
        }

        /* An edit made in this process: redraw soon, save shortly.
         * Connect child objects' notify here too. */
        protected void edited () {
            if (loading) return;
            queue_changed ();
            queue_save ();
        }

        private void queue_changed () {
            if (changed_id != 0) return;
            changed_id = Idle.add (() => { changed_id = 0; changed (); return Source.REMOVE; });
        }

        private void watch () {
            var basename = Path.get_basename (path);
            try {
                /* watch the directory: saves replace the file by renaming */
                file_monitor = File.new_for_path (Path.get_dirname (path)).monitor_directory (FileMonitorFlags.WATCH_MOVES);
                file_monitor.set_rate_limit (100);
                file_monitor.changed.connect ((f, o, ev) => {
                    if (f.get_basename () != basename && (o == null || o.get_basename () != basename)) return;
                    if (ev != FileMonitorEvent.CHANGES_DONE_HINT && ev != FileMonitorEvent.CREATED
                        && ev != FileMonitorEvent.RENAMED && ev != FileMonitorEvent.MOVED_IN
                        && ev != FileMonitorEvent.DELETED) return;
                    string data = "";
                    try { FileUtils.get_contents (path, out data); } catch (Error e) {}
                    if (data == last_written) return;
                    last_written = data;
                    load ();
                    reloaded ();
                });
            } catch (Error e) {
                warning ("file monitor: %s", e.message);
            }
        }

        public void load () {
            var kf = new KeyFile ();
            try {
                kf.load_from_file (path, KeyFileFlags.NONE);
            } catch (Error e) {
                /* missing or broken: read () sees an empty file and keeps defaults */
            }
            loading = true;
            read (kf);
            loading = false;
            queue_changed ();
        }

        public void queue_save () {
            Timers.cancel (ref save_id);
            save_id = Timeout.add (150, () => { save_id = 0; save (); return Source.REMOVE; });
        }

        public void save () {
            Timers.cancel (ref save_id);
            var kf = new KeyFile ();
            write (kf);
            try {
                last_written = kf.to_data ();
                FileUtils.set_contents (path, last_written);
            } catch (Error e) {
                warning ("could not save %s: %s", path, e.message);
            }
        }

        /* Read groups "<prefix><id>" into a table of objects, updating the ones
         * already there in place (so bindings to them survive a reload) and
         * dropping the ones that are gone. */
        protected void read_groups<T> (KeyFile kf, string prefix, HashTable<string, T> table,
                                       owned CreateFunc<T> create) {
            var seen = new GenericSet<string> (str_hash, str_equal);
            foreach (var group in kf.get_groups ()) {
                if (!group.has_prefix (prefix)) continue;
                var id = group.substring (prefix.length);
                var obj = table.lookup (id);
                if (obj == null) obj = create (id);
                KeyFileIO.read (kf, group, (Object) obj);
                seen.add (id);
            }
            table.foreach_remove ((id) => !seen.contains (id));
        }

        protected void write_groups<T> (KeyFile kf, string prefix, HashTable<string, T> table) {
            var keys = table.get_keys ();
            keys.sort (strcmp);
            foreach (var id in keys) KeyFileIO.write (kf, prefix + id, (Object) table.lookup (id));
        }
    }

    public delegate T CreateFunc<T> (string id);
}

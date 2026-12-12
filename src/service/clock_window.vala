// SPDX-License-Identifier: GPL-2.0-or-later

/* One transparent, click-through layer-shell surface per monitor, on the
 * BOTTOM layer: above the wallpaper, below windows. Colours and shadow come
 * from one screen-wide stylesheet (see App.restyle). */

namespace ExtendedClock {

    public class ClockWindow : Gtk.Window {
        public string monitor_id { get; private set; }
        public unowned Gdk.Monitor monitor { get; private set; }

        private Gtk.Label time_label;
        private Gtk.Label date_label;
        private SunRows sun_rows;

        public ClockWindow (Gdk.Monitor monitor, string monitor_id) {
            /* Not added to the GtkApplication: these aren't app windows, and
             * GTK's Wayland window tagging warns about layer surfaces. */
            Object (type: Gtk.WindowType.TOPLEVEL);
            this.monitor = monitor;
            this.monitor_id = monitor_id;

            decorated = false;
            resizable = false;
            accept_focus = false;
            title = "Extended Clock";

            var visual = get_screen ().get_rgba_visual ();
            if (visual != null) set_visual (visual);
            app_paintable = true;

            GtkLayerShell.init_for_window (this);
            GtkLayerShell.set_namespace (this, "budgie-extended-clock");
            GtkLayerShell.set_layer (this, GtkLayerShell.Layer.BOTTOM);
            GtkLayerShell.set_monitor (this, monitor);
            GtkLayerShell.set_keyboard_mode (this, GtkLayerShell.KeyboardMode.NONE);
            GtkLayerShell.set_exclusive_zone (this, 0); /* keep clear of the panel */

            var box = new Gtk.Box (Gtk.Orientation.VERTICAL, 0);
            time_label = new Gtk.Label (null);
            date_label = new Gtk.Label (null);
            sun_rows = new SunRows ();
            box.pack_start (time_label, false, false, 0);
            box.pack_start (date_label, false, false, 0);
            box.pack_start (sun_rows, false, false, 0);
            add (box);

            get_style_context ().add_class ("ext-clock");
            time_label.get_style_context ().add_class ("ec-time");

            /* let clicks through to the desktop */
            realize.connect (() => input_shape_combine_region (new Cairo.Region ()));

            box.show_all ();
        }

        public void apply (Config cfg, MonitorConfig mc) {
            var a = mc.position;
            GtkLayerShell.Edge[] edges = {
                GtkLayerShell.Edge.LEFT, GtkLayerShell.Edge.RIGHT, GtkLayerShell.Edge.TOP, GtkLayerShell.Edge.BOTTOM
            };
            bool[] anchored = { a.is_left (), a.is_right (), a.is_top (), a.is_bottom () };
            int[] margins = { mc.offset_x, mc.offset_x, mc.offset_y, mc.offset_y };
            for (int i = 0; i < edges.length; i++) {
                GtkLayerShell.set_anchor (this, edges[i], anchored[i]);
                GtkLayerShell.set_margin (this, edges[i], anchored[i] ? margins[i] : 0);
            }

            var align = Ui.halign (a);
            foreach (var l in new Gtk.Label[] { time_label, date_label }) {
                l.xalign = Ui.xalign (a);
                l.halign = align;
            }
            sun_rows.halign = align;

            var m = Metrics (cfg, mc);
            time_label.attributes = Layout.attrs (cfg.time_font, m.time_pt);
            date_label.attributes = Layout.attrs (cfg.date_font, m.date_pt);
            sun_rows.apply_style (Layout.attrs (cfg.date_font, m.sun_pt), m.icon_px, cfg.shadow, align);
        }

        public void update (string time, string? date, Config cfg, SunDay d) {
            time_label.label = time;
            date_label.label = date ?? "";
            date_label.visible = date != null;
            sun_rows.update (cfg, d);
        }
    }
}

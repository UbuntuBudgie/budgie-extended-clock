// SPDX-License-Identifier: GPL-2.0-or-later

/* Small building blocks shared by the applet, its popover sections and the
 * settings pages, so each widget doesn't repeat the same setup. */

namespace ExtendedClock.Ui {

    public delegate void Func ();

    /* Config, AlarmStore and AlarmClient outlive the widgets listening to
     * them. Give the id that connect () returned; it is disconnected when
     * `owner` is destroyed. */
    public void tie (Gtk.Widget owner, Object source, ulong handler) {
        owner.destroy.connect (() => {
            if (SignalHandler.is_connected (source, handler)) SignalHandler.disconnect (source, handler);
        });
    }

    /* Call `f` on the minute (or second) while `w` is on screen, and once
     * each time it is mapped */
    public void tick_while_mapped (Gtk.Widget w, bool seconds, owned Func f) {
        var ticker = new Ticker (seconds, false);
        var id = ticker.tick.connect (() => f ());
        w.map.connect (() => { f (); ticker.start (); });
        w.unmap.connect (() => ticker.stop ());
        /* drops the closure, and with it the reference `f` holds on `w` */
        w.destroy.connect (() => {
            ticker.stop ();
            if (SignalHandler.is_connected (ticker, id)) ticker.disconnect (id);
        });
    }

    /* One provider per distinct stylesheet, however many widgets use it */
    private HashTable<string, Gtk.CssProvider>? sheets = null;

    public void style (Gtk.Widget w, string css) {
        if (sheets == null) sheets = new HashTable<string, Gtk.CssProvider> (str_hash, str_equal);
        var provider = sheets.lookup (css);
        if (provider == null) {
            provider = new Gtk.CssProvider ();
            try {
                provider.load_from_data (css);
            } catch (Error e) {
                warning ("Extended Clock css: %s", e.message);
            }
            sheets.insert (css, provider);
        }
        w.get_style_context ().add_provider (provider, Gtk.STYLE_PROVIDER_PRIORITY_APPLICATION);
    }

    /* lists drawn on the popover's own background */
    public void transparent_list (Gtk.ListBox list) {
        style (list, "list { background-color: transparent; }");
    }

    /* narrow buttons for day letters, timer presets and N/S switches */
    public void narrow (Gtk.Widget w, int padding = 6, int min_width = 18) {
        style (w, "button { padding-left: %dpx; padding-right: %dpx; min-width: %dpx; }"
                  .printf (padding, padding, min_width));
    }

    public Gtk.Label dim_label (string? text) {
        var l = new Gtk.Label (text);
        l.get_style_context ().add_class ("dim-label");
        return l;
    }

    /* a wrapped, dimmed note shown in place of content, e.g. "Set a location" */
    public Gtk.Label placeholder (string text, int margin) {
        var l = dim_label (text);
        l.wrap = true;
        l.margin = margin;
        return l;
    }

    public Gtk.Button flat_button (string label) {
        var b = new Gtk.Button.with_label (label);
        b.relief = Gtk.ReliefStyle.NONE;
        return b;
    }

    public Gtk.Button flat_icon_button (string icon, string? tip, Gtk.IconSize size = Gtk.IconSize.MENU) {
        var b = new Gtk.Button.from_icon_name (icon, size);
        b.tooltip_text = tip;
        b.relief = Gtk.ReliefStyle.NONE;
        return b;
    }

    public Gtk.Button suggested_button (string label) {
        var b = new Gtk.Button.with_label (label);
        b.get_style_context ().add_class (Gtk.STYLE_CLASS_SUGGESTED_ACTION);
        return b;
    }

    /* ▸ folded, ▾ open */
    public string fold_icon (bool open) { return open ? "pan-down-symbolic" : "pan-end-symbolic"; }

    /* red outline on an entry until it is edited again */
    public void flag_error (Gtk.Entry e) {
        e.get_style_context ().add_class (Gtk.STYLE_CLASS_ERROR);
        e.grab_focus ();
    }

    public void clear_error_on_edit (Gtk.Entry e) {
        e.changed.connect (() => e.get_style_context ().remove_class (Gtk.STYLE_CLASS_ERROR));
    }

    /* a small centred entry for a time or a number of minutes */
    public Gtk.Entry short_entry (string tip) {
        var e = new Gtk.Entry ();
        e.width_chars = 6;
        e.max_width_chars = 6;
        e.xalign = 0.5f;
        e.tooltip_text = tip;
        clear_error_on_edit (e);
        return e;
    }

    /* side by side, equal widths */
    public Gtk.Box button_row (Gtk.Widget[] buttons, int spacing = 4) {
        var box = new Gtk.Box (Gtk.Orientation.HORIZONTAL, spacing);
        box.homogeneous = true;
        foreach (var b in buttons) box.pack_start (b, true, true, 0);
        return box;
    }

    /* how text lines up for a clock stuck to that corner or edge */
    public Gtk.Align halign (Anchor a) {
        return a.is_left () ? Gtk.Align.START : (a.is_right () ? Gtk.Align.END : Gtk.Align.CENTER);
    }
    public float xalign (Anchor a) { return a.is_left () ? 0.0f : (a.is_right () ? 1.0f : 0.5f); }
}

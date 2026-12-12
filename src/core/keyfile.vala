// SPDX-License-Identifier: GPL-2.0-or-later

/* Reads and writes an object's GObject properties to a KeyFile group.
 * Key = property name with '_' (use-24h → use_24h); group = the one given,
 * or the property's nick when null. Enums are stored by nick. */

namespace ExtendedClock.KeyFileIO {

    public string nick (Type enum_type, int value) {
        var ev = ((EnumClass) enum_type.class_ref ()).get_value (value);
        return ev != null ? ev.value_nick : "";
    }

    public bool from_nick (Type enum_type, string s, out int value) {
        var ev = ((EnumClass) enum_type.class_ref ()).get_value_by_nick (s.strip ().down ());
        value = ev != null ? ev.value : 0;
        return ev != null;
    }

    private string key_of (ParamSpec p) { return p.name.replace ("-", "_"); }

    private bool stored (ParamSpec p) {
        return (p.flags & ParamFlags.READWRITE) == ParamFlags.READWRITE;
    }

    public void read (KeyFile kf, string? group, Object o) {
        foreach (unowned var p in o.get_class ().list_properties ()) {
            if (!stored (p)) continue;
            var g = group ?? p.get_nick ();
            var key = key_of (p);
            var t = p.value_type;
            var v = Value (t);
            try {
                if (!kf.has_key (g, key)) continue;
                if (t == typeof (bool))        v.set_boolean (kf.get_boolean (g, key));
                else if (t == typeof (int))    v.set_int (kf.get_integer (g, key));
                else if (t == typeof (int64))  v.set_int64 (kf.get_int64 (g, key));
                /* accept "52,23" in hand-edited files */
                else if (t == typeof (double)) v.set_double (double.parse (kf.get_string (g, key).replace (",", ".")));
                else if (t == typeof (string)) v.set_string (kf.get_string (g, key));
                else if (t.is_enum ()) {
                    int e;
                    if (!from_nick (t, kf.get_string (g, key), out e)) continue;
                    v.set_enum (e);
                } else continue;
            } catch (Error e) {
                continue;
            }
            o.set_property (p.name, v);
        }
    }

    public void write (KeyFile kf, string? group, Object o) {
        foreach (unowned var p in o.get_class ().list_properties ()) {
            if (!stored (p)) continue;
            var g = group ?? p.get_nick ();
            var key = key_of (p);
            var t = p.value_type;
            var v = Value (t);
            o.get_property (p.name, ref v);
            if (t == typeof (bool))        kf.set_boolean (g, key, v.get_boolean ());
            else if (t == typeof (int))    kf.set_integer (g, key, v.get_int ());
            else if (t == typeof (int64))  kf.set_int64 (g, key, v.get_int64 ());
            else if (t == typeof (double)) kf.set_string (g, key, fmt_double (v.get_double ()));
            else if (t == typeof (string)) kf.set_string (g, key, v.get_string () ?? "");
            else if (t.is_enum ())         kf.set_string (g, key, nick (t, v.get_enum ()));
        }
    }

    /* KeyFile.set_double writes 17 digits; 5 decimals is ~1 m */
    private string fmt_double (double d) {
        char[] buf = new char[double.DTOSTR_BUF_SIZE];
        return d.format (buf, "%.5f");
    }
}

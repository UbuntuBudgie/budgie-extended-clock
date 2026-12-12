// SPDX-License-Identifier: GPL-2.0-or-later

/* Flat coloured icons drawn with cairo so they scale with the text. */

namespace ExtendedClock {

    public enum IconKind { SUN, MOON, DAWN, DUSK, GOLDEN, DAY_LENGTH }

    public class FlatIcon : Gtk.DrawingArea {
        public IconKind kind;
        public bool shadow = true;
        /* DAY_LENGTH: share of the 24 h that is daylight, 0..1 */
        public double fraction { get; set; default = 0.5; }
        private int px = 16;

        public FlatIcon (IconKind kind) {
            this.kind = kind;
            valign = Gtk.Align.CENTER;
            set_size_request (px, px);
            notify["fraction"].connect (() => queue_draw ());
        }

        public void set_pixel_size (int size) {
            px = int.max (8, size);
            set_size_request (px, px);
            queue_draw ();
        }

        public override bool draw (Cairo.Context cr) {
            double s = px;
            if (shadow) {
                cr.save ();
                cr.translate (Math.fmax (1, s * 0.05), Math.fmax (1, s * 0.08));
                paint_shape (cr, s, true);
                cr.restore ();
            }
            paint_shape (cr, s, false);
            return true;
        }

        private static void rgb (Cairo.Context cr, bool shadow, double r, double g, double b, double a = 1.0) {
            if (shadow) cr.set_source_rgba (0, 0, 0, 0.45 * a);
            else cr.set_source_rgba (r, g, b, a);
        }

        private void paint_shape (Cairo.Context cr, double s, bool sh) {
            double c = s / 2.0;
            cr.set_line_cap (Cairo.LineCap.ROUND);

            switch (kind) {
            case IconKind.SUN:                                   /* amber #FFB300 */
                rgb (cr, sh, 1.0, 0.70, 0.0);
                cr.arc (c, c, s * 0.22, 0, 2 * Math.PI);
                cr.fill ();
                cr.set_line_width (s * 0.09);
                for (int i = 0; i < 8; i++) {
                    double ang = i * Math.PI / 4.0;
                    cr.move_to (c + Math.cos (ang) * s * 0.33, c + Math.sin (ang) * s * 0.33);
                    cr.line_to (c + Math.cos (ang) * s * 0.44, c + Math.sin (ang) * s * 0.44);
                }
                cr.stroke ();
                break;

            case IconKind.MOON:                                  /* pale gold #FFE082 */
                cr.push_group ();
                rgb (cr, sh, 1.0, 0.88, 0.51);
                cr.arc (c, c, s * 0.40, 0, 2 * Math.PI);
                cr.fill ();
                cr.set_operator (Cairo.Operator.CLEAR);
                cr.arc (c + s * 0.20, c - s * 0.12, s * 0.33, 0, 2 * Math.PI);
                cr.fill ();
                cr.pop_group_to_source ();
                cr.paint ();
                break;

            case IconKind.DAWN:                                  /* coral #FF8A65, rising */
            case IconKind.DUSK: {                                /* lavender #9FA8DA, setting */
                bool dawn = kind == IconKind.DAWN;
                double hy = s * 0.70;                            /* horizon */
                if (dawn) rgb (cr, sh, 1.0, 0.54, 0.40);
                else      rgb (cr, sh, 0.62, 0.66, 0.85);
                cr.arc (c, hy, s * 0.24, Math.PI, 2 * Math.PI);
                cr.close_path ();
                cr.fill ();
                cr.set_line_width (s * 0.08);
                cr.move_to (s * 0.10, hy + s * 0.07);
                cr.line_to (s * 0.90, hy + s * 0.07);
                cr.stroke ();
                if (dawn) {
                    for (int i = -1; i <= 1; i++) {
                        double ang = -Math.PI / 2 + i * Math.PI / 4.0;
                        cr.move_to (c + Math.cos (ang) * s * 0.33, hy + Math.sin (ang) * s * 0.33);
                        cr.line_to (c + Math.cos (ang) * s * 0.44, hy + Math.sin (ang) * s * 0.44);
                    }
                    cr.stroke ();
                } else {
                    cr.arc (s * 0.80, s * 0.20, s * 0.06, 0, 2 * Math.PI);
                    cr.fill ();
                }
                break;
            }

            case IconKind.GOLDEN: {                              /* gold #FFCA28, low sun */
                double hy = s * 0.80;
                rgb (cr, sh, 1.0, 0.79, 0.16);
                cr.arc (c, hy - s * 0.27, s * 0.20, 0, 2 * Math.PI);
                cr.fill ();
                cr.set_line_width (s * 0.08);
                cr.move_to (s * 0.10, hy);
                cr.line_to (s * 0.90, hy);
                cr.stroke ();
                break;
            }

            case IconKind.DAY_LENGTH: {                          /* dial: amber share = daylight */
                double r = s * 0.38;
                rgb (cr, sh, 1.0, 1.0, 1.0, 0.55);
                cr.set_line_width (s * 0.07);
                cr.arc (c, c, r, 0, 2 * Math.PI);
                cr.stroke ();
                double f = fraction.clamp (0.0, 1.0);
                if (f > 0.0) {
                    rgb (cr, sh, 1.0, 0.70, 0.0);
                    cr.move_to (c, c);
                    cr.arc (c, c, r * 0.80, -Math.PI / 2, -Math.PI / 2 + f * 2 * Math.PI);
                    cr.close_path ();
                    cr.fill ();
                }
                break;
            }
            }
        }
    }
}

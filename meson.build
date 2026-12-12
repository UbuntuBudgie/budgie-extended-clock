project('budgie-extended-clock', 'vala', 'c',
  version: '2.5.4',
  license: 'GPL-2.0-or-later',
  meson_version: '>= 0.59',
)

add_project_arguments('-w', language: 'c')

gnome = import('gnome')

libexecdir = get_option('prefix') / get_option('libexecdir')

build_config = configure_file(
  input: 'src/core/build_config.vala.in',
  output: 'build_config.vala',
  configuration: {
    'LIBEXECDIR': libexecdir,
    'VERSION': meson.project_version(),
    'PKGDATADIR': get_option('prefix') / get_option('datadir') / 'budgie-extended-clock',
  },
)

glib_deps = [
  dependency('glib-2.0'),
  dependency('gobject-2.0'),
  dependency('gio-2.0'),
  meson.get_compiler('c').find_library('m'),
]
gtk_dep = dependency('gtk+-3.0')
peas_dep = dependency('libpeas-2')
raven_dep = dependency('budgie-raven-plugin-3.0')
budgie_dep = dependency('budgie-3.0')

# One private shared library with the logic (src/core, no GTK) and the shared
# visuals (src/ui). It must be shared, not static: budgie-panel loads both the
# Raven widget and the applet, and two copies of the same GTypes in one
# process collide (the second registration fails and the panel hangs).
pkglibdir = get_option('prefix') / get_option('libdir') / 'budgie-extended-clock'
# Install the library only, not its header or vapi. Meson 1.11 replaced the
# install_dir list with install_vala_* keywords, which default to false.
if meson.version().version_compare('>= 1.11')
  common_install = {'install_dir': pkglibdir}
else
  common_install = {'install_dir': [pkglibdir, false, false]}
endif
common_lib = shared_library('budgie-extended-clock',
  build_config,
  'src/core/alarm_client.vala',
  'src/core/alarms.vala',
  'src/core/config.vala',
  'src/core/keyfile.vala',
  'src/core/service.vala',
  'src/core/sounds.vala',
  'src/core/sun.vala',
  'src/core/synced_file.vala',
  'src/core/ticker.vala',
  'src/core/zones.vala',
  'src/ui/icons.vala',
  'src/ui/layout.vala',
  'src/ui/prefs.vala',
  'src/ui/sun_rows.vala',
  'src/ui/widgets.vala',
  'src/ui/zone_entry.vala',
  dependencies: glib_deps + [gtk_dep],
  vala_header: 'budgie-extended-clock.h',
  vala_vapi: 'budgie-extended-clock.vapi',
  install: true,
  kwargs: common_install,
)
ui_dep = declare_dependency(link_with: common_lib, dependencies: glib_deps + [gtk_dep])

# The background service: desktop clock windows and the alarm engine
executable('budgie-extended-clock',
  'src/service/clock_window.vala',
  'src/service/engine.vala',
  'src/service/main.vala',
  'src/service/notifier.vala',
  'src/service/ringer.vala',
  dependencies: [ui_dep, dependency('gtk-layer-shell-0', version: '>= 0.6'), dependency('gstreamer-1.0')],
  install: true,
  install_dir: libexecdir,
  install_rpath: pkglibdir,
)

# Raven widget: sun times + desktop clock settings
raven_dir = raven_dep.get_variable(pkgconfig: 'libdir') / 'budgie-desktop' / 'raven-plugins' / 'budgie-extended-clock'
shared_library('io.github.BudgieExtendedClock',
  'src/raven/position_preview.vala',
  'src/raven/raven_widget.vala',
  'src/raven/settings_pages.vala',
  dependencies: [ui_dep, raven_dep, peas_dep],
  install: true,
  install_dir: raven_dir,
  install_rpath: pkglibdir,
)
configure_file(
  input: 'data/ExtendedClockRaven.plugin.in',
  output: 'ExtendedClockRaven.plugin',
  configuration: {'VERSION': meson.project_version()},
  install_dir: raven_dir,
)

# Panel applet: clock, calendar, sun times, alarms and timers
applet_dir = budgie_dep.get_variable(pkgconfig: 'libdir') / 'budgie-desktop' / 'plugins' / 'budgie-extended-clock'
shared_library('extendedclockapplet',
  'src/applet/alarm_section.vala',
  'src/applet/applet.vala',
  'src/applet/applet_settings.vala',
  'src/applet/month_view.vala',
  'src/applet/popover.vala',
  'src/applet/sun_graph.vala',
  'src/applet/world_clocks.vala',
  dependencies: [ui_dep, budgie_dep, peas_dep],
  install: true,
  install_dir: applet_dir,
  install_rpath: pkglibdir,
)
configure_file(
  input: 'data/ExtendedClockApplet.plugin.in',
  output: 'ExtendedClockApplet.plugin',
  configuration: {'VERSION': meson.project_version()},
  install_dir: applet_dir,
)

install_data('data/io.github.BudgieExtendedClock.gschema.xml',
  install_dir: get_option('datadir') / 'glib-2.0' / 'schemas')
install_data('data/budgie-extended-clock-symbolic.svg', 'data/budgie-extended-clock-applet-symbolic.svg',
  install_dir: get_option('datadir') / 'icons' / 'hicolor' / 'scalable' / 'apps')

gnome.post_install(glib_compile_schemas: true, gtk_update_icon_cache: true)

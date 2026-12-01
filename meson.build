project(
  'sidewing',
  ['vala', 'c'],
  version: '0.2.4',
  meson_version: '>= 0.60.0',
  default_options: [
    'warning_level=2',
    'buildtype=debugoptimized',
  ],
)

gtk_dep = dependency('gtk4')
gtk4_x11_dep = dependency('gtk4-x11')
gio_dep = dependency('gio-2.0')
glib_dep = dependency('glib-2.0')
gobject_dep = dependency('gobject-2.0')
gee_dep = dependency('gee-0.8')
json_glib_dep = dependency('json-glib-1.0')
x11_dep = dependency('x11')

add_project_arguments(
  [
    '--target-glib=2.68',
  ],
  language: 'vala',
)

subdir('src')
subdir('tests')
subdir('data')
subdir('examples')

wingpanel_dep = dependency('wingpanel', required: get_option('indicator'))
if wingpanel_dep.found()
  subdir('indicator')
endif

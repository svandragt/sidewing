application_data_dir = get_option('prefix') / get_option('datadir') / 'sidewing'
bundled_examples_dir = application_data_dir / 'examples' / 'plugins'

config = configuration_data()
config.set_quoted('PROJECT_SOURCE_ROOT', meson.project_source_root())
config.set_quoted('APPLICATION_CSS_PATH', meson.project_source_root() / 'src' / 'application.css')
config.set_quoted('APPLICATION_DATA_DIR', application_data_dir)
config.set_quoted('BUNDLED_EXAMPLES_DIR', bundled_examples_dir)

build_config = configure_file(
  input: 'build-config.vala.in',
  output: 'build-config.vala',
  configuration: config,
)

sidewing_sources = [
  build_config,
]

sidewing_sources += files(
  'main.vala',
  'application.vala',
  'cli-runner.vala',
  'models.vala',
  'plugin-json.vala',
  'dbus-service.vala',
  'bar-placement.vala',
  'bar-window.vala',
  'monitor-manager.vala',
  'plugin-manager.vala',
  'plugin-runner.vala',
  'xbar-parser.vala',
  'menu-builder.vala',
  'settings-store.vala',
  'desktop-integration.vala',
  'variables-store.vala',
  'variables-editor.vala',
  'action-dispatcher.vala',
  'log-service.vala',
)

executable(
  'sidewing',
  sidewing_sources,
  dependencies: [
    gtk_dep,
    gtk4_x11_dep,
    gio_dep,
    glib_dep,
    gobject_dep,
    gee_dep,
    json_glib_dep,
    x11_dep,
  ],
  install: true,
)

install_data(
  'application.css',
  install_dir: application_data_dir,
)

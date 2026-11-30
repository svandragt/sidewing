bar_placement_source = configure_file(
  input: '../src/bar-placement.vala',
  output: 'bar-placement.vala',
  copy: true,
)

models_source = configure_file(
  input: '../src/models.vala',
  output: 'models.vala',
  copy: true,
)

bar_placement_test = executable(
  'test-bar-placement',
  [
    files('test-bar-placement.vala'),
    bar_placement_source,
    models_source,
  ],
  dependencies: [
    glib_dep,
    gobject_dep,
    gee_dep,
  ],
)

test('bar-placement', bar_placement_test)

xbar_parser_source = configure_file(
  input: '../src/xbar-parser.vala',
  output: 'xbar-parser.vala',
  copy: true,
)

xbar_parser_test = executable(
  'test-xbar-parser',
  [
    files('test-xbar-parser.vala'),
    xbar_parser_source,
    models_source,
  ],
  dependencies: [
    glib_dep,
    gobject_dep,
    gee_dep,
  ],
)

test('xbar-parser', xbar_parser_test)

plugin_json_source = configure_file(
  input: '../src/plugin-json.vala',
  output: 'plugin-json.vala',
  copy: true,
)

plugin_json_test = executable(
  'test-plugin-json',
  [
    files('test-plugin-json.vala'),
    plugin_json_source,
    xbar_parser_source,
    models_source,
  ],
  dependencies: [
    glib_dep,
    gobject_dep,
    gee_dep,
    json_glib_dep,
  ],
)

test('plugin-json', plugin_json_test)

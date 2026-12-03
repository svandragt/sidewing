namespace Sidewing {
    // The wingpanel indicator runs inside wingpanel's process, so it only reads state here and asks
    // Sidewing to act; it never runs plugin code itself.
    [DBus (name = "com.vandragt.Sidewing.Plugins")]
    public class PluginsDBusService : Object {
        public const string OBJECT_PATH = "/com/vandragt/Sidewing";

        private Gtk.Application application;
        private PluginManager plugin_manager;
        private ActionDispatcher action_dispatcher;
        private VariablesEditor variables_editor;
        private SettingsStore settings_store;

        private string snapshot;
        private bool indicator_enabled;

        public signal void changed();

        public PluginsDBusService(
            Gtk.Application application,
            PluginManager plugin_manager,
            ActionDispatcher action_dispatcher,
            VariablesEditor variables_editor,
            SettingsStore settings_store,
            bool indicator_enabled
        ) {
            this.application = application;
            this.plugin_manager = plugin_manager;
            this.action_dispatcher = action_dispatcher;
            this.variables_editor = variables_editor;
            this.settings_store = settings_store;

            this.indicator_enabled = indicator_enabled;
            snapshot = PluginJson.serialize(plugin_manager.get_records());
            plugin_manager.plugins_changed.connect(update_snapshot);
            plugin_manager.plugin_updated.connect((record) => update_snapshot());
        }

        private void update_snapshot() {
            string next = PluginJson.serialize(plugin_manager.get_records());
            if (snapshot != next) {
                snapshot = next;
                changed();
            }
        }

        public string get_plugins() throws DBusError, IOError {
            return snapshot;
        }

        public string get_indicator_plugins() throws DBusError, IOError {
            return indicator_enabled ? snapshot : "[]";
        }

        // Item ids are indices, so the caller also sends the action fingerprint it received; a refresh in between
        // that moved items must not run a different item's action.
        public void activate(string plugin_id, string item_id, string action_key) throws DBusError, IOError {
            var record = find_record(plugin_id);
            var item = PluginJson.find_item(record, item_id);
            if (item == null) {
                throw new DBusError.INVALID_ARGS("Unknown item: %s", item_id);
            }
            if (PluginJson.action_key(item) != action_key) {
                throw new DBusError.INVALID_ARGS("Item %s changed since the menu was built", item_id);
            }
            if (item.kind == ParsedItemKind.SEPARATOR || item.disabled) {
                throw new DBusError.INVALID_ARGS("Item %s cannot be activated", item_id);
            }
            action_dispatcher.activate_item(record, item);
        }

        public void refresh(string plugin_id) throws DBusError, IOError {
            plugin_manager.refresh_record(find_record(plugin_id));
        }

        public void edit_variables(string plugin_id) throws DBusError, IOError {
            var record = find_record(plugin_id);
            if (record.definition.variable_definitions.size == 0) {
                throw new DBusError.INVALID_ARGS("Plugin %s has no variables", plugin_id);
            }
            variables_editor.present(application, record);
        }

        public void open_plugins_folder() throws DBusError, IOError {
            action_dispatcher.open_directory(settings_store.plugins_dir);
        }

        private PluginRecord find_record(string plugin_id) throws DBusError {
            foreach (var record in plugin_manager.get_records()) {
                if (record.definition.path == plugin_id) {
                    return record;
                }
            }
            throw new DBusError.INVALID_ARGS("Unknown plugin: %s", plugin_id);
        }
    }
}

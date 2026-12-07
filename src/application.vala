namespace Sidewing {
    public class Application : Gtk.Application {
        private const string INDICATOR_BUS_NAME = "com.vandragt.Sidewing.Indicator";

        private SettingsStore settings_store;
        private VariablesStore variables_store;
        private LogService log_service;
        private DesktopIntegration desktop_integration;
        private MonitorManager monitor_manager;
        private PluginRunner plugin_runner;
        private XbarParser xbar_parser;
        private PluginManager plugin_manager;
        private ActionDispatcher action_dispatcher;
        private VariablesEditor variables_editor;
        private MenuBuilder menu_builder;
        private BarWindow? bar_window;
        private bool holding = false;
        private uint indicator_watch_id = 0;
        private bool indicator_state_known = false;
        private bool indicator_present = false;

        public Application() {
            Object(
                application_id: "com.vandragt.sidewing",
                flags: ApplicationFlags.DEFAULT_FLAGS
            );
        }

        protected override void activate() {
            initialize_services();
            log_service.info("Application activate start");

            watch_indicator();
            sync_bar_window();
            Idle.add(() => {
                log_service.info("Starting plugins");
                plugin_manager.start();
                return Source.REMOVE;
            });
            log_service.info("Application activate end");
        }

        private bool is_wayland_display() {
            var display = Gdk.Display.get_default();
            return display != null && display.get_type().name() == "GdkWaylandDisplay";
        }

        // In auto mode the bar window only goes away when a wingpanel indicator owns its bus name,
        // and only on Wayland, where the bar window cannot be placed.
        private void watch_indicator() {
            if (indicator_watch_id != 0 || settings_store.display_mode != DisplayMode.AUTO || !is_wayland_display()) {
                return;
            }

            indicator_watch_id = Bus.watch_name(
                BusType.SESSION,
                INDICATOR_BUS_NAME,
                BusNameWatcherFlags.NONE,
                (connection, name, owner) => set_indicator_present(true),
                (connection, name) => set_indicator_present(false)
            );
        }

        private void set_indicator_present(bool present) {
            if (indicator_state_known && indicator_present == present) {
                return;
            }
            indicator_state_known = true;
            indicator_present = present;
            log_service.info(@"Indicator $(INDICATOR_BUS_NAME) is $(present ? "present" : "absent")");
            sync_bar_window();
        }

        private bool should_show_bar() {
            switch (settings_store.display_mode) {
            case DisplayMode.BAR:
                return true;
            case DisplayMode.INDICATOR:
                return false;
            default:
                if (!is_wayland_display()) {
                    return true;
                }
                // Until the first answer from the bus, showing the bar would flash it over wingpanel.
                return indicator_state_known && !indicator_present;
            }
        }

        private void sync_bar_window() {
            bool show_bar = should_show_bar();

            // Plugins read SIDEWING_DISPLAY, so rerun them when it changes to update their titles.
            if (plugin_runner.indicator_active == show_bar) {
                plugin_runner.indicator_active = !show_bar;
                plugin_manager.refresh_all();
            }

            // The app holds itself open while it has no bar window, which otherwise keeps it running.
            if (!show_bar && !holding) {
                hold();
                holding = true;
            }

            if (show_bar) {
                if (bar_window == null) {
                    log_service.info(@"Display mode $(settings_store.display_mode.to_config_value()): creating bar window");
                    bar_window = new BarWindow(this, settings_store, monitor_manager, menu_builder, plugin_manager, log_service);
                }
                log_service.info("Presenting bar window");
                bar_window.present();
                log_service.info("Queueing X11 placement");
                bar_window.queue_placement();
            } else if (bar_window != null) {
                log_service.info(@"Display mode $(settings_store.display_mode.to_config_value()): closing bar window");
                bar_window.close();
                bar_window = null;
            }

            if (show_bar && holding) {
                release();
                holding = false;
            }
        }

        private void initialize_services() {
            if (settings_store != null) {
                return;
            }

            settings_store = new SettingsStore();
            string log_path = Path.build_filename(
                Environment.get_user_data_dir(),
                "sidewing",
                "sidewing.log"
            );
            log_service = new LogService(true, log_path);
            install_glib_log_handler();
            install_signal_handlers();
            variables_store = new VariablesStore(log_service);
            desktop_integration = new DesktopIntegration(log_service);
            settings_store.ensure_plugins_dir_seeded(log_service);
            monitor_manager = new MonitorManager(log_service);
            plugin_runner = new PluginRunner(log_service, variables_store, settings_store);
            xbar_parser = new XbarParser();
            plugin_manager = new PluginManager(
                settings_store,
                variables_store,
                plugin_runner,
                xbar_parser,
                log_service
            );
            action_dispatcher = new ActionDispatcher(this, plugin_manager, log_service);
            variables_editor = new VariablesEditor(variables_store, plugin_manager, log_service);
            menu_builder = new MenuBuilder(
                this,
                action_dispatcher,
                plugin_manager,
                settings_store,
                desktop_integration,
                variables_editor
            );
            load_css();
            register_reload_action();
            register_dbus_service();

            log_service.info(@"Sidewing initialized (display_mode=$(settings_store.display_mode.to_config_value()))");
        }

        private void register_dbus_service() {
            var connection = get_dbus_connection();
            if (connection == null) {
                log_service.warning("No session bus connection; the Sidewing D-Bus interface is unavailable");
                return;
            }

            var service = new PluginsDBusService(this, plugin_manager, action_dispatcher, variables_editor, settings_store,
                settings_store.display_mode == DisplayMode.INDICATOR ||
                (settings_store.display_mode == DisplayMode.AUTO && is_wayland_display()));
            try {
                connection.register_object(PluginsDBusService.OBJECT_PATH, service);
                log_service.info(@"Registered D-Bus interface at $(PluginsDBusService.OBJECT_PATH)");
            } catch (Error err) {
                log_service.warning(@"Failed to register D-Bus interface: $(err.message)");
            }
        }

        private void register_reload_action() {
            var reload_action = new SimpleAction("reload", null);
            reload_action.activate.connect(() => {
                log_service.info("Reload requested via action");
                plugin_manager.reload();
            });
            add_action(reload_action);
        }

        private void install_glib_log_handler() {
            Log.set_default_handler((domain, level, message) => {
                string prefix = domain != null ? @"[$domain] " : "";
                string text = prefix + (message ?? "");
                if ((level & (LogLevelFlags.LEVEL_CRITICAL | LogLevelFlags.LEVEL_ERROR | LogLevelFlags.LEVEL_WARNING)) != 0) {
                    log_service.warning(text);
                } else {
                    log_service.info(text);
                }
            });
        }

        private void install_signal_handlers() {
            Unix.signal_add(15, () => {
                log_service.info("Received SIGTERM, quitting");
                this.quit();
                return Source.REMOVE;
            });
            Unix.signal_add(2, () => {
                log_service.info("Received SIGINT, quitting");
                this.quit();
                return Source.REMOVE;
            });
            Unix.signal_add(1, () => {
                log_service.info("Received SIGHUP, quitting");
                this.quit();
                return Source.REMOVE;
            });
        }

        private void load_css() {
            var provider = new Gtk.CssProvider();
            string css_path = Path.build_filename(Build.APPLICATION_DATA_DIR, "application.css");
            if (!FileUtils.test(css_path, FileTest.EXISTS)) {
                css_path = Build.APPLICATION_CSS_PATH;
            }
            if (!FileUtils.test(css_path, FileTest.EXISTS)) {
                css_path = Path.build_filename(Environment.get_current_dir(), "src", "application.css");
            }

            try {
                provider.load_from_path(css_path);
            } catch (Error err) {
                log_service.warning(@"Failed to load CSS from $(css_path): $(err.message)");
                return;
            }

            var display = Gdk.Display.get_default();
            if (display != null) {
                Gtk.StyleContext.add_provider_for_display(
                    display,
                    provider,
                    Gtk.STYLE_PROVIDER_PRIORITY_APPLICATION
                );
            }
        }
    }
}

namespace Sidewing {
    public class MenuBuilder : Object {
        private ActionDispatcher action_dispatcher;
        private PluginManager plugin_manager;
        private SettingsStore settings_store;
        private DesktopIntegration desktop_integration;
        private VariablesEditor variables_editor;
        private Gtk.Application application;

        public MenuBuilder(
            Gtk.Application application,
            ActionDispatcher action_dispatcher,
            PluginManager plugin_manager,
            SettingsStore settings_store,
            DesktopIntegration desktop_integration,
            VariablesEditor variables_editor
        ) {
            this.application = application;
            this.action_dispatcher = action_dispatcher;
            this.plugin_manager = plugin_manager;
            this.settings_store = settings_store;
            this.desktop_integration = desktop_integration;
            this.variables_editor = variables_editor;
        }

        public Gtk.Popover build_plugin_menu(PluginRecord record) {
            var popover = new Gtk.Popover();
            popover.set_has_arrow(false);
            popover.set_autohide(false);
            popover.set_cascade_popdown(false);
            popover.set_position(Gtk.PositionType.BOTTOM);
            popover.set_offset(0, 6);
            populate_plugin_menu(popover, record);
            return popover;
        }

        public Gtk.Popover build_app_menu() {
            var popover = new Gtk.Popover();
            popover.set_has_arrow(false);
            popover.set_autohide(false);
            popover.set_cascade_popdown(false);
            popover.set_position(Gtk.PositionType.BOTTOM);
            popover.set_offset(0, 6);
            populate_app_menu(popover);
            return popover;
        }

        public void populate_plugin_menu(Gtk.Popover popover, PluginRecord record) {
            var existing_child = popover.get_child();
            if (existing_child != null) {
                popover.set_child(null);
            }

            var box = new Gtk.Box(Gtk.Orientation.VERTICAL, 0);
            box.margin_start = 12;
            box.margin_end = 12;
            box.margin_top = 12;
            box.margin_bottom = 12;
            box.add_css_class("sidewing-menu");

            var heading = new Gtk.Label(record.definition.display_name);
            heading.halign = Gtk.Align.START;
            heading.margin_bottom = 6;
            heading.add_css_class("heading");

            box.append(heading);

            var visible_items = new Gee.ArrayList<ParsedItem>();
            foreach (var item in record.state.menu_items) {
                if (is_plugin_refresh_only_item(item)) {
                    continue;
                }
                visible_items.add(item);
            }

            if (visible_items.size == 0) {
                box.append(build_info_label("No menu items"));
            } else {
                foreach (var item in visible_items) {
                    box.append(build_item_widget(record, item));
                }
            }

            var footer_separator = new Gtk.Separator(Gtk.Orientation.HORIZONTAL);
            footer_separator.margin_top = 6;
            footer_separator.margin_bottom = 6;
            box.append(footer_separator);

            var refresh_button = new Gtk.Button.with_label("Refresh");
            refresh_button.halign = Gtk.Align.FILL;
            refresh_button.hexpand = true;
            refresh_button.add_css_class("flat");
            refresh_button.add_css_class("sidewing-menu-item");
            refresh_button.set_can_focus(false);
            align_button_label(refresh_button);
            refresh_button.clicked.connect(() => {
                dismiss_enclosing_popover(refresh_button);
                plugin_manager.refresh_record(record);
            });
            box.append(refresh_button);

            if (record.definition.variable_definitions.size > 0) {
                var edit_vars_button = new Gtk.Button.with_label("Edit Variables…");
                edit_vars_button.halign = Gtk.Align.FILL;
                edit_vars_button.hexpand = true;
                edit_vars_button.add_css_class("flat");
                edit_vars_button.add_css_class("sidewing-menu-item");
                edit_vars_button.set_can_focus(false);
                align_button_label(edit_vars_button);
                edit_vars_button.clicked.connect(() => {
                    dismiss_enclosing_popover(edit_vars_button);
                    variables_editor.present(application, record);
                });
                box.append(edit_vars_button);
            }

            if (record.state.warnings.size > 0) {
                var separator = new Gtk.Separator(Gtk.Orientation.HORIZONTAL);
                separator.margin_top = 6;
                separator.margin_bottom = 6;
                box.append(separator);
                foreach (var warning_text in record.state.warnings) {
                    var warning = build_info_label(warning_text);
                    warning.add_css_class("warning");
                    box.append(warning);
                }
            }

            popover.set_child(box);
        }

        public void populate_app_menu(Gtk.Popover popover) {
            var existing_child = popover.get_child();
            if (existing_child != null) {
                popover.set_child(null);
            }

            var box = new Gtk.Box(Gtk.Orientation.VERTICAL, 0);
            box.margin_start = 12;
            box.margin_end = 12;
            box.margin_top = 12;
            box.margin_bottom = 12;
            box.add_css_class("sidewing-menu");

            var heading = new Gtk.Label("Sidewing");
            heading.halign = Gtk.Align.START;
            heading.margin_bottom = 6;
            heading.add_css_class("heading");
            box.append(heading);

            var open_plugins_button = new Gtk.Button.with_label("Open Plugins Folder");
            open_plugins_button.halign = Gtk.Align.FILL;
            open_plugins_button.hexpand = true;
            open_plugins_button.add_css_class("flat");
            open_plugins_button.add_css_class("sidewing-menu-item");
            open_plugins_button.set_can_focus(false);
            align_button_label(open_plugins_button);
            open_plugins_button.clicked.connect(() => {
                dismiss_enclosing_popover(open_plugins_button);
                action_dispatcher.open_directory(settings_store.plugins_dir);
            });
            box.append(open_plugins_button);

            var reserve_space_row = build_menu_switch_row(
                "Reserve Space For Maximized Windows",
                settings_store.reserve_space_for_maximized_windows,
                (state) => {
                    settings_store.update_reserve_space_for_maximized_windows(state);
                    populate_app_menu(popover);
                }
            );
            box.append(reserve_space_row);

            var autostart_row = build_menu_switch_row(
                "Autostart on Login",
                desktop_integration.is_autostart_enabled(),
                (state) => {
                    if (state) {
                        desktop_integration.enable_autostart();
                    } else {
                        desktop_integration.disable_autostart();
                    }

                    populate_app_menu(popover);
                }
            );
            box.append(autostart_row);

            var reload_button = new Gtk.Button.with_label("Reload");
            reload_button.halign = Gtk.Align.FILL;
            reload_button.hexpand = true;
            reload_button.add_css_class("flat");
            reload_button.add_css_class("sidewing-menu-item");
            reload_button.set_can_focus(false);
            align_button_label(reload_button);
            reload_button.clicked.connect(() => {
                dismiss_enclosing_popover(reload_button);
                plugin_manager.reload();
            });
            box.append(reload_button);

            popover.set_child(box);
        }

        private bool is_plugin_refresh_only_item(ParsedItem item) {
            if (item.kind != ParsedItemKind.MENU_ITEM) {
                return false;
            }
            if (!item.refresh) {
                return false;
            }
            bool has_action = (item.shell_command != null && item.shell_command != "")
                || item.href != null;
            return !has_action;
        }

        private Gtk.Widget build_item_widget(PluginRecord record, ParsedItem item) {
            if (item.kind == ParsedItemKind.SEPARATOR) {
                return new Gtk.Separator(Gtk.Orientation.HORIZONTAL);
            }

            if (item.disabled) {
                var disabled_label = build_info_label(item.title);
                disabled_label.set_sensitive(false);
                return disabled_label;
            }

            var button = new Gtk.Button.with_label(item.title);
            button.halign = Gtk.Align.FILL;
            button.hexpand = true;
            button.add_css_class("flat");
            button.add_css_class("sidewing-menu-item");
            button.set_can_focus(false);
            align_button_label(button);

            if (item.depth > 0) {
                button.margin_start = (int) item.depth * 14;
            }

            button.clicked.connect(() => {
                dismiss_enclosing_popover(button);
                if (item.shell_command != null && item.shell_command != "") {
                    action_dispatcher.execute_command(
                        item.shell_command,
                        item.shell_params,
                        Path.get_dirname(record.definition.path),
                        item.terminal,
                        () => {
                            if (item.refresh) {
                                plugin_manager.refresh_record(record);
                            }
                        }
                    );
                } else if (item.href != null) {
                    action_dispatcher.open_uri(item.href);
                    if (item.refresh) {
                        plugin_manager.refresh_record(record);
                    }
                } else if (item.refresh) {
                    plugin_manager.refresh_record(record);
                }
            });

            return button;
        }

        private Gtk.Widget build_menu_switch_row(
            string label_text,
            bool active,
            owned ToggleHandler on_toggled
        ) {
            var row = new Gtk.Box(Gtk.Orientation.HORIZONTAL, 12);
            row.halign = Gtk.Align.FILL;
            row.hexpand = true;
            row.add_css_class("sidewing-menu-item");

            var label = new Gtk.Label(label_text);
            label.halign = Gtk.Align.START;
            label.hexpand = true;
            label.xalign = 0.0f;
            row.append(label);

            var toggle = new Gtk.Switch();
            toggle.halign = Gtk.Align.END;
            toggle.valign = Gtk.Align.CENTER;
            toggle.set_state(active);
            toggle.set_active(active);
            toggle.notify["active"].connect(() => {
                on_toggled(toggle.get_active());
            });
            row.append(toggle);

            return row;
        }

        private delegate void ToggleHandler(bool state);

        private void align_button_label(Gtk.Button button) {
            var child = button.get_child();
            var label = child as Gtk.Label;
            if (label != null) {
                label.xalign = 0.0f;
            }
        }

        private void dismiss_enclosing_popover(Gtk.Widget widget) {
            var ancestor = widget.get_ancestor(typeof(Gtk.Popover));
            var popover = ancestor as Gtk.Popover;
            if (popover != null) {
                popover.popdown();
            }
        }

        private Gtk.Label build_info_label(string text) {
            var label = new Gtk.Label(text);
            label.halign = Gtk.Align.START;
            label.wrap = true;
            label.xalign = 0.0f;
            return label;
        }
    }
}

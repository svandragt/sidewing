private class SidewingIndicator : Wingpanel.Indicator {
    private Gtk.EventBox display = new Gtk.EventBox();
    private Gtk.Box row = new Gtk.Box(Gtk.Orientation.HORIZONTAL, 12);
    private Gtk.Box menu = new Gtk.Box(Gtk.Orientation.VERTICAL, 4);
    private Gtk.ComboBoxText chooser = new Gtk.ComboBoxText();
    private Gtk.Stack pages = new Gtk.Stack();
    private Gee.ArrayList<Json.Array> titles = new Gee.ArrayList<Json.Array>();
    private Gee.ArrayList<Json.Array?> styles = new Gee.ArrayList<Json.Array?>();
    private Gtk.CssProvider? palette;
    private DBusConnection? bus;
    private string? owner;
    private uint subscription;
    private uint generation;
    private uint tick;
    private uint timer;
    private uint watch;
    private uint presence;

    public SidewingIndicator() {
        Object(code_name: "com.vandragt.sidewing");
        display.add(row);
        display.button_press_event.connect((event) => {
            int origin_x, origin_y;
            display.get_window().get_origin(out origin_x, out origin_y);
            int index = 0;
            foreach (var item in row.get_children()) {
                int x, y;
                if (item.translate_coordinates(display, 0, 0, out x, out y) &&
                    event.x_root >= origin_x + x &&
                    event.x_root < origin_x + x + item.get_allocated_width()) {
                    chooser.active = index;
                    break;
                }
                index++;
            }
            return false;
        });
        menu.margin = 8;
        menu.width_request = 220;
        pages.hhomogeneous = false;
        pages.vhomogeneous = false;
        menu.add(chooser);
        var scroll = new Gtk.ScrolledWindow(null, null);
        scroll.set_policy(Gtk.PolicyType.NEVER, Gtk.PolicyType.AUTOMATIC);
        scroll.propagate_natural_height = true;
        scroll.max_content_height = 450;
        scroll.add(pages);
        menu.add(scroll);
        chooser.changed.connect(() => {
            if (chooser.active_id != null) {
                pages.visible_child_name = chooser.active_id;
            }
        });
        visible = false;
        presence = Bus.own_name(BusType.SESSION, "com.vandragt.Sidewing.Indicator",
            BusNameOwnerFlags.NONE, null, null, null);
        watch = Bus.watch_name(BusType.SESSION, "com.vandragt.sidewing",
            BusNameWatcherFlags.NONE, (connection, name, unique) => {
                bus = connection;
                owner = unique;
                subscription = bus.signal_subscribe(unique, "com.vandragt.Sidewing.Plugins",
                    "Changed", "/com/vandragt/Sidewing", null, DBusSignalFlags.NONE,
                    () => reload.begin());
                reload.begin();
            }, () => disconnect_service());
    }

    private void disconnect_service() {
        generation++;
        if (subscription != 0 && bus != null) {
            bus.signal_unsubscribe(subscription);
            subscription = 0;
        }
        owner = null;
        bus = null;
        stop_rotation();
        clear_widgets();
        visible = false;
    }

    private void stop_rotation() {
        if (timer != 0) {
            Source.remove(timer);
            timer = 0;
        }
    }

    private void clear_widgets() {
        foreach (var child in row.get_children()) child.destroy();
        foreach (var child in pages.get_children()) child.destroy();
        chooser.remove_all();
        titles.clear();
        styles.clear();
    }

    private void install_palette() {
        Gdk.RGBA warn, alert;
        var context = display.get_style_context();
        if (!context.lookup_color("warning_color", out warn)) warn.parse("#fff394");
        if (!context.lookup_color("error_color", out alert)) alert.parse("#ed5353");
        palette = new Gtk.CssProvider();
        try {
            palette.load_from_data(".sidewing-warning label, .sidewing-warning image { color: %s; } ".printf(warn.to_string()) +
                ".sidewing-error label, .sidewing-error image { color: %s; }".printf(alert.to_string()));
            Gtk.StyleContext.add_provider_for_screen(Gdk.Screen.get_default(), palette,
                Gtk.STYLE_PROVIDER_PRIORITY_APPLICATION);
        } catch (Error e) {
            warning("Sidewing colours unavailable: %s", e.message);
        }
    }

    private async void reload() {
        uint request = ++generation;
        try {
            var reply = yield bus.call(owner, "/com/vandragt/Sidewing",
                "com.vandragt.Sidewing.Plugins", "GetIndicatorPlugins", null, new VariantType("(s)"),
                DBusCallFlags.NO_AUTO_START, 5000);
            if (generation != request) return;
            var parser = new Json.Parser();
            parser.load_from_data(reply.get_child_value(0).get_string());
            var root = parser.get_root();
            if (root == null || root.get_node_type() != Json.NodeType.ARRAY) return;
            rebuild(root.get_array());
        } catch (Error error) {
            if (request == generation) warning("Sidewing update failed: %s", error.message);
        }
    }

    private static Json.Array? array_member(Json.Object obj, string key) {
        var node = obj.get_member(key);
        return node != null && node.get_node_type() == Json.NodeType.ARRAY ? node.get_array() : null;
    }

    private static string? string_member(Json.Object obj, string key) {
        var node = obj.get_member(key);
        return node != null && node.get_value_type() == typeof(string) ? node.get_string() : null;
    }

    private static bool flag(Json.Object obj, string key) {
        var node = obj.get_member(key);
        return node != null && node.get_value_type() == typeof(bool) && node.get_boolean();
    }

    private void rebuild(Json.Array plugins) {
        string? selected = chooser.active_id;
        if (palette == null) install_palette();
        clear_widgets();
        bool rotates = false;
        foreach (var node in plugins.get_elements()) {
            if (node.get_node_type() != Json.NodeType.OBJECT) continue;
            var obj = node.get_object();
            var id = string_member(obj, "id");
            var name = string_member(obj, "name");
            var lines = array_member(obj, "titles");
            var items = array_member(obj, "items");
            if (id == null || name == null || items == null || lines == null ||
                lines.get_length() == 0 || pages.get_child_by_name(id) != null) continue;
            bool valid = true;
            foreach (var line in lines.get_elements()) {
                if (line.get_value_type() != typeof(string)) valid = false;
            }
            if (!valid) continue;
            titles.add(lines);
            styles.add(array_member(obj, "title_styles"));
            rotates = rotates || lines.get_length() > 1;
            var item = new Gtk.Box(Gtk.Orientation.HORIZONTAL, 4);
            var icon = new Gtk.Image();
            var label = new Gtk.Label(null);
            icon.no_show_all = true;
            label.no_show_all = true;
            item.add(icon);
            item.add(label);
            row.add(item);
            var page = new Gtk.Box(Gtk.Orientation.VERTICAL, 4);
            append_items(page, items, id, 0);
            var divider = new Gtk.Separator(Gtk.Orientation.HORIZONTAL);
            divider.margin_top = 4;
            page.add(divider);
            add_action(page, "Refresh", "Refresh", new Variant("(s)", id));
            if (flag(obj, "has_variables")) {
                add_action(page, "Edit Variables…", "EditVariables", new Variant("(s)", id));
            }
            pages.add_named(page, id);
            chooser.append(id, name.replace("-", " ").replace("_", " "));
        }
        update_labels();
        if (!rotates) {
            stop_rotation();
        } else if (timer == 0) {
            timer = Timeout.add_seconds(3, () => {
                tick++;
                update_labels();
                return Source.CONTINUE;
            });
        }
        display.show_all();
        menu.show_all();
        chooser.visible = titles.size > 1;
        if (selected == null || !chooser.set_active_id(selected)) chooser.active = 0;
        visible = titles.size > 0;
    }

    private void update_labels() {
        int index = 0;
        foreach (var child in row.get_children()) {
            var lines = titles[index];
            var styles_for_plugin = styles[index++];
            var position = tick % lines.get_length();
            string? icon_name = null;
            string? color = null;
            bool icon_only = false;
            if (styles_for_plugin != null && position < styles_for_plugin.get_length() &&
                styles_for_plugin.get_element(position).get_node_type() == Json.NodeType.OBJECT) {
                var style = styles_for_plugin.get_object_element(position);
                icon_name = string_member(style, "icon");
                color = string_member(style, "color");
                icon_only = icon_name != null && flag(style, "icon_only");
            }
            var parts = ((Gtk.Box) child).get_children();
            var icon = (Gtk.Image) parts.nth_data(0);
            var label = (Gtk.Label) parts.nth_data(1);
            var text = lines.get_string_element(position);
            label.label = text;
            label.visible = text != "" && !icon_only;
            if (icon_name != null) icon.set_from_icon_name(icon_name, Gtk.IconSize.MENU);
            icon.visible = icon_name != null;
            var classes = child.get_style_context();
            classes.remove_class("sidewing-warning");
            classes.remove_class("sidewing-error");
            if (color == "warning" || color == "error") classes.add_class("sidewing-" + color);
        }
    }

    private void append_items(Gtk.Box box, Json.Array items, string plugin, int depth) {
        foreach (var node in items.get_elements()) {
            if (node.get_node_type() != Json.NodeType.OBJECT) continue;
            var obj = node.get_object();
            var kind = string_member(obj, "kind");
            var title = string_member(obj, "title");
            var id = string_member(obj, "id");
            if (kind == "separator") {
                box.add(new Gtk.Separator(Gtk.Orientation.HORIZONTAL));
                continue;
            }
            if (kind != "text" || title == null || id == null) continue;
            Gtk.Widget widget;
            var key = string_member(obj, "action_key");
            if (key != null && flag(obj, "actionable") && !flag(obj, "disabled")) {
                widget = add_action(box, title, "Activate", new Variant("(sss)", plugin, id, key));
            } else {
                var label = new Gtk.Label(title);
                style_menu_label(label, title);
                label.margin_start = 6;
                label.sensitive = !flag(obj, "disabled");
                box.add(label);
                widget = label;
            }
            widget.margin_start += depth * 12;
            var children = array_member(obj, "children");
            if (children != null) append_items(box, children, plugin, depth + 1);
        }
    }

    private void style_menu_label(Gtk.Label label, string title) {
        label.xalign = 0;
        label.ellipsize = Pango.EllipsizeMode.END;
        label.max_width_chars = 46;
        label.tooltip_text = title;
    }

    private Gtk.Button add_action(Gtk.Box page, string title, string method, Variant args) {
        var button = new Gtk.Button.with_label(title);
        style_menu_label((Gtk.Label) button.get_child(), title);
        button.relief = Gtk.ReliefStyle.NONE;
        button.clicked.connect(() => {
            invoke.begin(method, args);
            close();
        });
        page.add(button);
        return button;
    }

    private async void invoke(string method, Variant args) {
        if (owner == null) return;
        try {
            yield bus.call(owner, "/com/vandragt/Sidewing", "com.vandragt.Sidewing.Plugins",
                method, args, VariantType.UNIT, DBusCallFlags.NO_AUTO_START, 5000);
        } catch (Error error) {
            warning("Sidewing %s failed: %s", method, error.message);
        }
    }

    public override Gtk.Widget get_display_widget() { return display; }
    public override Gtk.Widget? get_widget() { return menu; }
    public override void opened() {}
    public override void closed() {}

    ~SidewingIndicator() {
        Bus.unwatch_name(watch);
        Bus.unown_name(presence);
        disconnect_service();
        if (palette != null) {
            Gtk.StyleContext.remove_provider_for_screen(Gdk.Screen.get_default(), palette);
        }
    }
}

public Wingpanel.Indicator? get_indicator(Module module, Wingpanel.IndicatorManager.ServerType server_type) {
    return server_type == Wingpanel.IndicatorManager.ServerType.SESSION ? new SidewingIndicator() : null;
}

namespace Sidewing {
    private class MenuNode {
        public ParsedItem item;
        public string id;
        public Gee.ArrayList<MenuNode> children = new Gee.ArrayList<MenuNode>();

        public MenuNode(ParsedItem item, string id) {
            this.item = item;
            this.id = id;
        }
    }

    public class PluginJson {
        public static string serialize(Gee.List<PluginRecord> records) {
            var builder = new Json.Builder();
            builder.begin_array();
            foreach (var record in records) {
                builder.begin_object();
                builder.set_member_name("id").add_string_value(record.definition.path);
                builder.set_member_name("name").add_string_value(record.definition.display_name);
                var titles = record.get_display_titles();
                var icons = record.get_display_icons();
                var colors = record.get_display_colors();
                // An icon-only title carries the plugin name: an indicator without icon support would show no text.
                builder.set_member_name("titles").begin_array();
                for (int i = 0; i < titles.size; i++) {
                    builder.add_string_value(
                        is_icon_only(titles.get(i), icons.get(i)) ? record.definition.display_name : titles.get(i)
                    );
                }
                builder.end_array();
                // Parallel to "titles"; old indicators ignore it.
                builder.set_member_name("title_styles").begin_array();
                for (int i = 0; i < icons.size; i++) {
                    builder.begin_object();
                    if (icons.get(i) != null) {
                        builder.set_member_name("icon").add_string_value(icons.get(i));
                    }
                    if (is_icon_only(titles.get(i), icons.get(i))) {
                        builder.set_member_name("icon_only").add_boolean_value(true);
                    }
                    if (colors.get(i) != null) {
                        builder.set_member_name("color").add_string_value(colors.get(i));
                    }
                    builder.end_object();
                }
                builder.end_array();
                builder.set_member_name("has_variables").add_boolean_value(
                    record.definition.variable_definitions.size > 0
                );
                builder.set_member_name("items").begin_array();
                add_nodes(builder, build_tree(record.state.menu_items));
                builder.end_array();
                builder.end_object();
            }
            builder.end_array();

            var generator = new Json.Generator();
            generator.root = builder.get_root();
            return generator.to_data(null);
        }

        private static bool is_icon_only(string title, string? icon) {
            return title == "" && icon != null;
        }

        // Resolves an item id from serialize(); null when the id does not name an item.
        public static ParsedItem? find_item(PluginRecord record, string item_id) {
            var level = build_tree(record.state.menu_items);
            MenuNode? node = null;
            foreach (string segment in item_id.split("/")) {
                int index;
                // The round trip rejects forms the ids never use, such as "+1", "01" and " 1".
                if (!int.try_parse(segment, out index) || index.to_string() != segment) {
                    return null;
                }
                if (node != null) {
                    level = node.children;
                }
                if (index < 0 || index >= level.size) {
                    return null;
                }
                node = level.get(index);
            }
            return node != null ? node.item : null;
        }

        // Ids count siblings in the full tree, so hiding an item never renumbers the others.
        private static Gee.ArrayList<MenuNode> build_tree(Gee.List<ParsedItem> items) {
            var roots = new Gee.ArrayList<MenuNode>();
            var ancestors = new Gee.ArrayList<MenuNode>();
            foreach (var item in items) {
                if (item.kind == ParsedItemKind.SEPARATOR) {
                    ancestors.clear();
                }
                while (ancestors.size > 0 && ancestors.last().item.depth >= item.depth) {
                    ancestors.remove_at(ancestors.size - 1);
                }

                var siblings = roots;
                string prefix = "";
                if (ancestors.size > 0) {
                    siblings = ancestors.last().children;
                    prefix = ancestors.last().id + "/";
                }
                var node = new MenuNode(item, prefix + siblings.size.to_string());
                siblings.add(node);
                if (item.kind != ParsedItemKind.SEPARATOR) {
                    ancestors.add(node);
                }
            }
            return roots;
        }

        public static string action_key(ParsedItem item) {
            var fields = new Gee.ArrayList<string>();
            fields.add(item.title);
            fields.add(item.href ?? "");
            fields.add(item.shell_command ?? "");
            fields.add(item.terminal.to_string());
            fields.add(item.refresh.to_string());
            fields.add_all(item.shell_params);
            var value = new Variant.strv(fields.to_array());
            return Checksum.compute_for_string(ChecksumType.SHA256, value.print(true));
        }

        // Promote children of hidden items into the containing JSON array.
        private static void add_nodes(Json.Builder builder, Gee.List<MenuNode> nodes) {
            foreach (var node in nodes) {
                var item = node.item;
                if (item.is_refresh_only) {
                    add_nodes(builder, node.children);
                    continue;
                }

                bool separator = item.kind == ParsedItemKind.SEPARATOR;
                builder.begin_object();
                builder.set_member_name("id").add_string_value(node.id);
                builder.set_member_name("kind").add_string_value(separator ? "separator" : "text");
                builder.set_member_name("title").add_string_value(item.title);
                builder.set_member_name("disabled").add_boolean_value(item.disabled);
                builder.set_member_name("actionable").add_boolean_value(
                    !separator && !item.disabled && item.has_action
                );
                if (item.has_action && !item.disabled && !separator) {
                    builder.set_member_name("action_key").add_string_value(action_key(item));
                }
                builder.set_member_name("children").begin_array();
                add_nodes(builder, node.children);
                builder.end_array();
                builder.end_object();
            }
        }
    }
}

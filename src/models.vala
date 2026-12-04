namespace Sidewing {
    public enum ParsedItemKind {
        BAR_LINE,
        MENU_ITEM,
        SEPARATOR
    }

    public enum PluginVariableType {
        STRING,
        NUMBER,
        BOOLEAN,
        SELECT
    }

    public class MonitorInfo : Object {
        public string id { get; construct set; }
        public string display_name { get; construct set; }
        public string? connector { get; construct set; }
        public int x { get; construct set; }
        public int y { get; construct set; }
        public int width { get; construct set; }
        public int height { get; construct set; }
        public bool primary { get; construct set; }

        public MonitorInfo(
            string id,
            string display_name,
            string? connector,
            int x,
            int y,
            int width,
            int height,
            bool primary
        ) {
            Object(
                id: id,
                display_name: display_name,
                connector: connector,
                x: x,
                y: y,
                width: width,
                height: height,
                primary: primary
            );
        }
    }

    public class PluginDefinition : Object {
        public string path { get; construct set; }
        public string filename { get; construct set; }
        public string display_name { get; construct set; }
        public uint refresh_seconds { get; construct set; }
        public Gee.ArrayList<PluginVariableDefinition> variable_definitions { get; construct set; }
        public bool enabled { get; set; default = true; }

        public PluginDefinition(
            string path,
            string filename,
            string display_name,
            uint refresh_seconds,
            Gee.ArrayList<PluginVariableDefinition>? variable_definitions = null
        ) {
            Object(
                path: path,
                filename: filename,
                display_name: display_name,
                refresh_seconds: refresh_seconds,
                variable_definitions: variable_definitions ?? new Gee.ArrayList<PluginVariableDefinition>()
            );
        }
    }

    public class PluginVariableDefinition : Object {
        public PluginVariableType variable_type { get; construct set; }
        public string name { get; construct set; }
        public string default_value { get; construct set; }
        public string description { get; construct set; }
        public Gee.ArrayList<string> options { get; construct set; }

        public PluginVariableDefinition(
            PluginVariableType variable_type,
            string name,
            string default_value,
            string description,
            Gee.ArrayList<string>? options = null
        ) {
            Object(
                variable_type: variable_type,
                name: name,
                default_value: default_value,
                description: description,
                options: options ?? new Gee.ArrayList<string>()
            );
        }
    }

    public class PluginRunResult : Object {
        public string stdout_text { get; construct set; }
        public string stderr_text { get; construct set; }
        public int exit_code { get; construct set; }
        public bool timed_out { get; construct set; }
        public bool missing_executable { get; construct set; }

        public PluginRunResult(
            string stdout_text = "",
            string stderr_text = "",
            int exit_code = 0,
            bool timed_out = false,
            bool missing_executable = false
        ) {
            Object(
                stdout_text: stdout_text,
                stderr_text: stderr_text,
                exit_code: exit_code,
                timed_out: timed_out,
                missing_executable: missing_executable
            );
        }
    }

    public class ParsedItem : Object {
        public ParsedItemKind kind { get; construct set; }
        public string title { get; construct set; }
        public uint depth { get; construct set; }
        public bool refresh { get; construct set; }
        public string? href { get; construct set; }
        public string? shell_command { get; construct set; }
        public Gee.ArrayList<string> shell_params { get; construct set; }
        public bool terminal { get; construct set; }
        public bool disabled { get; construct set; }
        // Maximum characters to show; 0 means no limit.
        public int length { get; construct set; }
        public string? icon { get; construct set; }
        // Only "warning" or "error"; the parser drops anything else.
        public string? color { get; construct set; }

        public bool has_action {
            get {
                return (shell_command != null && shell_command != "") || href != null;
            }
        }

        // Items whose only effect is refresh=true are hidden: the popover footer's Refresh covers them.
        public bool is_refresh_only {
            get {
                return kind == ParsedItemKind.MENU_ITEM && refresh && !has_action;
            }
        }

        public string display_title {
            owned get {
                if (length <= 0 || title.char_count() <= length) {
                    return title;
                }

                return title.substring(0, title.index_of_nth_char(length)) + "…";
            }
        }

        public ParsedItem(
            ParsedItemKind kind,
            string title,
            uint depth = 0,
            bool refresh = false,
            string? href = null,
            string? shell_command = null,
            Gee.ArrayList<string>? shell_params = null,
            bool terminal = false,
            bool disabled = false,
            int length = 0,
            string? icon = null,
            string? color = null
        ) {
            Object(
                kind: kind,
                title: title,
                depth: depth,
                refresh: refresh,
                href: href,
                shell_command: shell_command,
                shell_params: shell_params ?? new Gee.ArrayList<string>(),
                terminal: terminal,
                disabled: disabled,
                length: length,
                icon: icon,
                color: color
            );
        }
    }

    public class ParsedPluginState : Object {
        public string visible_title { get; set; default = "Sidewing"; }
        public Gee.ArrayList<ParsedItem> bar_items { get; private set; }
        public Gee.ArrayList<ParsedItem> menu_items { get; private set; }
        public Gee.ArrayList<string> warnings { get; private set; }
        public string stderr_text { get; set; default = ""; }

        public ParsedPluginState() {
            bar_items = new Gee.ArrayList<ParsedItem>();
            menu_items = new Gee.ArrayList<ParsedItem>();
            warnings = new Gee.ArrayList<string>();
        }
    }

    public class PluginRecord : Object {
        public PluginDefinition definition { get; construct set; }
        public ParsedPluginState state { get; set; }
        public uint refresh_source_id { get; set; default = 0; }
        public bool run_in_progress { get; set; default = false; }
        public bool refresh_queued { get; set; default = false; }

        public PluginRecord(PluginDefinition definition) {
            Object(
                definition: definition,
                state: new ParsedPluginState()
            );
        }

        // The titles the bar rotates through; the placeholder "Sidewing" and "" without an icon show the plugin name.
        public Gee.ArrayList<string> get_display_titles() {
            var titles = new Gee.ArrayList<string>();
            foreach (var item in state.bar_items) {
                titles.add(title_or_name(item.display_title, item.icon));
            }
            if (titles.size == 0) {
                titles.add(title_or_name(state.visible_title, null));
            }
            return titles;
        }

        // Same length and order as get_display_titles(); null where a title has no icon.
        public Gee.ArrayList<string?> get_display_icons() {
            var icons = new Gee.ArrayList<string?>();
            foreach (var item in state.bar_items) {
                icons.add(item.icon);
            }
            if (icons.size == 0) {
                icons.add(null);
            }
            return icons;
        }

        // Same length and order as get_display_titles(); null where a title has no colour.
        public Gee.ArrayList<string?> get_display_colors() {
            var colors = new Gee.ArrayList<string?>();
            foreach (var item in state.bar_items) {
                colors.add(item.color);
            }
            if (colors.size == 0) {
                colors.add(null);
            }
            return colors;
        }

        private string title_or_name(string text, string? icon) {
            return text == "Sidewing" || (text == "" && icon == null) ? definition.display_name : text;
        }
    }
}

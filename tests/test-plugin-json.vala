using Sidewing;

private PluginRecord make_record(string output, string name = "clock") {
    var definition = new PluginDefinition(@"/plugins/$(name).1s.sh", @"$(name).1s.sh", name, 1);
    var record = new PluginRecord(definition);
    record.state = new XbarParser().parse(output);
    return record;
}

private Json.Object plugin_object(PluginRecord record) {
    var records = new Gee.ArrayList<PluginRecord>();
    records.add(record);
    try {
        var parser = new Json.Parser();
        parser.load_from_data(PluginJson.serialize(records));
        var array = parser.get_root().get_array();
        assert_cmpint((int) array.get_length(), CompareOperator.EQ, 1);
        return array.get_object_element(0).ref();
    } catch (Error err) {
        Test.fail_printf("serialised output is not valid JSON: %s", err.message);
        return new Json.Object();
    }
}

private void test_plugin_fields() {
    var record = make_record("Hi\n---\nItem | href=https://example.com");
    var obj = plugin_object(record);

    assert_cmpstr(obj.get_string_member("id"), CompareOperator.EQ, "/plugins/clock.1s.sh");
    assert_cmpstr(obj.get_string_member("name"), CompareOperator.EQ, "clock");
    assert_false(obj.get_boolean_member("has_variables"));
    assert_cmpint((int) obj.get_array_member("titles").get_length(), CompareOperator.EQ, 1);
    assert_cmpstr(obj.get_array_member("titles").get_string_element(0), CompareOperator.EQ, "Hi");
}

private void test_has_variables() {
    var record = make_record("Hi");
    record.definition.variable_definitions.add(
        new PluginVariableDefinition(PluginVariableType.STRING, "VAR_A", "x", "desc")
    );

    assert_true(plugin_object(record).get_boolean_member("has_variables"));
}

private void test_nested_items_get_path_ids() {
    var record = make_record("T\n---\nA\n--A1\n--A2\n----A2a\n---\nB | href=https://example.com");
    var items = plugin_object(record).get_array_member("items");

    assert_cmpint((int) items.get_length(), CompareOperator.EQ, 3);
    var a = items.get_object_element(0);
    assert_cmpstr(a.get_string_member("id"), CompareOperator.EQ, "0");
    assert_cmpstr(a.get_string_member("kind"), CompareOperator.EQ, "text");
    assert_cmpstr(a.get_string_member("title"), CompareOperator.EQ, "A");
    var children = a.get_array_member("children");
    assert_cmpint((int) children.get_length(), CompareOperator.EQ, 2);
    assert_cmpstr(children.get_object_element(0).get_string_member("id"), CompareOperator.EQ, "0/0");
    assert_cmpstr(children.get_object_element(1).get_string_member("id"), CompareOperator.EQ, "0/1");
    var grandchild = children.get_object_element(1).get_array_member("children").get_object_element(0);
    assert_cmpstr(grandchild.get_string_member("id"), CompareOperator.EQ, "0/1/0");
    assert_cmpstr(grandchild.get_string_member("title"), CompareOperator.EQ, "A2a");

    var separator = items.get_object_element(1);
    assert_cmpstr(separator.get_string_member("kind"), CompareOperator.EQ, "separator");
    assert_false(separator.get_boolean_member("actionable"));
    assert_cmpstr(separator.get_string_member("id"), CompareOperator.EQ, "1");
    assert_cmpstr(items.get_object_element(2).get_string_member("id"), CompareOperator.EQ, "2");
}

private void test_disabled_and_actionable() {
    var record = make_record("T\n---\nOff | disabled=true\nPlain\nGo | href=https://example.com\nRun | shell=/bin/true");
    var items = plugin_object(record).get_array_member("items");

    assert_true(items.get_object_element(0).get_boolean_member("disabled"));
    assert_false(items.get_object_element(0).get_boolean_member("actionable"));
    assert_false(items.get_object_element(1).get_boolean_member("disabled"));
    assert_false(items.get_object_element(1).get_boolean_member("actionable"));
    assert_true(items.get_object_element(2).get_boolean_member("actionable"));
    assert_true(items.get_object_element(3).get_boolean_member("actionable"));
}

private void test_refresh_only_item_is_hidden_and_ids_stay_stable() {
    var record = make_record("T\n---\nRefresh | refresh=true\nOpen | href=https://example.com\nBoth | refresh=true href=https://example.com");
    var items = plugin_object(record).get_array_member("items");

    assert_cmpint((int) items.get_length(), CompareOperator.EQ, 2);
    assert_cmpstr(items.get_object_element(0).get_string_member("title"), CompareOperator.EQ, "Open");
    assert_cmpstr(items.get_object_element(0).get_string_member("id"), CompareOperator.EQ, "1");
    assert_cmpstr(items.get_object_element(1).get_string_member("id"), CompareOperator.EQ, "2");
}

private void test_children_of_hidden_item_move_up() {
    var record = make_record("T\n---\nRefresh | refresh=true\n--Child | href=https://example.com");
    var items = plugin_object(record).get_array_member("items");

    assert_cmpint((int) items.get_length(), CompareOperator.EQ, 1);
    assert_cmpstr(items.get_object_element(0).get_string_member("id"), CompareOperator.EQ, "0/0");
}

private void test_empty_output() {
    var obj = plugin_object(make_record(""));

    assert_cmpint((int) obj.get_array_member("items").get_length(), CompareOperator.EQ, 0);
    assert_cmpint((int) obj.get_array_member("titles").get_length(), CompareOperator.EQ, 1);
    assert_cmpstr(obj.get_array_member("titles").get_string_element(0), CompareOperator.EQ, "clock");
}

private void test_empty_title_falls_back_to_plugin_name() {
    var record = make_record("", "disk");
    record.state.bar_items.add(new ParsedItem(ParsedItemKind.BAR_LINE, ""));
    record.state.bar_items.add(new ParsedItem(ParsedItemKind.BAR_LINE, "Sidewing"));
    record.state.bar_items.add(new ParsedItem(ParsedItemKind.BAR_LINE, "50%"));
    var titles = plugin_object(record).get_array_member("titles");

    assert_cmpint((int) titles.get_length(), CompareOperator.EQ, 3);
    assert_cmpstr(titles.get_string_element(0), CompareOperator.EQ, "disk");
    assert_cmpstr(titles.get_string_element(1), CompareOperator.EQ, "disk");
    assert_cmpstr(titles.get_string_element(2), CompareOperator.EQ, "50%");
}

private void test_titles_apply_length() {
    var obj = plugin_object(make_record("Hello world | length=5\nTwo"));
    var titles = obj.get_array_member("titles");

    assert_cmpstr(titles.get_string_element(0), CompareOperator.EQ, "Hello…");
    assert_cmpstr(titles.get_string_element(1), CompareOperator.EQ, "Two");
}

private void test_markup_characters_come_through_unchanged() {
    var obj = plugin_object(make_record("<b>&\n---\n<i>&amp; | href=https://example.com"));

    assert_cmpstr(obj.get_array_member("titles").get_string_element(0), CompareOperator.EQ, "<b>&");
    assert_cmpstr(
        obj.get_array_member("items").get_object_element(0).get_string_member("title"),
        CompareOperator.EQ,
        "<i>&amp;"
    );
}

private void test_find_item_resolves_the_serialised_ids() {
    var record = make_record("T\n---\nRefresh | refresh=true\nA\n--A1 | href=https://example.com\n---\nB");

    assert_cmpstr(PluginJson.find_item(record, "1").title, CompareOperator.EQ, "A");
    assert_cmpstr(PluginJson.find_item(record, "1/0").title, CompareOperator.EQ, "A1");
    assert_cmpstr(PluginJson.find_item(record, "3").title, CompareOperator.EQ, "B");
}

private void test_find_item_rejects_unknown_ids() {
    var record = make_record("T\n---\nA\n--A1");
    string[] ids = { "", "9", "-1", "0/5", "0/", "/0", "a", "0//0", "0/0/0", "1x", " 0" };

    foreach (string id in ids) {
        assert_null(PluginJson.find_item(record, id));
    }
}

private void test_title_styles_match_titles_one_to_one() {
    var obj = plugin_object(make_record(
        "Disk | icon=drive-harddisk-symbolic color=warning\nPlain\nIcon only | icon=a-symbolic\nRed | color=error\nBad | color=red"
    ));
    var titles = obj.get_array_member("titles");
    var styles = obj.get_array_member("title_styles");

    assert_cmpint((int) styles.get_length(), CompareOperator.EQ, (int) titles.get_length());
    assert_cmpint((int) styles.get_length(), CompareOperator.EQ, 5);
    var first = styles.get_object_element(0);
    assert_cmpstr(first.get_string_member("icon"), CompareOperator.EQ, "drive-harddisk-symbolic");
    assert_cmpstr(first.get_string_member("color"), CompareOperator.EQ, "warning");
    assert_cmpint((int) styles.get_object_element(1).get_size(), CompareOperator.EQ, 0);
    var icon_only = styles.get_object_element(2);
    assert_cmpstr(icon_only.get_string_member("icon"), CompareOperator.EQ, "a-symbolic");
    assert_false(icon_only.has_member("color"));
    assert_false(icon_only.has_member("icon_only"));
    var color_only = styles.get_object_element(3);
    assert_cmpstr(color_only.get_string_member("color"), CompareOperator.EQ, "error");
    assert_false(color_only.has_member("icon"));
    assert_cmpint((int) styles.get_object_element(4).get_size(), CompareOperator.EQ, 0);
    assert_cmpstr(titles.get_string_element(0), CompareOperator.EQ, "Disk");
}

private void test_title_styles_for_fallback_title_is_one_empty_object() {
    var styles = plugin_object(make_record("")).get_array_member("title_styles");

    assert_cmpint((int) styles.get_length(), CompareOperator.EQ, 1);
    assert_cmpint((int) styles.get_object_element(0).get_size(), CompareOperator.EQ, 0);
}

private void test_icon_only_title_uses_plugin_name_with_flag() {
    var obj = plugin_object(make_record("| icon=network-workgroup-symbolic\n| color=warning\n| icon=a-symbolic color=error", "ip"));
    var titles = obj.get_array_member("titles");
    var styles = obj.get_array_member("title_styles");

    assert_cmpint((int) titles.get_length(), CompareOperator.EQ, 3);
    assert_cmpstr(titles.get_string_element(0), CompareOperator.EQ, "ip");
    assert_cmpstr(titles.get_string_element(1), CompareOperator.EQ, "ip");
    assert_cmpstr(titles.get_string_element(2), CompareOperator.EQ, "ip");
    var icon_only = styles.get_object_element(0);
    assert_cmpstr(icon_only.get_string_member("icon"), CompareOperator.EQ, "network-workgroup-symbolic");
    assert_true(icon_only.get_boolean_member("icon_only"));
    assert_false(styles.get_object_element(1).has_member("icon_only"));
    var icon_and_colour = styles.get_object_element(2);
    assert_true(icon_and_colour.get_boolean_member("icon_only"));
    assert_cmpstr(icon_and_colour.get_string_member("color"), CompareOperator.EQ, "error");
}

private void test_display_icons_and_colors_match_titles() {
    var record = make_record("A | icon=x color=error\nB");
    var icons = record.get_display_icons();
    var colors = record.get_display_colors();

    assert_cmpint(icons.size, CompareOperator.EQ, record.get_display_titles().size);
    assert_cmpint(colors.size, CompareOperator.EQ, icons.size);
    assert_cmpstr(icons.get(0), CompareOperator.EQ, "x");
    assert_cmpstr(colors.get(0), CompareOperator.EQ, "error");
    assert_null(icons.get(1));
    assert_null(colors.get(1));
    assert_cmpint(make_record("").get_display_icons().size, CompareOperator.EQ, 1);
    assert_null(make_record("").get_display_icons().get(0));
    assert_null(make_record("").get_display_colors().get(0));
}

private int main(string[] args) {
    Test.init(ref args);
    Test.add_func("/plugin-json/stale-action", () => {
        var first = plugin_object(make_record("T\n---\nOpen | shell=tool param1=a"));
        var second = plugin_object(make_record("T\n---\nOpen | shell=tool param1=b"));
        assert(first.get_array_member("items").get_object_element(0).get_string_member("action_key") !=
               second.get_array_member("items").get_object_element(0).get_string_member("action_key"));
    });
    Test.add_func("/plugin-json/plugin-fields", test_plugin_fields);
    Test.add_func("/plugin-json/has-variables", test_has_variables);
    Test.add_func("/plugin-json/nested-items-get-path-ids", test_nested_items_get_path_ids);
    Test.add_func("/plugin-json/disabled-and-actionable", test_disabled_and_actionable);
    Test.add_func("/plugin-json/refresh-only-item-hidden", test_refresh_only_item_is_hidden_and_ids_stay_stable);
    Test.add_func("/plugin-json/children-of-hidden-item-move-up", test_children_of_hidden_item_move_up);
    Test.add_func("/plugin-json/empty-output", test_empty_output);
    Test.add_func("/plugin-json/empty-title-falls-back", test_empty_title_falls_back_to_plugin_name);
    Test.add_func("/plugin-json/titles-apply-length", test_titles_apply_length);
    Test.add_func("/plugin-json/markup-unchanged", test_markup_characters_come_through_unchanged);
    Test.add_func("/plugin-json/find-item", test_find_item_resolves_the_serialised_ids);
    Test.add_func("/plugin-json/find-item-rejects-unknown-ids", test_find_item_rejects_unknown_ids);
    Test.add_func("/plugin-json/title-styles-match-titles", test_title_styles_match_titles_one_to_one);
    Test.add_func("/plugin-json/title-styles-fallback", test_title_styles_for_fallback_title_is_one_empty_object);
    Test.add_func("/plugin-json/icon-only-title-uses-plugin-name-with-flag", test_icon_only_title_uses_plugin_name_with_flag);
    Test.add_func("/plugin-json/display-icons-and-colors", test_display_icons_and_colors_match_titles);
    return Test.run();
}

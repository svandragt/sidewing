using Sidewing;

private ParsedPluginState parse(string output) {
    return new XbarParser().parse(output);
}

private void test_length_cuts_and_adds_ellipsis() {
    var item = parse("Hello world | length=5").bar_items.get(0);

    assert_cmpstr(item.title, CompareOperator.EQ, "Hello world");
    assert_cmpstr(item.display_title, CompareOperator.EQ, "Hello…");
}

private void test_length_leaves_short_title_unchanged() {
    assert_cmpstr(parse("Hi | length=5").bar_items.get(0).display_title, CompareOperator.EQ, "Hi");
    assert_cmpstr(parse("Hello | length=5").bar_items.get(0).display_title, CompareOperator.EQ, "Hello");
}

private void test_length_counts_characters_not_bytes() {
    assert_cmpstr(parse("héllo wörld | length=4").bar_items.get(0).display_title, CompareOperator.EQ, "héll…");
    assert_cmpstr(parse("日本語テキスト | length=3").bar_items.get(0).display_title, CompareOperator.EQ, "日本語…");
    assert_cmpstr(parse("日本語 | length=3").bar_items.get(0).display_title, CompareOperator.EQ, "日本語");
}

private void test_length_accepts_quoted_value() {
    assert_cmpstr(parse("Hello world | length=\"5\"").bar_items.get(0).display_title, CompareOperator.EQ, "Hello…");
}

private void test_invalid_length_is_ignored() {
    string[] values = { "abc", "0", "-3", "5x", "" };
    foreach (string value in values) {
        var item = parse(@"Hello world | length=$(value)").bar_items.get(0);
        assert_cmpstr(item.display_title, CompareOperator.EQ, "Hello world");
    }
}

private void test_several_titles_keep_order_and_own_metadata() {
    var state = parse("One one | length=3\nTwo\n\nThree three | color=red length=5\n---\nItem | href=https://example.com\n");

    assert_cmpint(state.bar_items.size, CompareOperator.EQ, 3);
    assert_cmpstr(state.bar_items.get(0).title, CompareOperator.EQ, "One one");
    assert_cmpstr(state.bar_items.get(0).display_title, CompareOperator.EQ, "One…");
    assert_cmpstr(state.bar_items.get(1).display_title, CompareOperator.EQ, "Two");
    assert_cmpstr(state.bar_items.get(2).title, CompareOperator.EQ, "Three three");
    assert_cmpstr(state.bar_items.get(2).display_title, CompareOperator.EQ, "Three…");
    assert_cmpstr(state.visible_title, CompareOperator.EQ, "One one");
    assert_cmpint(state.menu_items.size, CompareOperator.EQ, 1);
    assert_cmpstr(state.menu_items.get(0).href, CompareOperator.EQ, "https://example.com");
}

private void test_single_title_still_works() {
    var state = parse("Only title | length=20\n---\nItem\n--Child");

    assert_cmpint(state.bar_items.size, CompareOperator.EQ, 1);
    assert_cmpstr(state.bar_items.get(0).display_title, CompareOperator.EQ, "Only title");
    assert_cmpstr(state.visible_title, CompareOperator.EQ, "Only title");
    assert_cmpint(state.menu_items.size, CompareOperator.EQ, 2);
    assert_cmpint((int) state.menu_items.get(1).depth, CompareOperator.EQ, 1);
}

private void test_output_without_separator_is_all_title_lines() {
    var state = parse("alpha\nbravo | length=2\ncharlie\n");

    assert_cmpint(state.bar_items.size, CompareOperator.EQ, 3);
    assert_cmpint(state.menu_items.size, CompareOperator.EQ, 0);
    assert_cmpstr(state.visible_title, CompareOperator.EQ, "alpha");
    assert_cmpstr(state.bar_items.get(1).display_title, CompareOperator.EQ, "br…");
    assert_cmpstr(state.bar_items.get(2).display_title, CompareOperator.EQ, "charlie");
}

private void test_icon_and_color_are_parsed_on_title_and_menu_lines() {
    var state = parse("Disk | icon=drive-harddisk-symbolic color=warning\n---\nItem | icon=go-next-symbolic color=error");

    var bar = state.bar_items.get(0);
    assert_cmpstr(bar.title, CompareOperator.EQ, "Disk");
    assert_cmpstr(bar.icon, CompareOperator.EQ, "drive-harddisk-symbolic");
    assert_cmpstr(bar.color, CompareOperator.EQ, "warning");
    var menu = state.menu_items.get(0);
    assert_cmpstr(menu.icon, CompareOperator.EQ, "go-next-symbolic");
    assert_cmpstr(menu.color, CompareOperator.EQ, "error");
}

private void test_lines_without_icon_or_color_have_none() {
    var item = parse("Hi | length=5").bar_items.get(0);

    assert_null(item.icon);
    assert_null(item.color);
}

private void test_color_other_than_warning_or_error_is_dropped() {
    string[] values = { "red", "#fff", "Warning", "warning2", "" };
    foreach (string value in values) {
        var item = parse(@"Hi | icon=x color=$(value)").bar_items.get(0);
        assert_null(item.color);
        assert_cmpstr(item.icon, CompareOperator.EQ, "x");
    }
}

private void test_icon_and_color_accept_quoted_values() {
    var item = parse("Hi | icon=\"drive-harddisk-symbolic\" color=\"error\"").bar_items.get(0);

    assert_cmpstr(item.icon, CompareOperator.EQ, "drive-harddisk-symbolic");
    assert_cmpstr(item.color, CompareOperator.EQ, "error");
}

private void test_empty_icon_is_ignored() {
    assert_null(parse("Hi | icon=\"\"").bar_items.get(0).icon);
    assert_null(parse("Hi | icon=").bar_items.get(0).icon);
}

private void test_icon_only_line_is_a_bar_item_with_empty_title() {
    var state = parse("| icon=network-workgroup-symbolic\n---\nItem");

    assert_cmpint(state.bar_items.size, CompareOperator.EQ, 1);
    assert_cmpstr(state.bar_items.get(0).title, CompareOperator.EQ, "");
    assert_cmpstr(state.bar_items.get(0).icon, CompareOperator.EQ, "network-workgroup-symbolic");
}

private int main(string[] args) {
    Test.init(ref args);
    Test.add_func("/xbar-parser/length-cuts-and-adds-ellipsis", test_length_cuts_and_adds_ellipsis);
    Test.add_func("/xbar-parser/length-leaves-short-title", test_length_leaves_short_title_unchanged);
    Test.add_func("/xbar-parser/length-counts-characters", test_length_counts_characters_not_bytes);
    Test.add_func("/xbar-parser/length-accepts-quoted-value", test_length_accepts_quoted_value);
    Test.add_func("/xbar-parser/invalid-length-is-ignored", test_invalid_length_is_ignored);
    Test.add_func("/xbar-parser/several-titles", test_several_titles_keep_order_and_own_metadata);
    Test.add_func("/xbar-parser/single-title", test_single_title_still_works);
    Test.add_func("/xbar-parser/no-separator", test_output_without_separator_is_all_title_lines);
    Test.add_func("/xbar-parser/icon-and-color", test_icon_and_color_are_parsed_on_title_and_menu_lines);
    Test.add_func("/xbar-parser/no-icon-or-color", test_lines_without_icon_or_color_have_none);
    Test.add_func("/xbar-parser/color-allow-list", test_color_other_than_warning_or_error_is_dropped);
    Test.add_func("/xbar-parser/icon-and-color-quoted", test_icon_and_color_accept_quoted_values);
    Test.add_func("/xbar-parser/empty-icon-ignored", test_empty_icon_is_ignored);
    Test.add_func("/xbar-parser/icon-only-line", test_icon_only_line_is_a_bar_item_with_empty_title);
    return Test.run();
}

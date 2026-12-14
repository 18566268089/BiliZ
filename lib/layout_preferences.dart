/// Two independent layout preferences shared by both browsing tabs.
enum BrowseLayout { list, grid }

enum BrowseArea { groups, items }

class LayoutPreferences {
  const LayoutPreferences({
    this.groups = BrowseLayout.list,
    this.items = BrowseLayout.list,
  });

  static const groupsKey = 'browse_groups_layout_v1';
  static const itemsKey = 'browse_items_layout_v1';
  final BrowseLayout groups, items;

  static String keyFor(BrowseArea area) =>
      area == BrowseArea.groups ? groupsKey : itemsKey;

  BrowseLayout at(BrowseArea area) =>
      area == BrowseArea.groups ? groups : items;

  LayoutPreferences withLayout(BrowseArea area, BrowseLayout layout) =>
      LayoutPreferences(
        groups: area == BrowseArea.groups ? layout : groups,
        items: area == BrowseArea.items ? layout : items,
      );

  factory LayoutPreferences.restore(String? groups, String? items) =>
      LayoutPreferences(groups: _decode(groups), items: _decode(items));

  static BrowseLayout _decode(String? value) =>
      value == BrowseLayout.grid.name ? BrowseLayout.grid : BrowseLayout.list;
}

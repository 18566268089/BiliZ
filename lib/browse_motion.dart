import 'package:material_ui/material_ui.dart';

class BrowseTabs extends StatelessWidget {
  const BrowseTabs({super.key, required this.index, required this.children});
  final int index;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final duration = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 210);
    return ClipRect(
      child: Stack(
        fit: StackFit.expand,
        children: [
          for (var i = 0; i < children.length; i++)
            IgnorePointer(
              ignoring: i != index,
              child: ExcludeFocus(
                excluding: i != index,
                child: ExcludeSemantics(
                  excluding: i != index,
                  child: AnimatedSlide(
                    offset: Offset((i - index) * .035, 0),
                    duration: duration,
                    curve: Curves.easeOutCubic,
                    child: AnimatedOpacity(
                      opacity: i == index ? 1 : 0,
                      duration: duration,
                      curve: Curves.easeOutCubic,
                      child: TickerMode(
                        enabled: i == index,
                        child: children[i],
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class BrowseRows {
  const BrowseRows(this.row, this.tile, {this.gap = 0});
  final double row, tile, gap;
  static const gridGap = 12.0;

  double convertOffset(double offset, {required bool toGrid}) {
    final listStride = row + gap;
    final gridStride = tile + gridGap;
    final position = offset / (toGrid ? listStride : gridStride);
    final whole = position.floor();
    final fraction = position - whole;
    return toGrid
        ? (whole ~/ 2 + fraction) * gridStride
        : (whole * 2 + fraction) * listStride;
  }
}

class BrowseSliver extends StatelessWidget {
  const BrowseSliver({
    super.key,
    required this.rows,
    required this.grid,
    required this.count,
    required this.builder,
  });
  final BrowseRows rows;
  final bool grid;
  final int count;
  final IndexedWidgetBuilder builder;

  @override
  Widget build(BuildContext context) => SliverPadding(
    padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
    sliver: TweenAnimationBuilder<double>(
      key: ValueKey(grid),
      tween: Tween(begin: 0, end: 1),
      duration: MediaQuery.disableAnimationsOf(context)
          ? Duration.zero
          : const Duration(milliseconds: 180),
      curve: Curves.easeOutCubic,
      builder: (_, opacity, child) =>
          SliverOpacity(opacity: opacity, sliver: child),
      child: SliverGrid(
        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: grid ? 2 : 1,
          crossAxisSpacing: BrowseRows.gridGap,
          mainAxisSpacing: grid ? BrowseRows.gridGap : rows.gap,
          mainAxisExtent: grid ? rows.tile : rows.row,
        ),
        delegate: SliverChildBuilderDelegate(builder, childCount: count),
      ),
    ),
  );
}

import 'package:material_ui/material_ui.dart';

import 'layout_preferences.dart';

String formatTime(int seconds) {
  final m = seconds ~/ 60;
  final s = (seconds % 60).toString().padLeft(2, '0');
  return '$m:$s';
}

class Artwork extends StatelessWidget {
  const Artwork(
    this.url, {
    super.key,
    required this.width,
    required this.height,
    this.radius = 12,
    this.folder = false,
    this.neutral = false,
    this.colorSeed = 0,
  });
  final String url;
  final double width, height, radius;
  final bool folder, neutral;
  final int colorSeed;

  @override
  Widget build(BuildContext context) {
    const palettes = [
      [Color(0xFF8396C3), Color(0xFF40527D)],
      [Color(0xFF9AC4B2), Color(0xFF438273)],
      [Color(0xFFC989A4), Color(0xFF82456B)],
      [Color(0xFFE0B68F), Color(0xFFAB785E)],
    ];
    final palette = palettes[colorSeed.abs() % palettes.length];
    final fallback = Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: neutral ? Theme.of(context).colorScheme.outlineVariant : null,
        gradient: neutral
            ? null
            : LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: palette,
              ),
      ),
      alignment: Alignment.center,
      child: Icon(
        folder
            ? Icons.folder_outlined
            : (neutral ? Icons.graphic_eq : Icons.music_note_rounded),
        color: neutral
            ? Theme.of(context).colorScheme.onSurfaceVariant
            : Colors.white,
        size: (height * .43).clamp(18, 84).toDouble(),
      ),
    );
    final remote = url.startsWith('//') ? 'https:$url' : url;
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: remote.startsWith('http')
          ? Image.network(
              remote,
              width: width,
              height: height,
              fit: BoxFit.cover,
              errorBuilder: (_, _, _) => fallback,
              frameBuilder: (_, child, frame, wasSynchronouslyLoaded) =>
                  wasSynchronouslyLoaded || frame != null ? child : fallback,
            )
          : fallback,
    );
  }
}

class ActionPill extends StatelessWidget {
  const ActionPill(
    this.label, {
    super.key,
    this.icon,
    this.onTap,
    this.solid = false,
  });
  final String label;
  final IconData? icon;
  final VoidCallback? onTap;
  final bool solid;
  @override
  Widget build(BuildContext context) => TextButton(
    style: TextButton.styleFrom(
      foregroundColor: solid
          ? Theme.of(context).colorScheme.onPrimary
          : Theme.of(context).colorScheme.primary,
      backgroundColor: solid
          ? Theme.of(context).colorScheme.primary
          : Theme.of(context).colorScheme.primaryContainer,
      disabledBackgroundColor: Theme.of(context).colorScheme.outlineVariant,
      disabledForegroundColor: Theme.of(context).colorScheme.onSurfaceVariant,
      padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 10),
      minimumSize: const Size(0, 40),
      tapTargetSize: MaterialTapTargetSize.padded,
      shape: const StadiumBorder(),
    ),
    onPressed: onTap,
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (icon != null) ...[Icon(icon, size: 17), const SizedBox(width: 5)],
        Text(
          label,
          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
        ),
      ],
    ),
  );
}

/// The same two visible choices on the group and content screens.
class LayoutSwitch extends StatelessWidget {
  const LayoutSwitch({super.key, required this.layout, this.onChanged});
  final BrowseLayout layout;
  final ValueChanged<BrowseLayout>? onChanged;

  @override
  Widget build(BuildContext context) => Container(
    decoration: BoxDecoration(
      color: Theme.of(context).colorScheme.surface,
      border: Border.all(color: Theme.of(context).colorScheme.outlineVariant),
      borderRadius: BorderRadius.circular(12),
    ),
    padding: const EdgeInsets.all(2),
    child: Stack(
      children: [
        Positioned.fill(
          child: AnimatedAlign(
            duration: MediaQuery.disableAnimationsOf(context)
                ? Duration.zero
                : const Duration(milliseconds: 180),
            curve: Curves.easeOutCubic,
            alignment: layout == BrowseLayout.list
                ? Alignment.centerLeft
                : Alignment.centerRight,
            child: Container(
              width: 37,
              height: 40,
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.primaryContainer,
                borderRadius: BorderRadius.circular(9),
              ),
            ),
          ),
        ),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final option in BrowseLayout.values)
              Semantics(
                selected: layout == option,
                child: Tooltip(
                  message: option == BrowseLayout.list ? '列表排列' : '网格排列',
                  child: Material(
                    color: Colors.transparent,
                    borderRadius: BorderRadius.circular(9),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(9),
                      onTap: onChanged == null
                          ? null
                          : () => onChanged!(option),
                      child: SizedBox(
                        width: 37,
                        height: 40,
                        child: Icon(
                          option == BrowseLayout.list
                              ? Icons.view_list_rounded
                              : Icons.grid_view_rounded,
                          size: 21,
                          color: layout == option
                              ? Theme.of(context).colorScheme.primary
                              : Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ],
    ),
  );
}

/// A group, real favorite folder, or media cover displayed as a grid tile.
class GroupGridCard extends StatelessWidget {
  const GroupGridCard({
    super.key,
    required this.title,
    required this.subtitle,
    required this.cover,
    this.fixed = false,
    this.onTap,
    this.onLongPress,
  });
  final String title, subtitle;
  final Widget cover;
  final bool fixed;
  final VoidCallback? onTap, onLongPress;

  @override
  Widget build(BuildContext context) => Material(
    color: Theme.of(context).colorScheme.surface,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(15),
      side: BorderSide(color: Theme.of(context).colorScheme.outlineVariant),
    ),
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      onTap: onTap,
      onLongPress: onLongPress,
      child: Padding(
        padding: const EdgeInsets.all(10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: Stack(
                fit: StackFit.expand,
                children: [
                  cover,
                  if (fixed)
                    Positioned(
                      right: 5,
                      top: 5,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: Theme.of(context).colorScheme.surface,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          '固定',
                          style: TextStyle(
                            fontSize: 10,
                            color: Theme.of(
                              context,
                            ).colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: Theme.of(context).colorScheme.onSurface,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              subtitle,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 11,
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

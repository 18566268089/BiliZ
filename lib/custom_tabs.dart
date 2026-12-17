import 'dart:convert';
import 'package:material_ui/material_ui.dart';

/// Custom discover channel tab specification.
///
/// [mode] supports:
/// - `'totalrank'` (综合排序搜索)
/// - `'pubdate'` (最新发布搜索)
/// - `'click'` (最多播放搜索)
/// - `'popular'` (B站全站热门榜)
class CustomTabSpec {
  const CustomTabSpec({
    required this.name,
    String? query,
    this.mode = 'totalrank',
  }) : query = query ?? name;

  final String name;
  final String query;
  final String mode;

  static const modes = [
    ('totalrank', '综合'),
    ('pubdate', '最新'),
    ('click', '最多播放'),
    ('popular', '热门榜'),
  ];

  static String labelForMode(String mode) =>
      modes.firstWhere((e) => e.$1 == mode, orElse: () => modes.first).$2;

  String get modeLabel => labelForMode(mode);

  bool get isPopular => mode == 'popular';

  CustomTabSpec copyWith({String? name, String? query, String? mode}) =>
      CustomTabSpec(
        name: name ?? this.name,
        query: query ?? this.query,
        mode: mode ?? this.mode,
      );

  String encode() {
    if (query == name && mode == 'totalrank') return name;
    return jsonEncode({'name': name, 'query': query, 'mode': mode});
  }

  static CustomTabSpec? decode(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return null;
    if (trimmed.startsWith('{')) {
      try {
        final data = jsonDecode(trimmed);
        if (data is Map) {
          final name = (data['name'] as String? ?? '').trim();
          if (name.isEmpty || name == '推荐') return null;
          final rawMode = (data['mode'] as String? ?? 'totalrank').trim();
          final mode = modes.any((e) => e.$1 == rawMode)
              ? rawMode
              : 'totalrank';
          final q = (data['query'] as String? ?? name).trim();
          return CustomTabSpec(
            name: name,
            query: q.isEmpty ? name : q,
            mode: mode,
          );
        }
      } catch (_) {
        /* Fall back to plain string tab name. */
      }
    }
    if (trimmed == '推荐') return null;
    return CustomTabSpec(name: trimmed, query: trimmed, mode: 'totalrank');
  }
}

const presetCustomTabs = <CustomTabSpec>[
  CustomTabSpec(name: '热门榜', query: '热门榜', mode: 'popular'),
  CustomTabSpec(name: '音乐'),
  CustomTabSpec(name: '游戏'),
  CustomTabSpec(name: '科技'),
  CustomTabSpec(name: '知识'),
  CustomTabSpec(name: '动画'),
  CustomTabSpec(name: '美食'),
  CustomTabSpec(name: '生活'),
];

Future<void> showCustomTabsSheet(
  BuildContext context, {
  required List<CustomTabSpec> tabs,
  required Future<void> Function(CustomTabSpec spec) onAdd,
  required Future<void> Function(int index, CustomTabSpec updated) onUpdate,
  required Future<void> Function(int index) onRemove,
  required Future<void> Function(int oldIndex, int newIndex) onReorder,
}) async {
  final input = TextEditingController();
  String selectedMode = 'totalrank';
  String? err;

  String? validateName(String name, {int? ignoreIndex}) {
    if (name.isEmpty) return '请输入频道名称';
    if (name == '推荐') return '该频道已存在';
    for (var i = 0; i < tabs.length; i++) {
      if (i == ignoreIndex) continue;
      if (tabs[i].name.toLowerCase() == name.toLowerCase()) {
        return '该频道已存在';
      }
    }
    if (name.runes.length > 12) return '频道名称不能超过 12 个字';
    return null;
  }

  Future<void> editTab(
    BuildContext sheetCtx,
    int index,
    StateSetter updateSheet,
  ) async {
    final current = tabs[index];
    final nameCtrl = TextEditingController(text: current.name);
    final queryCtrl = TextEditingController(text: current.query);
    String mode = current.mode;
    String? dialogErr;
    final updated = await showDialog<CustomTabSpec>(
      context: sheetCtx,
      builder: (dCtx) => StatefulBuilder(
        builder: (dCtx, updateDialog) => AlertDialog(
          title: const Text('编辑频道'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextField(
                  controller: nameCtrl,
                  decoration: InputDecoration(
                    labelText: '频道名称',
                    errorText: dialogErr,
                    isDense: true,
                  ),
                  onChanged: (_) {
                    if (dialogErr != null) updateDialog(() => dialogErr = null);
                  },
                ),
                const SizedBox(height: 12),
                if (mode != 'popular') ...[
                  TextField(
                    controller: queryCtrl,
                    decoration: const InputDecoration(
                      labelText: '搜索关键词（留空则与名称一致）',
                      isDense: true,
                    ),
                  ),
                  const SizedBox(height: 12),
                ],
                const Text(
                  '排序 / 来源',
                  style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final m in CustomTabSpec.modes)
                      ChoiceChip(
                        label: Text(m.$2),
                        showCheckmark: false,
                        selected: mode == m.$1,
                        onSelected: (_) => updateDialog(() => mode = m.$1),
                      ),
                  ],
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dCtx),
              child: const Text('取消'),
            ),
            FilledButton(
              onPressed: () {
                final nextName = nameCtrl.text.trim();
                final msg = validateName(nextName, ignoreIndex: index);
                if (msg != null) {
                  updateDialog(() => dialogErr = msg);
                  return;
                }
                final nextQuery = queryCtrl.text.trim();
                Navigator.pop(
                  dCtx,
                  CustomTabSpec(
                    name: nextName,
                    query: nextQuery.isEmpty ? nextName : nextQuery,
                    mode: mode,
                  ),
                );
              },
              child: const Text('保存'),
            ),
          ],
        ),
      ),
    );
    nameCtrl.dispose();
    queryCtrl.dispose();
    if (updated != null) {
      await onUpdate(index, updated);
      updateSheet(() {});
    }
  }

  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, update) {
        Future<void> addSpec(CustomTabSpec spec) async {
          final msg = validateName(spec.name);
          if (msg != null) {
            update(() => err = msg);
            return;
          }
          if (tabs.length >= 15) {
            update(() => err = '最多添加 15 个自定义频道');
            return;
          }
          await onAdd(spec);
          input.clear();
          update(() => err = null);
        }

        final colors = Theme.of(ctx).colorScheme;
        return ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(ctx).height * 0.82,
          ),
          child: Padding(
            padding: EdgeInsets.only(
              left: 18,
              right: 18,
              bottom: MediaQuery.viewInsetsOf(ctx).bottom + 20,
            ),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Expanded(
                        child: Text(
                          '管理首页频道 Tab',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      IconButton(
                        onPressed: () => Navigator.pop(ctx),
                        icon: const Icon(Icons.close),
                      ),
                    ],
                  ),
                  Text(
                    '支持自定义排序、重命名与来源筛选，左右滑动即可切换。',
                    style: TextStyle(
                      fontSize: 12.5,
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: input,
                          textInputAction: TextInputAction.done,
                          onSubmitted: (v) => addSpec(
                            CustomTabSpec(
                              name: v.trim(),
                              query: v.trim(),
                              mode: selectedMode,
                            ),
                          ),
                          onChanged: (_) {
                            if (err != null) update(() => err = null);
                          },
                          decoration: InputDecoration(
                            hintText: '输入频道名，如 音乐 / 吉他 / 科普…',
                            errorText: err,
                            isDense: true,
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      FilledButton(
                        onPressed: () => addSpec(
                          CustomTabSpec(
                            name: input.text.trim(),
                            query: input.text.trim(),
                            mode: selectedMode,
                          ),
                        ),
                        child: const Text('添加'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (final m in CustomTabSpec.modes)
                        ChoiceChip(
                          label: Text(m.$2),
                          showCheckmark: false,
                          selected: selectedMode == m.$1,
                          onSelected: (_) => update(() => selectedMode = m.$1),
                        ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  const Text(
                    '快捷添加',
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final preset in presetCustomTabs)
                        ActionChip(
                          label: Text('+ ${preset.name}'),
                          onPressed:
                              tabs.any(
                                (e) =>
                                    e.name.toLowerCase() ==
                                    preset.name.toLowerCase(),
                              )
                              ? null
                              : () => addSpec(preset),
                        ),
                    ],
                  ),
                  if (tabs.isNotEmpty) ...[
                    const SizedBox(height: 16),
                    Text(
                      '已添加频道（${tabs.length}，支持排序与重命名）',
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 6),
                    for (var i = 0; i < tabs.length; i++)
                      Container(
                        margin: const EdgeInsets.only(bottom: 6),
                        decoration: BoxDecoration(
                          color: colors.surfaceContainerHighest.withValues(
                            alpha: 0.45,
                          ),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: ListTile(
                          dense: true,
                          contentPadding: const EdgeInsets.only(
                            left: 12,
                            right: 4,
                          ),
                          title: Text(
                            tabs[i].name,
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                          subtitle: Text(
                            tabs[i].isPopular
                                ? '全站热门榜'
                                : '${tabs[i].modeLabel} · ${tabs[i].query}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 11.5,
                              color: colors.onSurfaceVariant,
                            ),
                          ),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              IconButton(
                                tooltip: '上移',
                                visualDensity: VisualDensity.compact,
                                onPressed: i == 0
                                    ? null
                                    : () async {
                                        await onReorder(i, i - 1);
                                        update(() {});
                                      },
                                icon: const Icon(
                                  Icons.arrow_upward_rounded,
                                  size: 18,
                                ),
                              ),
                              IconButton(
                                tooltip: '下移',
                                visualDensity: VisualDensity.compact,
                                onPressed: i == tabs.length - 1
                                    ? null
                                    : () async {
                                        await onReorder(i, i + 1);
                                        update(() {});
                                      },
                                icon: const Icon(
                                  Icons.arrow_downward_rounded,
                                  size: 18,
                                ),
                              ),
                              IconButton(
                                tooltip: '编辑频道',
                                visualDensity: VisualDensity.compact,
                                onPressed: () => editTab(ctx, i, update),
                                icon: const Icon(Icons.edit_outlined, size: 18),
                              ),
                              IconButton(
                                tooltip: '删除频道',
                                visualDensity: VisualDensity.compact,
                                onPressed: () async {
                                  await onRemove(i);
                                  update(() {});
                                },
                                icon: const Icon(
                                  Icons.delete_outline_rounded,
                                  size: 18,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ],
              ),
            ),
          ),
        );
      },
    ),
  );
  input.dispose();
}

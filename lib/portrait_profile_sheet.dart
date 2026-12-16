import 'package:material_ui/material_ui.dart';

import 'portrait_profile.dart';

Future<void> showPortraitProfileSheet(
  BuildContext context, {
  PortraitProfile? profile,
}) async {
  final target = profile ?? portraitProfile;
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (_) => _PortraitProfileSheet(profile: target),
  );
}

class _PortraitProfileSheet extends StatefulWidget {
  const _PortraitProfileSheet({required this.profile});
  final PortraitProfile profile;

  @override
  State<_PortraitProfileSheet> createState() => _PortraitProfileSheetState();
}

class _PortraitProfileSheetState extends State<_PortraitProfileSheet> {
  final controller = TextEditingController();
  String? inputError;

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  Future<void> submit() async {
    final err = await widget.profile.addInterest(controller.text);
    if (!mounted) return;
    if (err != null) {
      setState(() => inputError = err);
      return;
    }
    controller.clear();
    setState(() => inputError = null);
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final bottom = MediaQuery.viewInsetsOf(context).bottom;
    return ListenableBuilder(
      listenable: widget.profile,
      builder: (context, _) {
        final interests = widget.profile.interests;
        final blocked = widget.profile.blockedCreators;
        final creators = widget.profile.topCreators();
        final tags = widget.profile.topTags();
        final hasLearned =
            creators.isNotEmpty ||
            tags.isNotEmpty ||
            widget.profile.seeds.isNotEmpty ||
            widget.profile.recent.isNotEmpty;
        return Padding(
          padding: EdgeInsets.only(bottom: bottom),
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.sizeOf(context).height * .76,
            ),
            child: ListView(
              shrinkWrap: true,
              padding: const EdgeInsets.fromLTRB(18, 0, 18, 22),
              children: [
                Row(
                  children: [
                    const Expanded(
                      child: Text(
                        '竖屏推荐画像',
                        style: TextStyle(
                          fontSize: 19,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: '关闭',
                      onPressed: () => Navigator.pop(context),
                      icon: const Icon(Icons.close),
                    ),
                  ],
                ),
                Text(
                  '根据观看时长、完播率、收藏与加入列表自动建立本地画像，也可手动添加兴趣关键词优先推荐。',
                  style: TextStyle(
                    fontSize: 12.5,
                    color: colors.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 16),
                const Text(
                  '我的兴趣关键词',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: controller,
                        textInputAction: TextInputAction.done,
                        onSubmitted: (_) => submit(),
                        onChanged: (_) {
                          if (inputError != null) {
                            setState(() => inputError = null);
                          }
                        },
                        decoration: InputDecoration(
                          hintText: '输入关键词，如 翻唱、吉他、科普…',
                          errorText: inputError,
                          isDense: true,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    FilledButton(
                      onPressed: submit,
                      child: const Text('添加'),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                if (interests.isEmpty)
                  Text(
                    '暂未添加兴趣关键词',
                    style: TextStyle(
                      fontSize: 12.5,
                      color: colors.onSurfaceVariant,
                    ),
                  )
                else
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: [
                      for (final keyword in interests)
                        InputChip(
                          label: Text(keyword),
                          onDeleted: () =>
                              widget.profile.removeInterest(keyword),
                        ),
                    ],
                  ),
                const SizedBox(height: 12),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('优先短中视频'),
                  subtitle: const Text('竖屏加权 15 秒～5 分钟视频，降权 30 分钟以上长视频'),
                  value: widget.profile.preferShort,
                  onChanged: widget.profile.setPreferShort,
                ),
                if (blocked.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  const Text(
                    '已屏蔽 UP 主',
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: [
                      for (final owner in blocked)
                        InputChip(
                          label: Text(owner),
                          onDeleted: () =>
                              widget.profile.unblockCreator(owner),
                        ),
                    ],
                  ),
                ],
                const SizedBox(height: 14),
                Row(
                  children: [
                    const Expanded(
                      child: Text(
                        '自动学习画像',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    if (hasLearned)
                      TextButton(
                        onPressed: () async {
                          await widget.profile.clearLearned();
                        },
                        child: const Text('清空观看画像'),
                      ),
                  ],
                ),
                if (creators.isEmpty && tags.isEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(
                      '多看、收藏或将竖屏视频加入列表后，会自动生成偏好 UP 主与主题权重。',
                      style: TextStyle(
                        fontSize: 12.5,
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                  )
                else ...[
                  if (creators.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Text(
                      '偏好 UP 主',
                      style: TextStyle(
                        fontSize: 12.5,
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: [
                        for (final entry in creators)
                          Chip(
                            label: Text(
                              '${entry.key} · ${entry.value.toStringAsFixed(1)}',
                            ),
                            visualDensity: VisualDensity.compact,
                          ),
                      ],
                    ),
                  ],
                  if (tags.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    Text(
                      '高频兴趣主题',
                      style: TextStyle(
                        fontSize: 12.5,
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: [
                        for (final entry in tags)
                          Chip(
                            backgroundColor: colors.primaryContainer,
                            label: Text(
                              '${entry.key} · ${entry.value.toStringAsFixed(1)}',
                            ),
                            visualDensity: VisualDensity.compact,
                          ),
                      ],
                    ),
                  ],
                ],
              ],
            ),
          ),
        );
      },
    );
  }
}

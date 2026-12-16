import 'package:flutter/material.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart'
    show GlassContainer, GlassQuality;

import '../../../theme/app_design_system.dart';
import '../../../theme/glass_materials.dart';
import '../../../utils/tag_utils.dart';
import 'tag_chip.dart';

/// Edits a copy of the selected tags; null means the user cancelled.
Future<List<String>?> showTagEditorSheet({
  required BuildContext context,
  required List<String> initialTags,
  List<String> suggestions = const [],
  Future<List<String>> Function()? loadSuggestions,
}) {
  return showModalBottomSheet<List<String>>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (context) => Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SafeArea(
        child: TagEditorSheet(
          initialTags: initialTags,
          suggestions: suggestions,
          loadSuggestions: loadSuggestions,
        ),
      ),
    ),
  );
}

class TagEditorSheet extends StatefulWidget {
  final List<String> initialTags;
  final List<String> suggestions;
  final Future<List<String>> Function()? loadSuggestions;

  const TagEditorSheet({
    super.key,
    required this.initialTags,
    this.suggestions = const [],
    this.loadSuggestions,
  });

  @override
  State<TagEditorSheet> createState() => _TagEditorSheetState();
}

class _TagEditorSheetState extends State<TagEditorSheet> {
  final _controller = TextEditingController();
  late List<String> _tags;
  late List<String> _suggestions;
  String? _error;

  @override
  void initState() {
    super.initState();
    _tags = List.of(widget.initialTags);
    _suggestions = List.of(widget.suggestions);
    _loadSuggestions();
  }

  Future<void> _loadSuggestions() async {
    final load = widget.loadSuggestions;
    if (load == null) return;
    try {
      final suggestions = await load();
      if (mounted) setState(() => _suggestions = suggestions);
    } catch (_) {
      // Suggestions are optional; manual input remains available.
    }
  }

  bool _commitDraft() {
    final draftTags =
        normalizeTags(_controller.text, max: _controller.text.length + 1);
    if (draftTags.any((tag) => tag.characters.length > kMaxTagLength)) {
      setState(() => _error = '单个标签最多 $kMaxTagLength 个字符');
      return false;
    }
    if (hasTagCapacityOverflow(_tags, _controller.text)) {
      setState(
          () => _error = '还可添加 ${kMaxTagsPerRecord - _tags.length} 个标签，请减少输入');
      return false;
    }
    setState(() {
      _tags = mergeTagDraft(_tags, _controller.text);
      _error = null;
      _controller.clear();
    });
    return true;
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final atLimit = _tags.length >= kMaxTagsPerRecord;
    final selectedKeys = _tags.map(tagKey).toSet();
    final suggestions = _suggestions
        .where((tag) => !selectedKeys.contains(tagKey(tag)))
        .take(8);
    final content = Padding(
      padding: const EdgeInsets.all(DS.base),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: const Text('取消')),
                const Text('编辑标签', style: DS.labelMd),
                TextButton(
                  onPressed: () {
                    if (_commitDraft()) Navigator.pop(context, List.of(_tags));
                  },
                  child: const Text('完成'),
                ),
              ],
            ),
            TextField(
              key: const ValueKey('tag-editor-input'),
              controller: _controller,
              enabled: !atLimit || _controller.text.isNotEmpty,
              onChanged: (_) => setState(() {}),
              textInputAction: TextInputAction.done,
              onSubmitted: (_) => _commitDraft(),
              decoration: InputDecoration(
                hintText: atLimit ? '已达到标签数量上限' : '输入标签名称',
                errorText: _error,
                suffixIcon: IconButton(
                  tooltip: '添加标签',
                  onPressed: atLimit ? null : _commitDraft,
                  icon: const Icon(Icons.add),
                ),
              ),
            ),
            const SizedBox(height: DS.base),
            Text('已选标签 ${_tags.length}/$kMaxTagsPerRecord', style: DS.labelMd),
            const SizedBox(height: DS.sm),
            Wrap(
              spacing: DS.sm,
              runSpacing: DS.sm,
              children: _tags
                  .map((tag) => TagChip(
                        tag: tag,
                        onRemove: () => setState(() {
                          _tags.remove(tag);
                          _error = null;
                        }),
                      ))
                  .toList(),
            ),
            if (!atLimit && suggestions.isNotEmpty) ...[
              const SizedBox(height: DS.base),
              const Text('最近使用', style: DS.labelMd),
              Wrap(
                spacing: DS.sm,
                runSpacing: DS.sm,
                children: suggestions
                    .map((tag) => ActionChip(
                          label: ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 200),
                            child: Text('#${tagKey(tag)}',
                                maxLines: 1, overflow: TextOverflow.ellipsis),
                          ),
                          onPressed: () => setState(() {
                            _tags = addTagSuggestion(_tags, tag);
                          }),
                        ))
                    .toList(),
              ),
            ],
          ],
        ),
      ),
    );
    return ConstrainedBox(
      constraints:
          BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.75),
      child: shouldUseLiquidGlass(context)
          ? GlassContainer(
              shape: GlassMaterials.shape(DS.radiusMd),
              settings: GlassMaterials.bar(),
              quality: GlassQuality.premium,
              useOwnLayer: true,
              width: double.infinity,
              child: content,
            )
          : DecoratedBox(
              decoration: BoxDecoration(
                color: DS.surfaceContainerLowest,
                borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(DS.radiusMd)),
              ),
              child: content,
            ),
    );
  }
}

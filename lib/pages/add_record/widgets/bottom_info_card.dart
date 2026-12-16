import 'dart:io';

import 'package:flutter/material.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart'
    show GlassContainer, GlassQuality;

import '../../../models/models.dart';
import '../../../theme/app_design_system.dart';
import '../../../widgets/glass_dialog_shell.dart';
import '../../../theme/glass_materials.dart';
import '../../../providers/theme_provider.dart';
import 'package:provider/provider.dart';
import '../../../utils/tag_utils.dart';

/// Bottom info card: mood selection, note input, photo upload, location input
class BottomInfoCard extends StatelessWidget {
  final MoodModel? selectedMood;
  final ValueChanged<MoodModel?> onMoodChanged;
  final TextEditingController noteController;
  final FocusNode noteFocusNode;
  final ValueChanged<String> onNoteChanged;
  final List<String> images;
  final VoidCallback onPickImages;
  final VoidCallback? onCaptureImage;
  final ValueChanged<int> onRemoveImage;
  final String? location;
  final ValueChanged<String> onLocationChanged;
  final TextEditingController locationController;
  final VoidCallback onLocationDialog;
  final List<String> tags;
  final VoidCallback onEditTags;

  const BottomInfoCard({
    super.key,
    required this.selectedMood,
    required this.onMoodChanged,
    required this.noteController,
    required this.noteFocusNode,
    required this.onNoteChanged,
    required this.images,
    required this.onPickImages,
    this.onCaptureImage,
    required this.onRemoveImage,
    required this.location,
    required this.onLocationChanged,
    required this.locationController,
    required this.onLocationDialog,
    required this.tags,
    required this.onEditTags,
  });

  @override
  Widget build(BuildContext context) {
    context.watch<ThemeProvider>(); // theme rebuild
    return GlassSurface(
      margin: const EdgeInsets.symmetric(horizontal: DS.sm),
      fallbackDecoration: BoxDecoration(
        color: DS.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(DS.radiusSm),
        border: Border.all(color: DS.outlineVariant),
      ),
      child: Column(
        children: [
          // 1. Mood selection
          Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: DS.base,
              vertical: 10,
            ),
            child: Row(
              children: [
                Text(
                  '心情',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: DS.onSurfaceVariant,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: moods.map((mood) {
                        final isSelected = selectedMood?.id == mood.id;
                        return Padding(
                          padding: const EdgeInsets.only(right: 6),
                          child: GestureDetector(
                            onTap: () => onMoodChanged(mood),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 6,
                              ),
                              decoration: BoxDecoration(
                                color: isSelected
                                    ? DS.surfaceContainerHigh
                                    : DS.background,
                                borderRadius:
                                    BorderRadius.circular(DS.radiusFull),
                                // No border in glass theme, selection relies on fill; unchanged when disabled
                                border: shouldUseLiquidGlass(context)
                                    ? null
                                    : Border.all(
                                        color: isSelected
                                            ? DS.emphasis
                                            : DS.outlineVariant,
                                      ),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    mood.emoji,
                                    style: const TextStyle(fontSize: 14),
                                  ),
                                  const SizedBox(width: 3),
                                  Text(
                                    mood.label,
                                    style: TextStyle(
                                      fontSize: 11,
                                      color: isSelected
                                          ? DS.emphasis
                                          : DS.onSurfaceVariant,
                                      fontWeight: isSelected
                                          ? FontWeight.w600
                                          : FontWeight.normal,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                  ),
                ),
              ],
            ),
          ),

          // Divider
          Divider(height: 1, thickness: 1, color: DS.outlineVariant),

          // 2. Note
          Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: DS.base,
              vertical: 10,
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Text(
                  '备注',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: DS.onSurfaceVariant,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextField(
                    controller: noteController,
                    focusNode: noteFocusNode,
                    maxLength: 50,
                    maxLines: 1,
                    textInputAction: TextInputAction.done,
                    decoration: InputDecoration(
                      // The theme's global solid fill would blacken the input inside the glass card; use a glass tint in glass mode
                      filled: true,
                      fillColor: shouldUseLiquidGlass(context)
                          ? (DS.isDark
                              ? Colors.white.withValues(alpha: 0.10)
                              : Colors.white.withValues(alpha: 0.55))
                          : null,
                      hintText: '点这里补一句备注',
                      hintStyle: TextStyle(
                        color: DS.outline,
                        fontSize: 13,
                      ),
                      border: InputBorder.none,
                      isDense: true,
                      contentPadding: const EdgeInsets.only(left: 8),
                      counterText: '',
                    ),
                    style: const TextStyle(fontSize: 14),
                    onChanged: onNoteChanged,
                  ),
                ),
              ],
            ),
          ),

          // Divider
          Divider(height: 1, thickness: 1, color: DS.outlineVariant),

          // 2.5 Tags
          _buildTagSection(context),

          // Divider
          Divider(height: 1, thickness: 1, color: DS.outlineVariant),

          // 3. Photos
          Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: DS.base,
              vertical: 10,
            ),
            child: Row(
              children: [
                Text(
                  '照片',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: DS.onSurfaceVariant,
                  ),
                ),
                const SizedBox(width: 12),
                // Add photo (opens a bottom sheet picker)
                GestureDetector(
                  onTap: () => _showPhotoOptions(context),
                  child: Container(
                    width: 50,
                    height: 50,
                    decoration: BoxDecoration(
                      color: DS.surfaceContainerHigh,
                      borderRadius: BorderRadius.circular(DS.radiusSm),
                      // No border in glass theme; unchanged when disabled
                      border: shouldUseLiquidGlass(context)
                          ? null
                          : Border.all(
                              color: DS.emphasis.withValues(alpha: 0.3),
                              width: 1,
                            ),
                    ),
                    child: Center(
                      child:
                          Icon(Icons.add_a_photo, size: 18, color: DS.emphasis),
                    ),
                  ),
                ),
              ],
            ),
          ),

          // Photo thumbnails (if any)
          if (images.isNotEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: DS.base),
              child: SizedBox(
                height: 64,
                child: ListView.builder(
                  scrollDirection: Axis.horizontal,
                  itemCount: images.length,
                  itemBuilder: (context, index) {
                    final path = images[index];
                    return Stack(
                      children: [
                        Container(
                          margin: const EdgeInsets.only(right: DS.base),
                          width: 64,
                          height: 64,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(DS.radiusSm),
                            color: DS.surfaceContainerLow,
                            image: path.isNotEmpty
                                ? DecorationImage(
                                    image: FileImage(File(path)),
                                    fit: BoxFit.cover)
                                : null,
                          ),
                        ),
                        Positioned(
                          right: 2,
                          top: 2,
                          child: GestureDetector(
                            onTap: () => onRemoveImage(index),
                            child: Container(
                              decoration: BoxDecoration(
                                  color: Colors.black45,
                                  borderRadius: BorderRadius.circular(12)),
                              child: const Icon(Icons.close,
                                  size: 16, color: Colors.white),
                            ),
                          ),
                        ),
                      ],
                    );
                  },
                ),
              ),
            ),

          // Divider
          Divider(height: 1, thickness: 1, color: DS.outlineVariant),

          // 4. Location
          Padding(
            padding: const EdgeInsets.all(DS.base),
            child: Row(
              children: [
                Text(
                  '位置',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: DS.onSurfaceVariant,
                  ),
                ),
                const SizedBox(width: 12),
                GestureDetector(
                  onTap: onLocationDialog,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: DS.secondaryContainer.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(DS.radiusFull),
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.location_on,
                          size: 16,
                          color: DS.secondaryContainer,
                        ),
                        const SizedBox(width: 4),
                        const Text(
                          '添加位置',
                          style: const TextStyle(
                            fontSize: 13,
                            color: DS.secondaryContainer,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),

          // Location field (if a location is set)
          if (location != null && location!.isNotEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(
                  horizontal: DS.base, vertical: 8),
              child: Container(
                padding: const EdgeInsets.all(DS.base),
                decoration: BoxDecoration(
                  color: DS.background,
                  borderRadius: BorderRadius.circular(DS.radiusXs),
                ),
                child: Row(
                  children: [
                    Icon(Icons.location_on,
                        size: 16, color: DS.emphasis),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        location!,
                        style: TextStyle(
                          fontSize: 13,
                          color: DS.onSurface,
                        ),
                      ),
                    ),
                    GestureDetector(
                      onTap: () => onLocationChanged(''),
                      child: Icon(Icons.close,
                          size: 16, color: DS.outline),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  /// Compact entry point; the modal owns all unconfirmed editing state.
  Widget _buildTagSection(BuildContext context) {
    return Material(
      type: MaterialType.transparency,
      child: ListTile(
        onTap: onEditTags,
        title: Row(children: [
          const Text('标签', style: DS.labelMd),
          const SizedBox(width: DS.base),
          Expanded(
            child: Text(
              tags.isEmpty
                  ? '＋ 添加标签'
                  : tags.take(2).map((t) => '#${tagKey(t)}').join('  '),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: DS.labelSm,
            ),
          ),
          if (tags.length > 2) Text('+${tags.length - 2}', style: DS.labelSm),
        ]),
        trailing: const Icon(Icons.chevron_right),
      ),
    );
  }

  void _showPhotoOptions(BuildContext context) {
    // Sheet content: shared by glass and disabled modes
    Widget content(BuildContext ctx) => Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.photo_library, color: DS.secondaryContainer),
              title: const Text('从相册选择'),
              onTap: () {
                Navigator.pop(ctx);
                onPickImages();
              },
            ),
            if (onCaptureImage != null)
              ListTile(
                leading: const Icon(Icons.camera_alt, color: DS.secondaryContainer),
                title: const Text('拍照'),
                onTap: () {
                  Navigator.pop(ctx);
                  onCaptureImage!();
                },
              ),
            const SizedBox(height: DS.sm),
          ],
        );

    // Glass mode: official GlassContainer sheet (same pattern as the date picker sheet)
    if (shouldUseLiquidGlass(context)) {
      showModalBottomSheet(
        context: context,
        backgroundColor: Colors.transparent,
        elevation: 0,
        builder: (ctx) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(DS.sm),
            child: GlassContainer(
              shape: GlassMaterials.shape(24),
              settings: GlassMaterials.bar(),
              quality: GlassQuality.premium,
              useOwnLayer: true,
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: DS.sm),
              child: Builder(builder: content),
            ),
          ),
        ),
      );
      return;
    }

    // Disabled mode: original solid-color bottom sheet (zero drift)
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        padding: EdgeInsets.only(bottom: MediaQuery.of(ctx).padding.bottom),
        decoration: BoxDecoration(
          color: DS.surfaceContainerLowest,
          borderRadius: const BorderRadius.vertical(top: const Radius.circular(DS.radiusMd)),
        ),
        child: content(ctx),
      ),
    );
  }
}

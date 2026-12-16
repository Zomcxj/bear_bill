import 'package:flutter/material.dart';

import '../../../theme/app_design_system.dart';
import '../../../utils/tag_utils.dart';

class TagChip extends StatelessWidget {
  final String tag;
  final VoidCallback onRemove;

  const TagChip({super.key, required this.tag, required this.onRemove});

  @override
  Widget build(BuildContext context) {
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 200),
      child: Container(
        padding: const EdgeInsets.only(left: 8, right: 2, top: 3, bottom: 3),
        decoration: BoxDecoration(
          color: DS.surfaceContainerHigh,
          borderRadius: BorderRadius.circular(DS.radiusFull),
          border: Border.all(color: DS.outlineVariant),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Flexible(
              child: Text(
                '#${tagKey(tag)}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 12, color: DS.onSurface),
              ),
            ),
            GestureDetector(
              onTap: onRemove,
              behavior: HitTestBehavior.opaque,
              child: Padding(
                padding: const EdgeInsets.all(3),
                child: Icon(Icons.close_rounded, size: 13, color: DS.outline),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

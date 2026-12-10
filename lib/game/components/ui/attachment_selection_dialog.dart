import 'package:flutter/material.dart';

import '../excavator/attachments/excavator_attachment_definition.dart';
import '../excavator/attachments/excavator_attachment_type.dart';

/// Compact landscape modal dialog for inspecting and switching excavator attachments.
class AttachmentSelectionDialog extends StatelessWidget {
  const AttachmentSelectionDialog({
    required this.activeType,
    required this.preservedBucketSoil,
    required this.onSelectAttachment,
    super.key,
  });

  final ExcavatorAttachmentType activeType;
  final double preservedBucketSoil;
  final ValueChanged<ExcavatorAttachmentType> onSelectAttachment;

  @override
  Widget build(BuildContext context) {
    final defs = ExcavatorAttachmentDefinition.allDefinitions;

    return AlertDialog(
      backgroundColor: const Color(0xFF141D26),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: const BorderSide(color: Colors.amber, width: 1.5),
      ),
      titlePadding: const EdgeInsets.fromLTRB(16, 12, 16, 6),
      contentPadding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
      actionsPadding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
      title: const Row(
        children: [
          Icon(Icons.extension_rounded, color: Colors.amberAccent, size: 18),
          SizedBox(width: 8),
          Text(
            'EXCAVATOR ATTACHMENTS',
            style: TextStyle(
              color: Colors.amberAccent,
              fontSize: 13,
              fontWeight: FontWeight.bold,
              fontFamily: 'monospace',
            ),
          ),
        ],
      ),
      content: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420, maxHeight: 260),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (preservedBucketSoil > 0.0) ...[
                Container(
                  margin: const EdgeInsets.only(bottom: 8),
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: Colors.amber.withAlpha(25),
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(color: Colors.amberAccent.withAlpha(100)),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.savings_rounded, color: Colors.amberAccent, size: 14),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          'Bucket Soil Preserved: ${preservedBucketSoil.toStringAsFixed(0)} units',
                          style: const TextStyle(
                            color: Colors.amberAccent,
                            fontSize: 10,
                            fontWeight: FontWeight.bold,
                            fontFamily: 'monospace',
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              for (final def in defs) ...[
                _AttachmentTile(
                  definition: def,
                  isActive: def.type == activeType,
                  onTap: () {
                    if (def.isPlayable) {
                      onSelectAttachment(def.type);
                      Navigator.of(context).pop();
                    }
                  },
                ),
                const SizedBox(height: 6),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          key: const ValueKey('att_dialog_close'),
          onPressed: () => Navigator.of(context).pop(),
          child: const Text(
            'CLOSE',
            style: TextStyle(
              color: Colors.white70,
              fontWeight: FontWeight.bold,
              fontFamily: 'monospace',
            ),
          ),
        ),
      ],
    );
  }
}

class _AttachmentTile extends StatelessWidget {
  const _AttachmentTile({
    required this.definition,
    required this.isActive,
    required this.onTap,
  });

  final ExcavatorAttachmentDefinition definition;
  final bool isActive;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final playable = definition.isPlayable;
    final accent = isActive
        ? Colors.amberAccent
        : (playable ? Colors.white : Colors.white38);

    return InkWell(
      key: ValueKey('att_card_${definition.id}'),
      onTap: playable ? onTap : null,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          color: isActive
              ? Colors.amber.withAlpha(40)
              : (playable ? Colors.white.withAlpha(10) : Colors.white.withAlpha(5)),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: isActive ? Colors.amberAccent : (playable ? Colors.white24 : Colors.white10),
            width: isActive ? 1.5 : 1.0,
          ),
        ),
        child: Row(
          children: [
            Icon(
              _iconForName(definition.iconName),
              color: accent,
              size: 20,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(
                        definition.name,
                        style: TextStyle(
                          color: accent,
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                          fontFamily: 'monospace',
                        ),
                      ),
                      const SizedBox(width: 6),
                      if (isActive)
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                          decoration: BoxDecoration(
                            color: Colors.amberAccent,
                            borderRadius: BorderRadius.circular(3),
                          ),
                          child: const Text(
                            'EQUIPPED',
                            style: TextStyle(
                              color: Colors.black,
                              fontSize: 7.5,
                              fontWeight: FontWeight.bold,
                              fontFamily: 'monospace',
                            ),
                          ),
                        )
                      else if (!playable)
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                          decoration: BoxDecoration(
                            color: Colors.white24,
                            borderRadius: BorderRadius.circular(3),
                          ),
                          child: const Text(
                            'LOCKED / PROTOTYPE',
                            style: TextStyle(
                              color: Colors.white70,
                              fontSize: 7.5,
                              fontFamily: 'monospace',
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    definition.description,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Colors.white60,
                      fontSize: 8.5,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  IconData _iconForName(String name) {
    switch (name) {
      case 'hardware':
        return Icons.hardware;
      case 'gavel':
        return Icons.gavel;
      case 'pan_tool':
        return Icons.pan_tool;
      case 'square_foot':
        return Icons.square_foot;
      case 'build':
        return Icons.build;
      default:
        return Icons.construction;
    }
  }
}

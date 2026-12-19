import 'package:flutter/material.dart';
import 'package:gutbook/domain/models/diary_models.dart';
import 'package:gutbook/ui/core/theme/app_colors.dart';
import 'package:gutbook/ui/core/widgets/neo_widgets.dart';

/// Dialog for customizing the user's daily water glass target.
Future<int?> showWaterTargetDialog(
  BuildContext context, {
  required int initialTarget,
}) {
  return showDialog<int>(
    context: context,
    builder: (_) => _WaterTargetDialog(initialTarget: initialTarget),
  );
}

class _WaterTargetDialog extends StatefulWidget {
  const _WaterTargetDialog({required this.initialTarget});

  final int initialTarget;

  @override
  State<_WaterTargetDialog> createState() => _WaterTargetDialogState();
}

class _WaterTargetDialogState extends State<_WaterTargetDialog> {
  static const List<int> _presets = [6, 8, 10, 12];

  late int _target;

  @override
  void initState() {
    super.initState();
    _target = widget.initialTarget.clamp(
      WaterLog.minTarget,
      WaterLog.maxTarget,
    );
  }

  void _setTarget(int value) {
    setState(() {
      _target = value.clamp(WaterLog.minTarget, WaterLog.maxTarget);
    });
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return AlertDialog(
      backgroundColor: AppColors.canvas,
      title: Text('Daily water goal', style: textTheme.titleLarge),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Choose how many glasses you aim to drink each day.',
            style: textTheme.bodySmall,
          ),
          const SizedBox(height: 18),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              NeoCircleButton(
                key: const Key('water_target_decrement'),
                size: 44,
                color: AppColors.surface,
                enabled: _target > WaterLog.minTarget,
                onTap: () => _setTarget(_target - 1),
                child: Icon(
                  Icons.remove,
                  size: 20,
                  color: _target > WaterLog.minTarget
                      ? AppColors.ink
                      : AppColors.mutedBorder,
                ),
              ),
              const SizedBox(width: 22),
              Column(
                children: [
                  Text(
                    '$_target',
                    key: const Key('water_target_value'),
                    style: textTheme.headlineLarge,
                  ),
                  Text(
                    _target == 1 ? 'glass' : 'glasses',
                    style: textTheme.bodySmall,
                  ),
                ],
              ),
              const SizedBox(width: 22),
              NeoCircleButton(
                key: const Key('water_target_increment'),
                size: 44,
                color: AppColors.waterBlue,
                enabled: _target < WaterLog.maxTarget,
                onTap: () => _setTarget(_target + 1),
                child: Icon(
                  Icons.add,
                  size: 20,
                  color: _target < WaterLog.maxTarget
                      ? AppColors.ink
                      : AppColors.mutedBorder,
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: _presets.map((preset) {
              final selected = _target == preset;
              return NeoPillButton(
                color: selected ? AppColors.waterBlue : AppColors.surface,
                selected: selected,
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 7,
                ),
                shadowOffset: const Offset(1.5, 2),
                onTap: () => _setTarget(preset),
                child: Text(
                  '$preset glasses',
                  style: textTheme.bodySmall?.copyWith(
                    color: AppColors.ink,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                  ),
                ),
              );
            }).toList(),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          key: const Key('save_water_target_button'),
          onPressed: () => Navigator.of(context).pop(_target),
          style: FilledButton.styleFrom(
            backgroundColor: AppColors.coral,
            foregroundColor: AppColors.ink,
          ),
          child: const Text('Save'),
        ),
      ],
    );
  }
}

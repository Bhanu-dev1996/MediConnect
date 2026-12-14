import 'package:flutter/material.dart';

/// Compact switch used consistently across the application so toggles align
/// proportionally inside list tiles and cards while preserving native visuals.
class AppSwitch extends StatelessWidget {
  const AppSwitch({
    super.key,
    this.switchKey,
    required this.value,
    required this.onChanged,
    this.scale = 0.78,
  });

  final Key? switchKey;
  final bool value;
  final ValueChanged<bool>? onChanged;
  final double scale;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 42,
      height: 26,
      child: Center(
        child: Transform.scale(
          scale: scale,
          child: Switch.adaptive(
            key: switchKey,
            value: value,
            materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
            onChanged: onChanged,
          ),
        ),
      ),
    );
  }
}

/// Compact replacement for [SwitchListTile] using [AppSwitch].
class AppSwitchListTile extends StatelessWidget {
  const AppSwitchListTile({
    super.key,
    required this.title,
    this.subtitle,
    required this.value,
    required this.onChanged,
    this.contentPadding = EdgeInsets.zero,
  });

  final Widget title;
  final Widget? subtitle;
  final bool value;
  final ValueChanged<bool>? onChanged;
  final EdgeInsetsGeometry contentPadding;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      contentPadding: contentPadding,
      title: title,
      subtitle: subtitle,
      trailing: AppSwitch(
        value: value,
        onChanged: onChanged,
      ),
      onTap: onChanged == null ? null : () => onChanged!(!value),
    );
  }
}

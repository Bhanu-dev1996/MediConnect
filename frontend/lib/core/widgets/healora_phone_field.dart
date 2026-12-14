import 'package:flutter/material.dart';

const String kIndiaDialCode = '+91';

/// Strips a leading `+91` prefix so local digits can be edited cleanly.
String stripIndiaDialCode(String raw) {
  final trimmed = raw.trim();
  if (trimmed.startsWith(kIndiaDialCode)) {
    return trimmed.substring(kIndiaDialCode.length).trim();
  }
  return trimmed;
}

/// Ensures non-empty local phone numbers carry the `+91` prefix on save.
String formatIndiaPhone(String raw) {
  final trimmed = raw.trim();
  if (trimmed.isEmpty) return '';
  if (trimmed.startsWith('+')) return trimmed;
  return '$kIndiaDialCode $trimmed';
}

/// Unified India (`+91`) phone input matching the Edit Profile screen:
/// a fixed `🇮🇳 +91` badge box matched in height via [InputDecorator] alongside
/// a clean [TextFormField] without any leading phone icon.
class HealoraPhoneField extends StatelessWidget {
  const HealoraPhoneField({
    super.key,
    required this.controller,
    this.badgeKey,
    this.fieldKey,
    this.labelText,
    this.hintText = '98765 43210',
    this.errorText,
    this.onChanged,
    this.validator,
    this.enabled = true,
  });

  final TextEditingController controller;
  final Key? badgeKey;
  final Key? fieldKey;
  final String? labelText;
  final String hintText;
  final String? errorText;
  final ValueChanged<String>? onChanged;
  final FormFieldValidator<String>? validator;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        IntrinsicWidth(
          key: badgeKey,
          child: InputDecorator(
            decoration: const InputDecoration(
              contentPadding: EdgeInsets.symmetric(
                horizontal: 14,
                vertical: 16,
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text('🇮🇳', style: TextStyle(fontSize: 16)),
                const SizedBox(width: 6),
                Text(
                  kIndiaDialCode,
                  style: textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: TextFormField(
            key: fieldKey,
            controller: controller,
            enabled: enabled,
            keyboardType: TextInputType.phone,
            onChanged: onChanged,
            decoration: InputDecoration(
              labelText: labelText,
              hintText: hintText,
              errorText: errorText,
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 16,
                vertical: 16,
              ),
            ),
            validator: validator,
          ),
        ),
      ],
    );
  }
}

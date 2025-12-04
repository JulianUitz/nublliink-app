import 'package:flutter/material.dart';

class RadioGroup<T> extends StatelessWidget {
  final T value;
  final T groupValue;
  final ValueChanged<T?> onChanged;
  final Color activeColor;

  const RadioGroup({
    super.key,
    required this.value,
    required this.groupValue,
    required this.onChanged,
    required this.activeColor,
  });

  @override
  Widget build(BuildContext context) {
    return Theme(
      data: Theme.of(context).copyWith(
        unselectedWidgetColor: Colors.grey.shade400,
      ),
      child: Radio<T>(
        value: value,
        groupValue: groupValue,
        onChanged: onChanged,
        activeColor: activeColor,
      ),
    );
  }
}

class RadioGroupOption<T> extends StatelessWidget {
  final T value;
  final T groupValue;
  final ValueChanged<T?> onChanged;
  final Widget? icon;
  final String title;
  final String? subtitle;
  final Color activeColor;
  final Color textColor;
  final Color mutedColor;
  final EdgeInsetsGeometry? padding;
  final bool useBorder;

  const RadioGroupOption({
    super.key,
    required this.value,
    required this.groupValue,
    required this.onChanged,
    required this.title,
    required this.activeColor,
    required this.textColor,
    required this.mutedColor,
    this.icon,
    this.subtitle,
    this.padding,
    this.useBorder = false,
  });

  @override
  Widget build(BuildContext context) {
    final isSelected = value == groupValue;

    Widget content = Row(
      children: [
        if (icon != null) ...[
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: isSelected
                  ? activeColor.withOpacity(0.1)
                  : mutedColor.withOpacity(0.1),
              borderRadius: BorderRadius.circular(8),
            ),
            child: IconTheme(
              data: IconThemeData(
                color: isSelected ? activeColor : mutedColor,
              ),
              child: icon!,
            ),
          ),
          const SizedBox(width: 12),
        ],
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: TextStyle(
                  color: isSelected ? textColor : mutedColor,
                  fontSize: 16,
                  fontWeight: isSelected ? FontWeight.w500 : FontWeight.normal,
                ),
              ),
              if (subtitle != null) ...[
                const SizedBox(height: 4),
                Text(
                  subtitle!,
                  style: TextStyle(
                    color: mutedColor,
                    fontSize: 14,
                  ),
                ),
              ],
            ],
          ),
        ),
        RadioGroup<T>(
          value: value,
          groupValue: groupValue,
          onChanged: onChanged,
          activeColor: activeColor,
        ),
      ],
    );

    if (useBorder) {
      content = Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          border: Border.all(
            color: isSelected ? activeColor : mutedColor.withOpacity(0.2),
            width: isSelected ? 2 : 1,
          ),
          borderRadius: BorderRadius.circular(12),
        ),
        child: content,
      );
    }

    return InkWell(
      onTap: () => onChanged(value),
      borderRadius: useBorder ? BorderRadius.circular(12) : null,
      child: Padding(
        padding: padding ?? EdgeInsets.zero,
        child: content,
      ),
    );
  }
}

import 'package:flutter/material.dart';

class AmountPresetOption<T> {
  const AmountPresetOption({
    required this.value,
    required this.label,
    this.enabled = true,
    this.key,
  });

  final T value;
  final String label;
  final bool enabled;
  final Key? key;
}

class AmountPresetSelector<T> extends StatelessWidget {
  const AmountPresetSelector({
    super.key,
    required this.options,
    required this.selected,
    required this.onSelected,
  });

  final List<AmountPresetOption<T>> options;
  final T selected;
  final ValueChanged<T> onSelected;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final option in options)
          ChoiceChip(
            key: option.key,
            label: Text(option.label),
            selected: selected == option.value,
            onSelected: option.enabled ? (_) => onSelected(option.value) : null,
          ),
      ],
    );
  }
}

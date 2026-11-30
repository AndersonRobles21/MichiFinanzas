import 'package:flutter/material.dart';

import '../models/money_medium.dart';
import '../services/database_service.dart';
import '../theme/app_theme.dart';
import '../utils/money_format.dart';

class MoneyMediumSelector extends StatelessWidget {
  const MoneyMediumSelector({
    super.key,
    required this.selected,
    required this.onChanged,
    required this.title,
    this.allowUnclassified = false,
  });

  final MoneyMedium? selected;
  final ValueChanged<MoneyMedium?> onChanged;
  final String title;
  final bool allowUnclassified;

  @override
  Widget build(BuildContext context) {
    final selectedValue = selected?.storageValue ?? '';
    final options = <({String value, String label, Widget? icon})>[
      if (allowUnclassified)
        (value: '', label: 'Sin clasificar', icon: null),
      (
        value: MoneyMedium.cash.storageValue,
        label: 'Efectivo',
        icon: const Icon(Icons.payments_outlined),
      ),
      (
        value: MoneyMedium.digital.storageValue,
        label: 'Digital',
        icon: const Icon(Icons.account_balance_wallet_outlined),
      ),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: Theme.of(context).textTheme.titleSmall),
        const SizedBox(height: 8),
        LayoutBuilder(
          builder: (context, constraints) {
            final value = selectedValue.isEmpty && !allowUnclassified
                ? MoneyMedium.cash.storageValue
                : selectedValue;
            if (constraints.maxWidth >= 360) {
              return SegmentedButton<String>(
                showSelectedIcon: false,
                segments: [
                  for (final option in options)
                    ButtonSegment<String>(
                      value: option.value,
                      icon: option.icon,
                      label: Text(option.label),
                    ),
                ],
                selected: {value},
                onSelectionChanged: (values) {
                  onChanged(MoneyMedium.fromStorage(values.single));
                },
              );
            }
            return Column(
              children: [
                for (var index = 0; index < options.length; index++) ...[
                  if (index > 0) const SizedBox(height: 8),
                  _MoneyMediumOption(
                    label: options[index].label,
                    icon: options[index].icon,
                    selected: options[index].value == value,
                    onTap: () => onChanged(
                      MoneyMedium.fromStorage(options[index].value),
                    ),
                  ),
                ],
              ],
            );
          },
        ),
      ],
    );
  }
}

class _MoneyMediumOption extends StatelessWidget {
  const _MoneyMediumOption({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final Widget? icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected
          ? AppColors.primary.withValues(alpha: 0.12)
          : AppColors.surface,
      borderRadius: BorderRadius.circular(AppRadii.small),
      child: InkWell(
        borderRadius: BorderRadius.circular(AppRadii.small),
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: 48),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppRadii.small),
            border: Border.all(
              color: selected ? AppColors.primary : AppColors.outline,
            ),
          ),
          child: Row(
            children: [
              if (icon != null) ...[
                IconTheme(
                  data: IconThemeData(
                    size: 20,
                    color: selected
                        ? AppColors.accent
                        : AppColors.textSecondary,
                  ),
                  child: icon!,
                ),
                const SizedBox(width: 10),
              ],
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  softWrap: false,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              if (selected) ...[
                const SizedBox(width: 8),
                Icon(Icons.check_circle, color: AppColors.primary),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class DigitalAccountSelector extends StatelessWidget {
  const DigitalAccountSelector({
    super.key,
    required this.accounts,
    required this.selectedId,
    required this.onChanged,
    this.allowUnassigned = true,
  });

  final List<DigitalAccountBalance> accounts;
  final int? selectedId;
  final ValueChanged<int?> onChanged;
  final bool allowUnassigned;

  @override
  Widget build(BuildContext context) {
    if (accounts.isEmpty) {
      return Text(
        'Puedes crear una cuenta digital desde Configuración.',
        style: Theme.of(context).textTheme.bodySmall,
      );
    }
    return DropdownButtonFormField<int?>(
      key: const ValueKey('digital-account-selector'),
      initialValue: selectedId,
      isExpanded: true,
      decoration: const InputDecoration(
        labelText: 'Cuenta digital',
      ),
      items: [
        if (allowUnassigned)
          const DropdownMenuItem<int?>(
            value: null,
            child: Text('Sin cuenta asignada'),
          ),
        for (final account in accounts)
          DropdownMenuItem<int?>(
            value: account.account.id,
            child: Row(
              children: [
                const Icon(Icons.account_balance_wallet_outlined, size: 20),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    account.account.nombre,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  formatMoney(account.balance),
                  maxLines: 1,
                  softWrap: false,
                ),
              ],
            ),
          ),
      ],
      onChanged: onChanged,
    );
  }
}

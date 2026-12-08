import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../database/app_database.dart';
import '../../models/money_medium.dart';
import '../../services/database_service.dart';
import '../../theme/app_theme.dart';
import '../../utils/money_format.dart';
import '../../utils/savings_chain_calculator.dart';
import '../../utils/user_messages.dart';

class SavingsChainsScreen extends StatefulWidget {
  const SavingsChainsScreen({super.key, required this.databaseService});

  final DatabaseService databaseService;

  @override
  State<SavingsChainsScreen> createState() => _SavingsChainsScreenState();
}

class _ChainView {
  const _ChainView._({
    required this.chain,
    required this.payments,
    required this.paidCount,
    required this.paidAmount,
    required this.nextPayment,
  });

  factory _ChainView.fromPayments({
    required CadenaAhorro chain,
    required List<AporteCadenaAhorro> payments,
  }) {
    var paidCount = 0;
    var paidAmount = 0.0;
    AporteCadenaAhorro? nextPayment;
    for (final payment in payments) {
      if (payment.pagado) {
        paidCount++;
        paidAmount += payment.monto;
      } else {
        nextPayment ??= payment;
      }
    }
    return _ChainView._(
      chain: chain,
      payments: payments,
      paidCount: paidCount,
      paidAmount: paidAmount,
      nextPayment: nextPayment,
    );
  }

  final CadenaAhorro chain;
  final List<AporteCadenaAhorro> payments;
  final int paidCount;
  final double paidAmount;
  final AporteCadenaAhorro? nextPayment;

  double get remainingAmount {
    final plan = calculateSavingsChainPlan(
      firstPayment: chain.fechaPrimerAporte,
      finalPayment: chain.fechaFinalizacion,
      contribution: chain.valorAporte,
    );
    return plan.totalCommitted - paidAmount;
  }

  String get status {
    if (chain.pausada) return 'Pausada';
    if (paidCount == payments.length && payments.isNotEmpty)
      return 'Finalizada';
    if (chain.recibida) return 'Recibida, todavía pagando';
    final days = chain.fechaRecepcion
        .difference(normalizeDate(DateTime.now()))
        .inDays;
    if (days >= 0 && days <= 30) return 'Próxima a recibir';
    return 'Activa';
  }
}

class _ChainCard extends StatelessWidget {
  const _ChainCard({required this.view, required this.onTap});

  final _ChainView view;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final next = view.nextPayment;
    final progress = view.payments.isEmpty
        ? 0.0
        : view.paidCount / view.payments.length;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(18),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: AppCardDecorations.surface,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    view.chain.nombre,
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 9,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.primary.withValues(alpha: 0.10),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    view.status,
                    style: TextStyle(
                      color: AppColors.primary,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              '${formatMoney(view.chain.valorAporte)} cada 15 días',
              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                color: AppColors.primary,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: _CardMetric(
                    label: 'Próximo pago',
                    value: next == null
                        ? 'Completado'
                        : _formatDate(next.fechaProgramada),
                  ),
                ),
                Expanded(
                  child: _CardMetric(
                    label: 'Recibir',
                    value: _formatDate(view.chain.fechaRecepcion),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            ClipRRect(
              borderRadius: BorderRadius.circular(999),
              child: LinearProgressIndicator(
                value: progress,
                minHeight: 7,
                backgroundColor: AppColors.primary.withValues(alpha: 0.10),
              ),
            ),
            const SizedBox(height: 6),
            Text(
              '${view.paidCount} de ${view.payments.length} aportes · ${formatMoney(view.paidAmount)} aportado',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        ),
      ),
    );
  }
}

class _SummaryTile extends StatelessWidget {
  const _SummaryTile({required this.label, required this.value});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(right: 6),
      padding: const EdgeInsets.all(12),
      decoration: AppCardDecorations.surface,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: Theme.of(context).textTheme.bodySmall),
          const SizedBox(height: 3),
          Text(value, style: const TextStyle(fontWeight: FontWeight.w800)),
        ],
      ),
    );
  }
}

class _PaymentTile extends StatelessWidget {
  const _PaymentTile({
    required this.payment,
    required this.busy,
    required this.onTap,
  });

  final AporteCadenaAhorro payment;
  final bool busy;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final now = normalizeDate(DateTime.now());
    final overdue = !payment.pagado && payment.fechaProgramada.isBefore(now);
    final state = payment.pagado
        ? 'Pagado'
        : overdue
        ? 'Vencido'
        : 'Pendiente';
    final color = payment.pagado
        ? AppColors.positive
        : overdue
        ? AppColors.negative
        : AppColors.primary;
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: AppCardDecorations.surface,
      child: Row(
        children: [
          CircleAvatar(
            radius: 16,
            backgroundColor: color.withValues(alpha: 0.12),
            foregroundColor: color,
            child: Text('${payment.numero}'),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _formatDate(payment.fechaProgramada),
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
                Text('${formatMoney(payment.monto)} · $state'),
              ],
            ),
          ),
          TextButton(
            onPressed: busy ? null : onTap,
            child: Text(payment.pagado ? 'Corregir' : 'Pagado'),
          ),
        ],
      ),
    );
  }
}

class _PaymentDraft {
  const _PaymentDraft({
    required this.date,
    required this.medium,
    this.accountId,
  });
  final DateTime date;
  final MoneyMedium medium;
  final int? accountId;
}

class _ReceptionDraft {
  const _ReceptionDraft({
    required this.date,
    required this.medium,
    this.accountId,
  });
  final DateTime date;
  final MoneyMedium medium;
  final int? accountId;
}

class _PaymentDialog extends StatefulWidget {
  const _PaymentDialog({
    required this.payment,
    required this.accounts,
    required this.correcting,
  });
  final AporteCadenaAhorro payment;
  final List<DigitalAccountBalance> accounts;
  final bool correcting;

  @override
  State<_PaymentDialog> createState() => _PaymentDialogState();
}

class _PaymentDialogState extends State<_PaymentDialog> {
  late DateTime _date;
  MoneyMedium _medium = MoneyMedium.digital;
  int? _accountId;

  @override
  void initState() {
    super.initState();
    final today = normalizeDate(DateTime.now());
    final scheduled = normalizeDate(widget.payment.fechaProgramada);
    _date =
        widget.payment.fechaPagado ??
        (scheduled.isBefore(today) ? scheduled : today);
  }

  @override
  Widget build(BuildContext context) {
    if (_accountId == null && widget.accounts.isNotEmpty) {
      _accountId = widget.accounts.first.account.id;
    }
    return AlertDialog(
      title: Text(
        widget.correcting ? 'Corregir aporte' : 'Registrar aporte pagado',
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            DropdownButtonFormField<MoneyMedium>(
              initialValue: _medium,
              items: const [
                DropdownMenuItem(
                  value: MoneyMedium.digital,
                  child: Text('Cuenta digital'),
                ),
                DropdownMenuItem(
                  value: MoneyMedium.cash,
                  child: Text('Efectivo'),
                ),
              ],
              onChanged: (value) =>
                  setState(() => _medium = value ?? MoneyMedium.digital),
              decoration: const InputDecoration(
                labelText: 'Cuenta desde la que pagas',
              ),
            ),
            if (_medium == MoneyMedium.digital)
              DropdownButtonFormField<int>(
                initialValue: _accountId,
                items: widget.accounts
                    .map(
                      (item) => DropdownMenuItem(
                        value: item.account.id,
                        child: Text(
                          '${item.account.nombre} · ${formatMoney(item.balance)}',
                        ),
                      ),
                    )
                    .toList(),
                onChanged: (value) => setState(() => _accountId = value),
                decoration: const InputDecoration(labelText: 'Cuenta digital'),
              ),
            const SizedBox(height: 10),
            _DateField(
              label: 'Fecha real',
              date: _date,
              onTap: () async {
                final picked = await showDatePicker(
                  context: context,
                  initialDate: _date,
                  firstDate: DateTime(2000),
                  lastDate: DateTime.now(),
                );
                if (picked != null) setState(() => _date = picked);
              },
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          onPressed: _medium == MoneyMedium.digital && _accountId == null
              ? null
              : () => Navigator.pop(
                  context,
                  _PaymentDraft(
                    date: _date,
                    medium: _medium,
                    accountId: _medium == MoneyMedium.digital
                        ? _accountId
                        : null,
                  ),
                ),
          child: const Text('Guardar'),
        ),
      ],
    );
  }
}

class _ReceptionDialog extends StatefulWidget {
  const _ReceptionDialog({
    required this.accounts,
    this.title = 'Confirmar recepción',
    this.actionLabel = 'Confirmar',
    this.includeCount = false,
  });
  final List<DigitalAccountBalance> accounts;
  final String title;
  final String actionLabel;
  final bool includeCount;

  @override
  State<_ReceptionDialog> createState() => _ReceptionDialogState();
}

class _ReceptionDialogState extends State<_ReceptionDialog> {
  DateTime _date = normalizeDate(DateTime.now());
  MoneyMedium _medium = MoneyMedium.digital;
  int? _accountId;

  @override
  Widget build(BuildContext context) {
    if (_accountId == null && widget.accounts.isNotEmpty) {
      _accountId = widget.accounts.first.account.id;
    }
    return AlertDialog(
      title: Text(widget.title),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            DropdownButtonFormField<MoneyMedium>(
              initialValue: _medium,
              items: const [
                DropdownMenuItem(
                  value: MoneyMedium.digital,
                  child: Text('Cuenta digital'),
                ),
                DropdownMenuItem(
                  value: MoneyMedium.cash,
                  child: Text('Efectivo'),
                ),
              ],
              onChanged: (value) =>
                  setState(() => _medium = value ?? MoneyMedium.digital),
              decoration: InputDecoration(
                labelText: widget.includeCount
                    ? 'Cuenta desde la que pagaste'
                    : '¿Dónde recibiste el dinero?',
              ),
            ),
            if (_medium == MoneyMedium.digital)
              DropdownButtonFormField<int>(
                initialValue: _accountId,
                items: widget.accounts
                    .map(
                      (item) => DropdownMenuItem(
                        value: item.account.id,
                        child: Text(item.account.nombre),
                      ),
                    )
                    .toList(),
                onChanged: (value) => setState(() => _accountId = value),
                decoration: const InputDecoration(labelText: 'Cuenta digital'),
              ),
            if (!widget.includeCount) ...[
              const SizedBox(height: 10),
              _DateField(
                label: 'Fecha real de recepción',
                date: _date,
                onTap: () async {
                  final picked = await showDatePicker(
                    context: context,
                    initialDate: _date,
                    firstDate: DateTime(2000),
                    lastDate: DateTime.now(),
                  );
                  if (picked != null) setState(() => _date = picked);
                },
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          onPressed: _medium == MoneyMedium.digital && _accountId == null
              ? null
              : () => Navigator.pop(
                  context,
                  _ReceptionDraft(
                    date: _date,
                    medium: _medium,
                    accountId: _medium == MoneyMedium.digital
                        ? _accountId
                        : null,
                  ),
                ),
          child: Text(widget.actionLabel),
        ),
      ],
    );
  }
}

String _formatDate(DateTime date) {
  const months = [
    'ene',
    'feb',
    'mar',
    'abr',
    'may',
    'jun',
    'jul',
    'ago',
    'sep',
    'oct',
    'nov',
    'dic',
  ];
  return '${date.day} ${months[date.month - 1]} ${date.year}';
}

class _SavingsChainsScreenState extends State<SavingsChainsScreen> {
  late Future<List<_ChainView>> _future;
  late final StreamSubscription<void> _changes;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _future = _load();
    _changes = widget.databaseService.observarCambiosFinancieros().listen((_) {
      if (mounted) setState(() => _future = _load());
    });
  }

  @override
  void dispose() {
    _changes.cancel();
    super.dispose();
  }

  Future<List<_ChainView>> _load() async {
    final results = await Future.wait<Object>([
      widget.databaseService.obtenerCadenasAhorro(),
      widget.databaseService.obtenerAportesDeTodasLasCadenas(),
    ]);
    final chains = results[0] as List<CadenaAhorro>;
    final paymentsByChain = <int, List<AporteCadenaAhorro>>{};
    for (final payment in results[1] as List<AporteCadenaAhorro>) {
      paymentsByChain.putIfAbsent(payment.cadenaId, () => []).add(payment);
    }
    return [
      for (final chain in chains)
        _ChainView.fromPayments(
          chain: chain,
          payments: paymentsByChain[chain.id] ?? const [],
        ),
    ];
  }

  void _message(String text, {bool success = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(text),
        backgroundColor: success ? AppColors.positive : AppColors.negative,
      ),
    );
  }

  Future<void> _createOrEdit({CadenaAhorro? chain}) async {
    final draft = await showModalBottomSheet<_ChainDraft>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (context) => _ChainFormSheet(chain: chain),
    );
    if (draft == null || _busy) return;
    setState(() => _busy = true);
    try {
      if (chain == null) {
        await widget.databaseService.crearCadenaAhorro(
          nombre: draft.name,
          valorAporte: draft.amount,
          fechaPrimerAporte: draft.firstPayment,
          fechaRecepcion: draft.receiveDate,
          fechaFinalizacion: draft.finalDate,
          notas: draft.notes,
        );
      } else {
        await widget.databaseService.actualizarCadenaAhorro(
          id: chain.id,
          nombre: draft.name,
          valorAporte: draft.amount,
          fechaPrimerAporte: draft.firstPayment,
          fechaRecepcion: draft.receiveDate,
          fechaFinalizacion: draft.finalDate,
          notas: draft.notes,
        );
      }
      _message('Cadena guardada.', success: true);
    } catch (error, stackTrace) {
      logOperationFailure(error, stackTrace, operation: 'guardar cadena');
      _message(friendlyOperationError(error, action: 'guardar la cadena'));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _openDetail(_ChainView view) async {
    final editRequested = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (context) => _ChainDetailSheet(
        view: view,
        databaseService: widget.databaseService,
        onEdit: () => Navigator.of(context).pop(true),
        onDelete: () => _delete(view.chain),
        onPause: (paused) => widget.databaseService.cambiarPausaCadenaAhorro(
          view.chain.id,
          paused,
        ),
        onMessage: _message,
      ),
    );
    if (editRequested == true && mounted) {
      await _createOrEdit(chain: view.chain);
    }
  }

  Future<void> _delete(CadenaAhorro chain) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Eliminar cadena'),
        content: const Text(
          'No se puede eliminar si tiene aportes descontados del saldo o si ya '
          'confirmaste la recepción del dinero.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Eliminar'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await widget.databaseService.eliminarCadenaAhorro(chain.id);
      if (mounted) Navigator.of(context).pop();
      _message('Cadena eliminada.', success: true);
    } catch (error, stackTrace) {
      logOperationFailure(error, stackTrace, operation: 'eliminar cadena');
      _message(friendlyOperationError(error, action: 'eliminar la cadena'));
    }
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<_ChainView>>(
      future: _future,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Center(
            child: Text(
              friendlyOperationError(
                snapshot.error!,
                action: 'cargar las cadenas de ahorro',
              ),
            ),
          );
        }
        if (!snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        final views = snapshot.data!;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Expanded(
                  child: Text(
                    'Cadenas de ahorro',
                    style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
                  ),
                ),
                FilledButton.icon(
                  onPressed: _busy ? null : () => _createOrEdit(),
                  icon: const Icon(Icons.add_rounded),
                  label: const Text('Nueva cadena'),
                ),
              ],
            ),
            const SizedBox(height: 12),
            if (views.isEmpty)
              _ChainEmpty(onAdd: () => _createOrEdit())
            else
              for (final view in views) ...[
                _ChainCard(view: view, onTap: () => _openDetail(view)),
                const SizedBox(height: 10),
              ],
          ],
        );
      },
    );
  }
}

class _ChainEmpty extends StatelessWidget {
  const _ChainEmpty({required this.onAdd});

  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(24),
      decoration: AppCardDecorations.surface,
      child: Column(
        children: [
          Icon(Icons.link_rounded, size: 48, color: AppColors.primary),
          const SizedBox(height: 10),
          const Text(
            'Tu primera cadena empieza aquí',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 6),
          const Text(
            'Registra tu aporte quincenal y deja que MichiFinanzas organice las fechas.',
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 14),
          FilledButton.icon(
            onPressed: onAdd,
            icon: const Icon(Icons.add_rounded),
            label: const Text('Crear cadena'),
          ),
        ],
      ),
    );
  }
}

class _CardMetric extends StatelessWidget {
  const _CardMetric({required this.label, required this.value});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: Theme.of(context).textTheme.bodySmall),
        const SizedBox(height: 2),
        Text(value, style: const TextStyle(fontWeight: FontWeight.w800)),
      ],
    );
  }
}

class _ChainDraft {
  const _ChainDraft({
    required this.name,
    required this.amount,
    required this.firstPayment,
    required this.receiveDate,
    required this.finalDate,
    this.notes,
  });

  final String name;
  final double amount;
  final DateTime firstPayment;
  final DateTime receiveDate;
  final DateTime finalDate;
  final String? notes;
}

class _ChainFormSheet extends StatefulWidget {
  const _ChainFormSheet({this.chain});
  final CadenaAhorro? chain;

  @override
  State<_ChainFormSheet> createState() => _ChainFormSheetState();
}

class _ChainFormSheetState extends State<_ChainFormSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _name;
  late final TextEditingController _amount;
  late final TextEditingController _notes;
  late DateTime _first;
  late DateTime _receive;
  late DateTime _final;

  @override
  void initState() {
    super.initState();
    final chain = widget.chain;
    _name = TextEditingController(text: chain?.nombre);
    _amount = TextEditingController(
      text: chain == null ? '' : formatAmount(chain.valorAporte),
    );
    _notes = TextEditingController(text: chain?.notas);
    _first =
        chain?.fechaPrimerAporte ??
        normalizeDate(DateTime.now());
    _receive =
        chain?.fechaRecepcion ??
        normalizeDate(DateTime.now().add(const Duration(days: 90)));
    _final =
        chain?.fechaFinalizacion ??
        normalizeDate(DateTime.now().add(const Duration(days: 180)));
  }

  @override
  void dispose() {
    _name.dispose();
    _amount.dispose();
    _notes.dispose();
    super.dispose();
  }

  Future<void> _pickDate(
    ValueChanged<DateTime> onSelected,
    DateTime initial,
  ) async {
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (picked != null) onSelected(picked);
  }

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.viewInsetsOf(context).bottom;
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 12, 20, 20 + bottom),
      child: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                widget.chain == null ? 'Nueva cadena' : 'Editar cadena',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 14),
              TextFormField(
                controller: _name,
                decoration: const InputDecoration(
                  labelText: 'Nombre de la cadena',
                  prefixIcon: Icon(Icons.link_rounded),
                ),
                validator: (value) => value == null || value.trim().isEmpty
                    ? 'Ingresa un nombre.'
                    : null,
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: _amount,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                inputFormatters: const [ThousandsInputFormatter()],
                decoration: const InputDecoration(
                  labelText: 'Aporte cada 15 días',
                  prefixIcon: Icon(Icons.payments_outlined),
                  helperText: 'Ejemplo: 100.000',
                ),
                validator: (value) {
                  final amount = tryParseMoney(value);
                  if (amount == null || amount <= 0)
                    return 'Ingresa un valor válido.';
                  return null;
                },
              ),
              const SizedBox(height: 10),
              _DateField(
                label: 'Primer aporte',
                date: _first,
                onTap: () =>
                    _pickDate((date) => setState(() => _first = date), _first),
              ),
              const SizedBox(height: 10),
              _DateField(
                label: 'Fecha de recepción',
                date: _receive,
                onTap: () => _pickDate(
                  (date) => setState(() => _receive = date),
                  _receive,
                ),
              ),
              const SizedBox(height: 10),
              _DateField(
                label: 'Último aporte',
                date: _final,
                onTap: () =>
                    _pickDate((date) => setState(() => _final = date), _final),
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: _notes,
                maxLines: 3,
                decoration: const InputDecoration(
                  labelText: 'Notas opcionales',
                  prefixIcon: Icon(Icons.notes_rounded),
                ),
              ),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: () {
                    if (!_formKey.currentState!.validate()) return;
                    if (_first.isAfter(_final)) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text(
                            'El primer aporte no puede ir después del último.',
                          ),
                        ),
                      );
                      return;
                    }
                    final plan = calculateSavingsChainPlan(
                      firstPayment: _first,
                      finalPayment: _final,
                      contribution: parseMoney(_amount.text),
                    );
                    showDialog<void>(
                      context: context,
                      builder: (context) => AlertDialog(
                        title: const Text('Resumen automático'),
                        content: Text(
                          '${plan.numberOfPayments} aportes · ${formatMoney(plan.totalCommitted)} comprometido\n'
                          'Último aporte efectivo: ${_formatDate(plan.effectiveLastPayment)}',
                        ),
                        actions: [
                          TextButton(
                            onPressed: () => Navigator.pop(context),
                            child: const Text('Cancelar'),
                          ),
                          FilledButton(
                            onPressed: () {
                              Navigator.pop(context);
                              Navigator.pop(
                                context,
                                _ChainDraft(
                                  name: _name.text.trim(),
                                  amount: parseMoney(_amount.text),
                                  firstPayment: _first,
                                  receiveDate: _receive,
                                  finalDate: _final,
                                  notes: _notes.text,
                                ),
                              );
                            },
                            child: const Text('Guardar'),
                          ),
                        ],
                      ),
                    );
                  },
                  child: const Text('Revisar y guardar'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DateField extends StatelessWidget {
  const _DateField({
    required this.label,
    required this.date,
    required this.onTap,
  });
  final String label;
  final DateTime date;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: InputDecorator(
        decoration: InputDecoration(
          labelText: label,
          prefixIcon: const Icon(Icons.calendar_today_rounded),
        ),
        child: Text(_formatDate(date)),
      ),
    );
  }
}

class _ChainDetailSheet extends StatefulWidget {
  const _ChainDetailSheet({
    required this.view,
    required this.databaseService,
    required this.onEdit,
    required this.onDelete,
    required this.onPause,
    required this.onMessage,
  });

  final _ChainView view;
  final DatabaseService databaseService;
  final VoidCallback onEdit;
  final VoidCallback onDelete;
  final ValueChanged<bool> onPause;
  final void Function(String, {bool success}) onMessage;

  @override
  State<_ChainDetailSheet> createState() => _ChainDetailSheetState();
}

class _ChainDetailSheetState extends State<_ChainDetailSheet> {
  bool _busy = false;

  Future<void> _markPayment(AporteCadenaAhorro payment) async {
    final accounts = await widget.databaseService.obtenerCuentasDigitales();
    if (!mounted) return;
    final result = await showDialog<_PaymentDraft>(
      context: context,
      builder: (context) => _PaymentDialog(
        payment: payment,
        accounts: accounts,
        correcting: payment.pagado,
      ),
    );
    if (result == null) return;
    setState(() => _busy = true);
    try {
      if (payment.pagado) {
        await widget.databaseService.corregirAporteCadenaPagado(
          aporteId: payment.id,
          fechaPagado: result.date,
          medio: result.medium,
          cuentaDigitalId: result.accountId,
        );
      } else {
        await widget.databaseService.registrarAporteCadenaPagado(
          aporteId: payment.id,
          fechaPagado: result.date,
          medio: result.medium,
          cuentaDigitalId: result.accountId,
        );
      }
      widget.onMessage('Aporte actualizado.', success: true);
      if (mounted) Navigator.of(context).pop();
    } catch (error, stackTrace) {
      logOperationFailure(error, stackTrace, operation: 'registrar aporte');
      widget.onMessage(
        friendlyOperationError(error, action: 'registrar el aporte'),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _markDuePayments() async {
    final today = normalizeDate(DateTime.now());
    final dueCount = widget.view.payments
        .where(
          (item) =>
              !item.pagado && !item.fechaProgramada.isAfter(today),
        )
        .length;
    if (dueCount == 0) {
      widget.onMessage('No hay aportes vencidos pendientes.');
      return;
    }
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Registrar aportes anteriores'),
        content: Text(
          'Se marcarán $dueCount aportes como pagados en sus fechas programadas.\n\n'
          'Esta acción no descontará dinero ni creará gastos: solo registra que ya pagaste esos aportes.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Marcar pagados'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    setState(() => _busy = true);
    try {
      final count =
          await widget.databaseService.marcarAportesVencidosDeCadenaPagados(
        cadenaId: widget.view.chain.id,
      );
      widget.onMessage(
        count == 1
            ? 'Se marcó 1 aporte pagado.'
            : 'Se marcaron $count aportes pagados.',
        success: true,
      );
      if (mounted) Navigator.of(context).pop();
    } catch (error, stackTrace) {
      logOperationFailure(
        error,
        stackTrace,
        operation: 'marcar aportes vencidos',
      );
      widget.onMessage(
        friendlyOperationError(error, action: 'marcar los aportes'),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _confirmReception() async {
    final accounts = await widget.databaseService.obtenerCuentasDigitales();
    if (!mounted) return;
    final result = await showDialog<_ReceptionDraft>(
      context: context,
      builder: (context) => _ReceptionDialog(accounts: accounts),
    );
    if (result == null) return;
    setState(() => _busy = true);
    try {
      await widget.databaseService.confirmarRecepcionCadenaAhorro(
        cadenaId: widget.view.chain.id,
        fechaRecepcion: result.date,
        medio: result.medium,
        cuentaDigitalId: result.accountId,
      );
      widget.onMessage('Recepción confirmada.', success: true);
      if (mounted) Navigator.of(context).pop();
    } catch (error, stackTrace) {
      logOperationFailure(error, stackTrace, operation: 'confirmar recepción');
      widget.onMessage(
        friendlyOperationError(error, action: 'confirmar la recepción'),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final view = widget.view;
    final chain = view.chain;
    final plan = calculateSavingsChainPlan(
      firstPayment: chain.fechaPrimerAporte,
      finalPayment: chain.fechaFinalizacion,
      contribution: chain.valorAporte,
    );
    final next = view.nextPayment;
    return DraggableScrollableSheet(
      initialChildSize: 0.92,
      minChildSize: 0.5,
      maxChildSize: 0.96,
      expand: false,
      builder: (context, scrollController) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
        child: ListView(
          controller: scrollController,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    chain.nombre,
                    style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                PopupMenuButton<String>(
                  onSelected: (value) {
                    if (value == 'edit') widget.onEdit();
                    if (value == 'delete') widget.onDelete();
                    if (value == 'pause') widget.onPause(!chain.pausada);
                  },
                  itemBuilder: (context) => [
                    const PopupMenuItem(value: 'edit', child: Text('Editar')),
                    PopupMenuItem(
                      value: 'pause',
                      child: Text(chain.pausada ? 'Reactivar' : 'Pausar'),
                    ),
                    const PopupMenuItem(
                      value: 'delete',
                      child: Text('Eliminar'),
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              '${formatMoney(chain.valorAporte)} cada 15 días',
              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                color: AppColors.primary,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: _SummaryTile(
                    label: 'Aportado',
                    value: formatMoney(view.paidAmount),
                  ),
                ),
                Expanded(
                  child: _SummaryTile(
                    label: 'Pendiente',
                    value: formatMoney(view.remainingAmount),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: _SummaryTile(
                    label: 'Recibir',
                    value: _formatDate(chain.fechaRecepcion),
                  ),
                ),
                Expanded(
                  child: _SummaryTile(
                    label: 'Termina',
                    value: _formatDate(chain.fechaFinalizacion),
                  ),
                ),
              ],
            ),
            if (plan.effectiveLastPayment != chain.fechaFinalizacion) ...[
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColors.primary.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  'Hay ${plan.numberOfPayments} aportes. El último efectivo será el ${_formatDate(plan.effectiveLastPayment)}.',
                ),
              ),
            ],
            const SizedBox(height: 18),
            Text('Seguimiento', style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 8),
            if (next != null)
              Container(
                padding: const EdgeInsets.all(12),
                decoration: AppCardDecorations.surface,
                child: Text(
                  'Próximo: ${_formatDate(next.fechaProgramada)} · ${formatMoney(next.monto)}',
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
              ),
            const SizedBox(height: 8),
            if (view.payments.any(
              (item) =>
                  !item.pagado &&
                  !item.fechaProgramada.isAfter(normalizeDate(DateTime.now())),
            ))
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: _busy ? null : _markDuePayments,
                  icon: const Icon(Icons.done_all_rounded),
                  label: const Text('Registrar aportes anteriores pagados'),
                ),
              ),
            const SizedBox(height: 8),
            for (final payment in view.payments)
              _PaymentTile(
                payment: payment,
                busy: _busy,
                onTap: () => _markPayment(payment),
              ),
            const SizedBox(height: 16),
            Text('Recepción', style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: AppCardDecorations.surface,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    chain.recibida ? 'Estado: recibido' : 'Estado: pendiente',
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Valor identificado: ${formatMoney(plan.totalCommitted)}',
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                  if (chain.fechaRecepcionReal != null)
                    Text(
                      'Fecha real: ${_formatDate(chain.fechaRecepcionReal!)}',
                    ),
                  if (!chain.recibida) ...[
                    const SizedBox(height: 10),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton(
                        onPressed: _busy ? null : _confirmReception,
                        child: const Text('Confirmar que recibí el dinero'),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

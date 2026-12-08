class SavingsChainPlan {
  const SavingsChainPlan({
    required this.numberOfPayments,
    required this.effectiveLastPayment,
    required this.totalCommitted,
  });

  final int numberOfPayments;
  final DateTime effectiveLastPayment;
  final double totalCommitted;
}

DateTime normalizeDate(DateTime date) =>
    DateTime(date.year, date.month, date.day);

SavingsChainPlan calculateSavingsChainPlan({
  required DateTime firstPayment,
  required DateTime finalPayment,
  required double contribution,
}) {
  final start = normalizeDate(firstPayment);
  final end = normalizeDate(finalPayment);
  if (end.isBefore(start)) {
    throw ArgumentError('La fecha final no puede ser anterior al primer aporte.');
  }
  if (contribution <= 0) {
    throw ArgumentError('El valor del aporte debe ser mayor que cero.');
  }

  final elapsedDays = end.difference(start).inDays;
  final count = elapsedDays ~/ 15 + 1;
  final effectiveLast = start.add(Duration(days: (count - 1) * 15));
  return SavingsChainPlan(
    numberOfPayments: count,
    effectiveLastPayment: effectiveLast,
    totalCommitted: contribution * count,
  );
}

List<DateTime> generateSavingsChainDates({
  required DateTime firstPayment,
  required int numberOfPayments,
}) {
  final start = normalizeDate(firstPayment);
  return List<DateTime>.generate(
    numberOfPayments,
    (index) => start.add(Duration(days: index * 15)),
  );
}

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:finanzas_app/database/app_database.dart';
import 'package:finanzas_app/screens/navigation_hubs.dart';
import 'package:finanzas_app/services/database_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('financial updates refresh all navigation hubs safely', (
    tester,
  ) async {
    final service = DatabaseService(AppDatabase(NativeDatabase.memory()));

    Future<void> checkRefresh(Widget screen, String accountName) async {
      await tester.runAsync(
        () => tester.pumpWidget(
          MaterialApp(home: Scaffold(body: screen)),
        ),
      );
      await tester.pumpAndSettle();

      await tester.runAsync(() => service.crearCuentaDigital(accountName));
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
    }

    try {
      await checkRefresh(
        CommitmentsHubScreen(
          databaseService: service,
          onSubscriptions: () {},
          onFutureExpenses: () {},
          onDebts: () {},
          onCredits: () {},
        ),
        'Compromisos',
      );
      await checkRefresh(
        MoreHubScreen(
          databaseService: service,
          onAccounts: () {},
          onStatistics: () {},
          onSavings: () {},
          onSettings: () {},
        ),
        'Más',
      );
      await checkRefresh(
        AccountsScreen(
          databaseService: service,
          onTransfer: () async {},
          onSettings: () {},
        ),
        'Cuentas',
      );
    } finally {
      await tester.runAsync(() => service.close());
    }
  });
}

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:finanzas_app/database/app_database.dart';
import 'package:finanzas_app/screens/savings/savings_chains_screen.dart';
import 'package:finanzas_app/services/database_service.dart';
import 'package:finanzas_app/theme/app_theme.dart';

void main() {
  testWidgets('deletes a chain after marking overdue payments paid', (
    tester,
  ) async {
    final service = DatabaseService(AppDatabase(NativeDatabase.memory()));
    addTearDown(service.close);
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final chainId = await service.crearCadenaAhorro(
      nombre: 'Cadena por eliminar',
      valorAporte: 100,
      fechaPrimerAporte: DateTime(2020, 1, 1),
      fechaRecepcion: DateTime(2020, 2, 1),
      fechaFinalizacion: DateTime(2020, 1, 16),
    );
    await service.marcarAportesVencidosDeCadenaPagados(cadenaId: chainId);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.darkTheme,
        home: Scaffold(
          body: SavingsChainsScreen(databaseService: service),
        ),
      ),
    );

    await _pumpUntil(tester, find.text('Cadena por eliminar'));
    await tester.tap(find.text('Cadena por eliminar'));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.more_vert));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Eliminar'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Eliminar'));
    await tester.pumpAndSettle();

    expect(await service.obtenerCadenasAhorro(), isEmpty);
    expect(await service.obtenerAportesCadenaAhorro(chainId), isEmpty);
    expect(tester.takeException(), isNull);
  });

  testWidgets('edits a chain date from its detail screen', (tester) async {
    final service = DatabaseService(AppDatabase(NativeDatabase.memory()));
    addTearDown(service.close);
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await service.crearCadenaAhorro(
      nombre: 'Cadena editable',
      valorAporte: 100,
      fechaPrimerAporte: DateTime(2026, 1, 1),
      fechaRecepcion: DateTime(2026, 2, 1),
      fechaFinalizacion: DateTime(2026, 1, 31),
    );
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.darkTheme,
        home: Scaffold(
          body: SavingsChainsScreen(databaseService: service),
        ),
      ),
    );
    await _pumpUntil(tester, find.text('Cadena editable'));
    await tester.tap(find.text('Cadena editable'));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.more_vert));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Editar'));
    await tester.pumpAndSettle();

    expect(find.text('Editar cadena'), findsOneWidget);
    await tester.tap(find.text('31 ene 2026'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('28').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Revisar y guardar'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Guardar'));
    await tester.pumpAndSettle();

    expect(
      (await service.obtenerCadenasAhorro()).single.fechaFinalizacion,
      DateTime(2026, 1, 28),
    );
    expect(tester.takeException(), isNull);
  });
}

Future<void> _pumpUntil(WidgetTester tester, Finder finder) async {
  for (var attempt = 0; attempt < 30; attempt++) {
    await tester.pump(const Duration(milliseconds: 100));
    if (finder.evaluate().isNotEmpty) return;
  }
  fail('No apareció el elemento esperado.');
}

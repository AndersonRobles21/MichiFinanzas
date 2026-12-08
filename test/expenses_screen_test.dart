import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter/foundation.dart' show ValueKey;
import 'package:flutter/material.dart'
    show MaterialApp, Size, TextFormField;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:finanzas_app/database/app_database.dart';
import 'package:finanzas_app/models/money_medium.dart';
import 'package:finanzas_app/screens/expenses/expenses_screen.dart';
import 'package:finanzas_app/services/app_settings_service.dart';
import 'package:finanzas_app/services/database_service.dart';
import 'package:finanzas_app/theme/app_theme.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('respeta el orden configurado al elegir una categoría', (
    tester,
  ) async {
    final service = DatabaseService(AppDatabase(NativeDatabase.memory()));
    addTearDown(service.close);
    await _prepareTemporaryStorage(tester);
    await _saveExpenseCategories(tester, ['Zeta', 'Alfa', 'Beta']);
    await service.agregarIngreso(monto: 100, fecha: DateTime.now());
    await _mountExpensesScreen(tester, service: service);
    await _pumpUntilFound(tester, find.byTooltip('Agregar gasto'));

    await tester.tap(find.byTooltip('Agregar gasto'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('expense-category')));
    await tester.pumpAndSettle();

    final zeta = tester.getTopLeft(
      find.byKey(const ValueKey('expense-category-option-Zeta')),
    );
    final alfa = tester.getTopLeft(
      find.byKey(const ValueKey('expense-category-option-Alfa')),
    );
    final beta = tester.getTopLeft(
      find.byKey(const ValueKey('expense-category-option-Beta')),
    );
    expect(zeta.dy, lessThan(alfa.dy));
    expect(alfa.dy, lessThan(beta.dy));
    _expectNoTestException(tester);
  });

  testWidgets('valida, crea, muestra y elimina gastos en 360 px', (
    tester,
  ) async {
    final service = DatabaseService(AppDatabase(NativeDatabase.memory()));
    addTearDown(service.close);
    await _prepareTemporaryStorage(tester);
    await _saveExpenseCategories(tester, ['Mercado', 'Mascotas']);
    await service.agregarIngreso(
      monto: 2000000,
      fecha: DateTime.now(),
      medio: MoneyMedium.cash,
    );
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await _mountExpensesScreen(tester, service: service);
    await _pumpUntilFound(
      tester,
      find.text(
        'Todavía no hay gastos por aquí. ¡Ojalá siga así un buen rato!',
      ),
    );

    expect(find.text(r'$ 0'), findsOneWidget);
    expect(find.text('0'), findsNWidgets(2));
    _expectNoTestException(tester);

    await tester.tap(find.byTooltip('Agregar gasto'));
    await tester.pumpAndSettle();
    expect(find.text('Nuevo gasto'), findsOneWidget);

    await tester.tap(find.text('Guardar gasto'));
    await tester.pumpAndSettle();
    expect(find.text('Escribe el nombre del gasto.'), findsOneWidget);
    expect(find.text('Escribe un monto mayor que cero.'), findsOneWidget);
    expect(find.text('Elige una categoría.'), findsOneWidget);

    await tester.enterText(
      find.byKey(const ValueKey('expense-name')),
      'Compra mercado',
    );
    await tester.enterText(find.byKey(const ValueKey('expense-amount')), '0');
    await tester.tap(find.text('Guardar gasto'));
    await tester.pumpAndSettle();
    expect(find.text('Escribe un monto mayor que cero.'), findsOneWidget);

    await tester.enterText(
      find.byKey(const ValueKey('expense-amount')),
      '25.75',
    );
    await tester.tap(find.byKey(const ValueKey('expense-category')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Mercado').last);
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('expense-note')),
      'Frutas y verduras',
    );
    await tester.ensureVisible(find.text('Guardar gasto'));
    await tester.tap(find.text('Guardar gasto'));
    await tester.pumpAndSettle();

    await _pumpUntilFound(tester, find.text('Compra mercado'));
    expect(find.text(r'$ 25,75'), findsNWidgets(2));
    expect(find.text('Mercado'), findsOneWidget);
    expect(find.text('Frutas y verduras'), findsOneWidget);
    expect(find.text('1'), findsNWidgets(2));
    _expectNoTestException(tester);

    await tester.tap(find.byTooltip('Editar gasto'));
    await tester.pumpAndSettle();
    expect(find.text('Editar gasto'), findsOneWidget);
    expect(
      tester
          .widget<TextFormField>(find.byKey(const ValueKey('expense-name')))
          .controller!
          .text,
      'Compra mercado',
    );
    expect(
      tester
          .widget<TextFormField>(find.byKey(const ValueKey('expense-amount')))
          .controller!
          .text,
      '25,75',
    );
    expect(
      tester
          .widget<TextFormField>(find.byKey(const ValueKey('expense-note')))
          .controller!
          .text,
      'Frutas y verduras',
    );
    await tester.enterText(
      find.byKey(const ValueKey('expense-name')),
      'Compra actualizada',
    );
    await tester.enterText(
      find.byKey(const ValueKey('expense-amount')),
      '1250000',
    );
    await tester.tap(find.byKey(const ValueKey('expense-category')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Mascotas').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Guardar cambios'));
    await tester.pumpAndSettle();
    await _pumpUntilFound(tester, find.text('Compra actualizada'));
    expect(find.text(r'$ 1.250.000'), findsNWidgets(2));
    expect(find.text('Mascotas'), findsOneWidget);
    expect(find.text('Compra mercado'), findsNothing);

    await tester.tap(find.byTooltip('Editar gasto'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('expense-name')),
      'Cambio cancelado',
    );
    await tester.tap(find.text('Cancelar'));
    await tester.pumpAndSettle();
    expect(find.text('Compra actualizada'), findsOneWidget);
    expect(find.text('Cambio cancelado'), findsNothing);

    await tester.tap(find.byTooltip('Eliminar gasto'));
    await tester.pumpAndSettle();
    expect(find.text('¿Borrar este gasto?'), findsOneWidget);
    await tester.tap(find.text('Conservar'));
    await tester.pumpAndSettle();
    expect(find.text('Compra actualizada'), findsOneWidget);

    await tester.tap(find.byTooltip('Eliminar gasto'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Borrar gasto'));
    await tester.pumpAndSettle();
    await _pumpUntilFound(
      tester,
      find.text(
        'Todavía no hay gastos por aquí. ¡Ojalá siga así un buen rato!',
      ),
    );
    expect(find.text(r'$ 0'), findsOneWidget);
    _expectNoTestException(tester);
  });

  testWidgets('muestra saldo por origen y no permite exceder la cuenta', (
    tester,
  ) async {
    final service = DatabaseService(AppDatabase(NativeDatabase.memory()));
    addTearDown(service.close);
    await _prepareTemporaryStorage(tester);
    await _saveExpenseCategories(tester, ['Mercado']);
    final date = DateTime.now();
    late int nequiId;
    late int bankId;
    await service.agregarIngreso(
      monto: 80000,
      fecha: date,
      medio: MoneyMedium.cash,
    );
    nequiId = await service.crearCuentaDigital('Nequi');
    bankId = await service.crearCuentaDigital('Bancolombia');
    await service.agregarIngreso(
      monto: 150000,
      fecha: date,
      medio: MoneyMedium.digital,
      cuentaDigitalId: nequiId,
    );
    await service.agregarIngreso(
      monto: 320000,
      fecha: date,
      medio: MoneyMedium.digital,
      cuentaDigitalId: bankId,
    );

    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await _mountExpensesScreen(tester, service: service);
    await _pumpUntilFound(tester, find.byTooltip('Agregar gasto'));

    await tester.tap(find.byTooltip('Agregar gasto'));
    await tester.pumpAndSettle();
    expect(find.text('¿De dónde sale el dinero?'), findsOneWidget);
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('money-source-cash')),
        matching: find.text(r'$ 80.000'),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.byKey(ValueKey('money-source-account-$nequiId')),
        matching: find.text(r'$ 150.000'),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.byKey(ValueKey('money-source-account-$bankId')),
        matching: find.text(r'$ 320.000'),
      ),
      findsOneWidget,
    );

    await tester.enterText(
      find.byKey(const ValueKey('expense-name')),
      'Compra desde Nequi',
    );
    await tester.enterText(
      find.byKey(const ValueKey('expense-amount')),
      '200000',
    );
    await tester.tap(find.byKey(const ValueKey('expense-category')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Mercado').last);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(ValueKey('money-source-account-$nequiId')));
    await tester.tap(find.text('Guardar gasto'));
    await tester.pumpAndSettle();

    expect(
      find.textContaining('El saldo de esta cuenta es insuficiente'),
      findsOneWidget,
    );
    expect(await service.obtenerGastos(), isEmpty);
    expect(
      (await service.obtenerCuentasDigitales())
          .singleWhere((account) => account.account.id == nequiId)
          .balance,
      150000,
    );

    await tester.enterText(
      find.byKey(const ValueKey('expense-amount')),
      '150000',
    );
    await tester.tap(find.text('Guardar gasto'));
    await tester.pumpAndSettle();
    await _pumpUntilFound(tester, find.text('Compra desde Nequi'));

    final expenses = await service.obtenerGastos();
    expect(expenses, hasLength(1));
    expect(expenses.single.cuentaDigitalId, nequiId);
    expect(expenses.single.monto, 150000);
    final accounts = await service.obtenerCuentasDigitales();
    expect(
      accounts.singleWhere((account) => account.account.id == nequiId).balance,
      0,
    );
    expect(
      accounts.singleWhere((account) => account.account.id == bankId).balance,
      320000,
    );
    expect((await service.obtenerSaldosPorMedio()).total, 400000);
    expect(tester.takeException(), isNull);
  });

  testWidgets('ordena los gastos del más reciente al más antiguo', (
    tester,
  ) async {
    final service = DatabaseService(AppDatabase(NativeDatabase.memory()));
    addTearDown(service.close);
    final now = DateTime.now();
    await service.agregarIngreso(monto: 100, fecha: now);
    await service.agregarGasto(
      nombre: 'Gasto anterior',
      monto: 10,
      categoria: 'Otros',
      fecha: now.subtract(const Duration(days: 2)),
    );
    await service.agregarGasto(
      nombre: 'Gasto reciente',
      monto: 20,
      categoria: 'Otros',
      fecha: now,
    );

    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await _mountExpensesScreen(tester, service: service);
    await _pumpUntilFound(tester, find.text('Gasto reciente'));

    final recentPosition = tester.getTopLeft(find.text('Gasto reciente')).dy;
    final olderPosition = tester.getTopLeft(find.text('Gasto anterior')).dy;
    expect(recentPosition, lessThan(olderPosition));
    _expectNoTestException(tester);
  });

  testWidgets('respeta el orden configurado en los filtros de categorías', (
    tester,
  ) async {
    final service = DatabaseService(AppDatabase(NativeDatabase.memory()));
    addTearDown(service.close);
    await _prepareTemporaryStorage(tester);
    await _saveExpenseCategories(tester, ['Beta', 'Zeta', 'Alfa']);
    final now = DateTime.now();
    await service.agregarGasto(
      nombre: 'Compra Zeta',
      monto: 70,
      categoria: 'Zeta',
      fecha: now,
    );
    await service.agregarGasto(
      nombre: 'Compra Alfa',
      monto: 35,
      categoria: 'Alfa',
      fecha: now,
    );
    await service.agregarGasto(
      nombre: 'Compra Beta',
      monto: 20,
      categoria: 'Beta',
      fecha: now,
    );
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await _mountExpensesScreen(tester, service: service);
    await _pumpUntilFound(
      tester,
      find.byKey(const ValueKey('expense-category-filter-Zeta')),
    );

    final betaX = tester
        .getTopLeft(
          find.byKey(const ValueKey('expense-category-filter-Beta')),
        )
        .dx;
    final zetaX = tester
        .getTopLeft(
          find.byKey(const ValueKey('expense-category-filter-Zeta')),
        )
        .dx;
    final alfaX = tester
        .getTopLeft(
          find.byKey(const ValueKey('expense-category-filter-Alfa')),
        )
        .dx;
    expect(betaX, lessThan(zetaX));
    expect(zetaX, lessThan(alfaX));
    expect(
      find.byKey(const ValueKey('expense-category-sort')),
      findsNothing,
    );
    expect(find.text('Mayor gasto: Zeta'), findsOneWidget);
    expect(find.text(r'$ 70'), findsOneWidget);
    _expectNoTestException(tester);
  });

  testWidgets('no ofrece categorías históricas al registrar un gasto nuevo', (
    tester,
  ) async {
    final service = DatabaseService(AppDatabase(NativeDatabase.memory()));
    addTearDown(service.close);
    await service.agregarIngreso(monto: 100, fecha: DateTime(2026, 10, 1));
    await service.agregarGasto(
      nombre: 'Compra anterior',
      monto: 20,
      categoria: 'Comidas',
      fecha: DateTime(2026, 10, 1),
    );
    await service.agregarGasto(
      nombre: 'Alimento anterior',
      monto: 30,
      categoria: 'Comida para gatos',
      fecha: DateTime(2026, 10, 2),
    );
    await service.agregarGasto(
      nombre: 'Arena',
      monto: 40,
      categoria: 'Mascotas',
      fecha: DateTime(2026, 10, 3),
    );

    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await _mountExpensesScreen(tester, service: service);
    await _pumpUntilFound(tester, find.text('Compra anterior'));
    await tester.tap(find.byTooltip('Agregar gasto'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('expense-category')));
    await tester.pumpAndSettle();

    expect(
      find.text(
        'Aún no tienes categorías. Agrégalas en Configuración.',
      ),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('expense-category-option-Comidaaaa')),
      findsNothing,
    );
    expect(
      find.byKey(
        const ValueKey('expense-category-option-Comida para bichos'),
      ),
      findsNothing,
    );
    expect(
      find.byKey(const ValueKey('expense-category-option-Comida')),
      findsNothing,
    );
    expect(
      find.byKey(const ValueKey('expense-category-option-Comidas')),
      findsNothing,
    );
    expect(
      find.byKey(const ValueKey('expense-category-option-Comida para gatos')),
      findsNothing,
    );
    expect(
      find.byKey(
        const ValueKey('expense-category-option-Comida para los bichos'),
      ),
      findsNothing,
    );
    expect(
      find.byKey(const ValueKey('expense-category-option-Mascotas')),
      findsNothing,
    );
    _expectNoTestException(tester);
  });

  testWidgets('muestra los abonos de deuda como movimientos de solo lectura', (
    tester,
  ) async {
    final service = DatabaseService(AppDatabase(NativeDatabase.memory()));
    addTearDown(service.close);
    final now = DateTime.now();
    await service.agregarIngreso(monto: 300, fecha: now);
    await service.distribuirSaldoDisponible(efectivo: 300, digital: 0);
    final debtId = await service.agregarDeuda(
      nombre: 'Préstamo del celular',
      montoOriginal: 100,
      cuota: 50,
      cuotasTotales: 2,
    );
    await service.registrarPagoDeuda(
      deudaId: debtId,
      monto: 50,
      fecha: now,
      operationId: 'expenses-screen-debt-payment',
      medio: MoneyMedium.cash,
    );

    await _mountExpensesScreen(tester, service: service);
    await _pumpUntilFound(
      tester,
      find.text('Pago de deuda · Préstamo del celular'),
    );

    expect(find.text('Efectivo'), findsOneWidget);
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('expense-1')),
        matching: find.text(r'$ 50'),
      ),
      findsOneWidget,
    );
    expect(find.text('Gastos y pagos de deudas'), findsOneWidget);
    expect(find.byTooltip('Editar gasto'), findsNothing);
    expect(find.byTooltip('Eliminar gasto'), findsNothing);
    _expectNoTestException(tester);
  });
}

Future<void> _mountExpensesScreen(
  WidgetTester tester, {
  DatabaseService? service,
}) async {
  await tester.runAsync(
    () => tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.darkTheme,
        home: ExpensesScreen(databaseService: service),
      ),
    ),
  );
}

Future<void> _saveExpenseCategories(
  WidgetTester tester,
  List<String> categories,
) async {
  await tester.runAsync(
    () => const AppSettingsService().save(
      AppSettings.defaults().copyWith(expenseCategories: categories),
    ),
  );
}

Future<void> _prepareTemporaryStorage(WidgetTester tester) async {
  late Directory directory;
  await tester.runAsync(() async {
    directory = await Directory.systemTemp.createTemp(
      'finanzas_app_expenses_test_',
    );
  });
  const pathProviderChannel = MethodChannel('plugins.flutter.io/path_provider');
  TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      .setMockMethodCallHandler(pathProviderChannel, (call) async {
        switch (call.method) {
          case 'getApplicationDocumentsDirectory':
          case 'getTemporaryDirectory':
            return directory.path;
          default:
            throw MissingPluginException('Método no esperado: ${call.method}');
        }
      });

  addTearDown(() async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(pathProviderChannel, null);
    if (await directory.exists()) {
      await tester.runAsync(() => directory.delete(recursive: true));
    }
  });
}

Future<void> _pumpUntilFound(WidgetTester tester, Finder finder) async {
  for (var attempt = 0; attempt < 100; attempt++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 20)),
    );
    await tester.pump();
    if (finder.evaluate().isNotEmpty) return;
  }
  fail('No se encontró el contenido esperado: $finder');
}

void _expectNoTestException(WidgetTester tester) {
  expect(tester.takeException(), isNull);
}

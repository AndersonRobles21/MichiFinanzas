import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:finanzas_app/database/app_database.dart';
import 'package:finanzas_app/models/money_medium.dart';
import 'package:finanzas_app/services/database_service.dart';
import 'package:finanzas_app/utils/money_format.dart';
import 'package:finanzas_app/utils/savings_chain_calculator.dart';

void main() {
  test('loads all chain payments grouped by chain and sequence', () async {
    final service = DatabaseService(AppDatabase(NativeDatabase.memory()));
    addTearDown(service.close);

    final firstChain = await service.crearCadenaAhorro(
      nombre: 'Primera',
      valorAporte: 100,
      fechaPrimerAporte: DateTime(2026, 1, 1),
      fechaRecepcion: DateTime(2026, 2, 1),
      fechaFinalizacion: DateTime(2026, 1, 16),
    );
    final secondChain = await service.crearCadenaAhorro(
      nombre: 'Segunda',
      valorAporte: 200,
      fechaPrimerAporte: DateTime(2026, 1, 1),
      fechaRecepcion: DateTime(2026, 2, 1),
      fechaFinalizacion: DateTime(2026, 1, 1),
    );

    final payments = await service.obtenerAportesDeTodasLasCadenas();
    expect(payments.map((payment) => payment.cadenaId), [
      firstChain,
      firstChain,
      secondChain,
    ]);
    expect(payments.map((payment) => payment.numero), [1, 2, 1]);
  });

  test('editing a chain updates its dates and scheduled payments', () async {
    final service = DatabaseService(AppDatabase(NativeDatabase.memory()));
    addTearDown(service.close);

    final chainId = await service.crearCadenaAhorro(
      nombre: 'Cadena editable',
      valorAporte: 100,
      fechaPrimerAporte: DateTime(2026, 1, 1),
      fechaRecepcion: DateTime(2026, 2, 1),
      fechaFinalizacion: DateTime(2026, 1, 31),
    );

    await service.actualizarCadenaAhorro(
      id: chainId,
      nombre: 'Cadena actualizada',
      valorAporte: 150,
      fechaPrimerAporte: DateTime(2026, 1, 5),
      fechaRecepcion: DateTime(2026, 2, 5),
      fechaFinalizacion: DateTime(2026, 1, 30),
      notas: 'Fechas modificadas',
    );

    final chain = (await service.obtenerCadenasAhorro()).single;
    expect(chain.nombre, 'Cadena actualizada');
    expect(chain.fechaPrimerAporte, DateTime(2026, 1, 5));
    expect(chain.fechaRecepcion, DateTime(2026, 2, 5));
    expect(chain.fechaFinalizacion, DateTime(2026, 1, 30));
    expect(
      (await service.obtenerAportesCadenaAhorro(chainId))
          .map((payment) => payment.fechaProgramada),
      [DateTime(2026, 1, 5), DateTime(2026, 1, 20)],
    );
  });

  test(
    'deletes a chain with overdue payments marked without spending money',
    () async {
      final service = DatabaseService(AppDatabase(NativeDatabase.memory()));
      addTearDown(service.close);

      final chainId = await service.crearCadenaAhorro(
        nombre: 'Cadena por eliminar',
        valorAporte: 100,
        fechaPrimerAporte: DateTime(2020, 1, 1),
        fechaRecepcion: DateTime(2020, 2, 1),
        fechaFinalizacion: DateTime(2020, 1, 16),
      );
      await service.marcarAportesVencidosDeCadenaPagados(
        cadenaId: chainId,
      );
      final payments = await service.obtenerAportesCadenaAhorro(chainId);

      expect(payments.every((payment) => payment.pagado), isTrue);
      expect(await service.obtenerGastos(), isEmpty);
      await service.eliminarCadenaAhorro(chainId);

      expect(await service.obtenerCadenasAhorro(), isEmpty);
      expect(await service.obtenerAportesCadenaAhorro(chainId), isEmpty);
      expect(await service.obtenerSaldoDisponible(), 0);
    },
  );

  test(
    'confirming reception deposits the chain total into a chosen account',
    () async {
      final service = DatabaseService(AppDatabase(NativeDatabase.memory()));
      addTearDown(service.close);

      final accountId = await service.crearCuentaDigital('Cuenta para recibir');
      final chainId = await service.crearCadenaAhorro(
        nombre: 'Cadena recibida',
        valorAporte: 100,
        fechaPrimerAporte: DateTime(2026, 1, 1),
        fechaRecepcion: DateTime(2026, 1, 20),
        fechaFinalizacion: DateTime(2026, 1, 16),
      );

      await service.confirmarRecepcionCadenaAhorro(
        cadenaId: chainId,
        fechaRecepcion: DateTime(2026, 1, 20),
        medio: MoneyMedium.digital,
        cuentaDigitalId: accountId,
      );

      expect((await service.obtenerCuentasDigitales()).single.balance, 200);
      final income = (await service.obtenerIngresos()).single;
      expect(income.monto, 200);
      expect(income.cuentaDigitalId, accountId);
      expect((await service.obtenerCadenasAhorro()).single.recibida, isTrue);
      await expectLater(
        service.eliminarCadenaAhorro(chainId),
        throwsA(isA<DatabaseServiceException>()),
      );
      await expectLater(
        service.confirmarRecepcionCadenaAhorro(
          cadenaId: chainId,
          fechaRecepcion: DateTime(2026, 1, 20),
          medio: MoneyMedium.digital,
          cuentaDigitalId: accountId,
        ),
        throwsA(isA<DatabaseServiceException>()),
      );
      expect((await service.obtenerCuentasDigitales()).single.balance, 200);
    },
  );

  test('keeps chains with a real contribution expense protected', () async {
    final service = DatabaseService(AppDatabase(NativeDatabase.memory()));
    addTearDown(service.close);
    final date = DateTime(2026, 1, 1);
    await service.agregarIngreso(monto: 500, fecha: date);
    final chainId = await service.crearCadenaAhorro(
      nombre: 'Cadena con gasto real',
      valorAporte: 100,
      fechaPrimerAporte: date,
      fechaRecepcion: DateTime(2026, 2, 1),
      fechaFinalizacion: date,
    );
    final payment = (await service.obtenerAportesCadenaAhorro(chainId)).single;
    await service.registrarAporteCadenaPagado(
      aporteId: payment.id,
      fechaPagado: date,
      medio: MoneyMedium.cash,
    );

    await expectLater(
      service.eliminarCadenaAhorro(chainId),
      throwsA(isA<DatabaseServiceException>()),
    );
    expect(await service.obtenerCadenasAhorro(), hasLength(1));
    expect(await service.obtenerGastos(), hasLength(1));
  });

  group('Savings chain calculator', () {
    test('generates payments every 15 calendar days across a year', () {
      final dates = generateSavingsChainDates(
        firstPayment: DateTime(2026, 12, 20),
        numberOfPayments: 4,
      );
      expect(dates.map((date) => date.day).toList(), [20, 4, 19, 3]);
    });

    test('does not invent a payment beyond the final date', () {
      final plan = calculateSavingsChainPlan(
        firstPayment: DateTime(2026, 1, 1),
        finalPayment: DateTime(2026, 2, 10),
        contribution: 100,
      );
      expect(plan.numberOfPayments, 3);
      expect(plan.effectiveLastPayment, DateTime(2026, 1, 31));
      expect(plan.totalCommitted, 300);
    });

    test('rejects invalid values and incoherent dates', () {
      expect(
        () => calculateSavingsChainPlan(
          firstPayment: DateTime(2026, 2, 1),
          finalPayment: DateTime(2026, 1, 1),
          contribution: 100,
        ),
        throwsArgumentError,
      );
      expect(
        () => calculateSavingsChainPlan(
          firstPayment: DateTime(2026, 1, 1),
          finalPayment: DateTime(2026, 2, 1),
          contribution: 0,
        ),
        throwsArgumentError,
      );
    });

    test('formats and parses Colombian money values', () {
      expect(formatAmount(100000), '100.000');
      expect(parseMoney('100.000'), 100000);
      expect(parseMoney('100.000,50'), 100000.5);
    });
  });
}

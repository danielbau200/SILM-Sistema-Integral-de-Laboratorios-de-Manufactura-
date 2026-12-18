import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:postgres/postgres.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:silm/database.dart';
import 'package:silm/institutional_settings.dart';
import 'package:silm/models.dart';
import 'package:silm/postgres_sync_service.dart';
import 'package:silm/templates/template_models.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Connection verifyConn;

  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    AppDatabase.resetForTesting();
    PostgresSyncService.instance.setAllowInTests(true);

    verifyConn = await Connection.open(
      Endpoint(
        host: Platform.environment['SILM_DB_HOST'] ?? '127.0.0.1',
        port: int.tryParse(Platform.environment['SILM_DB_PORT'] ?? '') ?? 5432,
        database: Platform.environment['SILM_DB_NAME'] ?? 'silm_db',
        username: Platform.environment['SILM_DB_USER'] ?? 'postgres',
        password: Platform.environment['SILM_DB_PASSWORD'] ?? 'postgres',
      ),
      settings: const ConnectionSettings(sslMode: SslMode.disable),
    );
  });

  tearDownAll(() async {
    PostgresSyncService.instance.setAllowInTests(false);
    await PostgresSyncService.instance.close();
    await verifyConn.close();
  });

  test('persists spools, consumables, external materials, prints, orders, and config in silm_db',
      () async {
    final db = AppDatabase();
    const spoolId = 'test-pg-spool-001';
    const consId = 'test-pg-cons-001';
    const extId = 'test-pg-ext-001';
    const orderId = 'test-pg-order-001';

    final spool = InventoryItem(
      id: spoolId,
      material: 'PETG-TEST',
      color: 'Azul Cobalto Test',
      colorHex: '#1D4ED8',
      stockActual: 850,
      stockInicial: 1000,
      brand: 'Polymaker',
      finish: 'Brillante',
      price: 490,
      location: 'CMI · Estante Test',
    );
    final cons = InventoryItem(
      id: consId,
      material: 'Consumible',
      color: 'Boquilla Test 0.4mm',
      stockActual: 5,
      stockInicial: 6,
      stockUnit: 'piezas',
      finish: 'Insumo',
      price: 120,
      location: 'CMI · Gabinete Test',
    );
    final ext = ExternalMaterial(
      id: extId,
      material: 'ABS-TEST',
      color: 'Negro Test',
      grams: 600,
      source: 'Alumno Test',
    );

    final record = PrintRecord(
      pieceType: 'Engrane PG Test',
      figureCategory: 'Pieza Funcional',
      date: DateTime(2026, 12, 17, 14, 0).millisecondsSinceEpoch,
      materials: [
        MaterialData(
          type: 'PETG-TEST',
          grams: 45,
          color: 0xFF1D4ED8,
          colorName: 'Azul Cobalto Test',
          spoolId: spoolId,
        ),
      ],
      printerName: 'Bambu Lab P1S Test',
      cantidad: 2,
      requesterType: 'Estudiante',
      requesterName: 'Juan Pérez Test',
      printTime: '1h 30m',
      projectName: 'Proyecto Verificación BD',
    );

    final order = MaterialOrderSyncEntry(
      id: orderId,
      batchId: 'test-pg-batch-001',
      createdAt: DateTime(2026, 12, 17, 14, 15),
      link: 'https://ejemplo.com/petg',
      material: 'PETG-TEST',
      color: 'Azul Cobalto Test',
      urgency: 'Alta',
      urgencyType: 'Urgente',
      urgencyDetails: 'Stock bajo en prueba',
      spoolGrams: 1000,
      cost: 490,
      isConsumableOnly: false,
      consumableRequests: const [
        (
          name: 'Boquilla Test 0.4mm',
          quantity: '2 piezas',
          urgency: 'Media',
          urgencyDetails: 'Repuesto',
          cost: 120,
        ),
      ],
    );

    try {
      await db.insertItem(spool);
      await db.insertItem(cons);
      await db.insertExternalMaterial(ext);
      final recId = await db.insertRecord(record);

      await PostgresSyncService.instance.syncMaterialOrders([order]);
      await InstitutionalSettings.instance.saveConfig(
        const InstitutionalConfig(
          directorName: 'DIRECTOR VERIFICACIÓN BD',
        ),
      );

      // Verify in PostgreSQL directly
      final spoolUuid = PostgresSyncService.toStableUuid(spoolId);
      final consUuid = PostgresSyncService.toStableUuid(consId);

      final spoolRows = await verifyConn.execute(
        Sql.named(
            'SELECT stock_actual_g::float8 FROM bobinas_inventario WHERE id = @id::uuid'),
        parameters: {'id': spoolUuid},
      );
      expect(spoolRows, hasLength(1));
      expect(spoolRows.first[0], 850.0);

      final consRows = await verifyConn.execute(
        Sql.named(
            'SELECT nombre, stock_actual::float8 FROM consumibles_catalogo WHERE id = @id::uuid'),
        parameters: {'id': consUuid},
      );
      expect(consRows, hasLength(1));
      expect(consRows.first[0], 'Boquilla Test 0.4mm');

      final extRows = await verifyConn.execute(
        Sql.named(
            'SELECT propietario FROM materiales_externos WHERE id = @id'),
        parameters: {'id': extId},
      );
      expect(extRows, hasLength(1));
      expect(extRows.first[0], 'Alumno Test');

      final orderPrintRows = await verifyConn.execute(
        Sql.named(
            'SELECT nombre_pieza, minutos_totales FROM ordenes_impresion WHERE folio_orden = @folio'),
        parameters: {'folio': 'SILM-$recId'},
      );
      expect(orderPrintRows, hasLength(1));
      expect(orderPrintRows.first[0], 'Engrane PG Test');
      expect(orderPrintRows.first[1], 90);

      final matOrderRows = await verifyConn.execute(
        Sql.named(
            'SELECT costo_total_pedido::float8 FROM pedidos_materiales WHERE id = @id'),
        parameters: {'id': orderId},
      );
      expect(matOrderRows, hasLength(1));
      expect(matOrderRows.first[0], 610.0);

      final cfgRows = await verifyConn.execute(
        Sql.named(
            'SELECT director_name FROM config_institucional ORDER BY id LIMIT 1'),
      );
      expect(cfgRows.first[0], 'DIRECTOR VERIFICACIÓN BD');

      // Verify delete propagation
      await db.deleteRecord(record);
      final deletedOrder = await verifyConn.execute(
        Sql.named(
            'SELECT id FROM ordenes_impresion WHERE folio_orden = @folio'),
        parameters: {'folio': 'SILM-$recId'},
      );
      expect(deletedOrder, isEmpty);
    } finally {
      // Clean up test rows from PostgreSQL
      await db.deleteExternalMaterial(extId);
      await db.deleteItem(spool);
      await db.deleteItem(cons);
      await verifyConn.execute(
        Sql.named('DELETE FROM pedidos_materiales WHERE id = @id'),
        parameters: {'id': orderId},
      );
      await verifyConn.execute(
        Sql.named(
            'DELETE FROM impresoras WHERE nombre_identificador = @name'),
        parameters: {'name': 'Bambu Lab P1S Test'},
      );
      await verifyConn.execute(
        Sql.named(
            'DELETE FROM proyectos_solicitantes WHERE solicitante_nombre = @name'),
        parameters: {'name': 'Juan Pérez Test'},
      );
      await InstitutionalSettings.instance.saveConfig(const InstitutionalConfig());
    }
  });
}

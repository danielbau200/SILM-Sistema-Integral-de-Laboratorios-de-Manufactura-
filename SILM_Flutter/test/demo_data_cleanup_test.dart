import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:silm/database.dart';
import 'package:silm/models.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('Demo cleanup removes only marked records and inventory items',
      () async {
    SharedPreferences.setMockInitialValues({});
    final db = AppDatabase();
    final demoItem = InventoryItem(
      id: 'demo-pla-black',
      material: 'PLA',
      color: 'Negro',
      stockActual: 500,
      stockInicial: 1000,
    );
    final regularItem = InventoryItem(
      id: 'regular-inventory-item',
      material: 'PLA',
      color: 'Blanco',
      stockActual: 700,
      stockInicial: 1000,
    );
    final demoExternal = ExternalMaterial(
      id: 'demo-external-sample',
      material: 'PETG',
      color: 'Azul',
      grams: 250,
      source: 'Muestra temporal',
    );
    final regularExternal = ExternalMaterial(
      id: 'regular-external-sample',
      material: 'PLA',
      color: 'Rojo',
      grams: 150,
      source: 'Préstamo de laboratorio',
    );
    await db.insertItem(demoItem);
    await db.insertItem(regularItem);
    await db.insertExternalMaterial(demoExternal);
    await db.insertExternalMaterial(regularExternal);

    final demoRecord = PrintRecord(
      pieceType: 'demo_piece.stl',
      projectName: 'DEMO: Proyecto de prueba',
      figureCategory: 'Prototipo',
      date: DateTime.now().millisecondsSinceEpoch,
      materials: [],
    );
    final regularRecord = PrintRecord(
      pieceType: 'regular_piece.stl',
      projectName: 'Proyecto real',
      figureCategory: 'Prototipo',
      date: DateTime.now().millisecondsSinceEpoch,
      materials: [],
    );
    await db.insertRecord(demoRecord);
    await db.insertRecord(regularRecord);

    await db.removeDemoDataIfPresent();
    await db.removeDemoDataIfPresent();

    expect((await db.records()).map((record) => record.id), [regularRecord.id]);
    expect(
      (await db.inventory()).map((item) => item.id),
      [regularItem.id],
    );
    expect(
      (await db.externalMaterials()).map((item) => item.id),
      [regularExternal.id],
    );

    await db.seedTemporaryDemoData();
    await db.seedTemporaryDemoData();
    expect(
        (await db.records()).where(
          (record) => record.projectName?.startsWith('DEMO: ') == true,
        ),
        hasLength(5));
    final demoInventory =
        (await db.inventory()).where((item) => item.id.startsWith('demo-'));
    expect(demoInventory, hasLength(10));
    final demoConsumables =
        demoInventory.where((item) => item.isConsumable).toList();
    expect(demoConsumables, hasLength(3));
    expect(
      demoConsumables.map((item) => item.color),
      containsAll([
        'Boquilla de acero 0.4 mm',
        'Adhesivo para cama',
        'Cuchilla de repuesto',
      ]),
    );
    expect(
      demoConsumables.map((item) => item.stockUnit),
      containsAll(['piezas', 'frascos']),
    );
    final externalInventory =
        demoInventory.where((item) => item.isExternal).toList();
    expect(externalInventory, hasLength(2));
    expect(
      externalInventory.map((item) => item.externalOwner),
      containsAll(['Equipo de robótica', 'Docente Ana Torres']),
    );
    expect(
      (await db.externalMaterials())
          .where((item) => item.id.startsWith('demo-')),
      hasLength(2),
    );
    expect(
      (await db.externalMaterials())
          .map((item) => item.source)
          .whereType<String>(),
      containsAll([
        'Préstamo de taller de robótica',
        'Aportación temporal de docente',
      ]),
    );

    await db.removeDemoDataIfPresent();
    expect((await db.records()).map((record) => record.id), [regularRecord.id]);
    expect((await db.inventory()).map((item) => item.id), [regularItem.id]);
    expect(
      (await db.externalMaterials()).map((item) => item.id),
      [regularExternal.id],
    );
  });
}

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
    await db.insertItem(demoItem);
    await db.insertItem(regularItem);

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
  });
}

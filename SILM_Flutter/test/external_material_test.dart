import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:silm/controllers.dart';
import 'package:silm/database.dart';
import 'package:silm/models.dart';
import 'package:silm/screens.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('External material stays out of inventory until explicitly promoted',
      () async {
    SharedPreferences.setMockInitialValues({});
    final db = AppDatabase();
    final external = ExternalMaterial(
      id: 'external-material-promotion-test',
      material: 'PETG',
      color: 'Azul',
      grams: 250,
      initialGrams: 350,
      brand: 'Prueba',
      finish: 'Mate',
      price: 420,
      source: 'Docente',
      notes: 'Bobina parcialmente usada',
      enUso: true,
    );

    await db.insertExternalMaterial(external);
    expect(
      (await db.inventory()).where((item) => item.id == external.id),
      isEmpty,
    );
    expect(
      (await db.externalMaterials()).where((item) => item.id == external.id),
      hasLength(1),
    );

    await db.keepExternalMaterialOutside(external.id);
    expect(
      (await db.externalMaterials())
          .singleWhere((item) => item.id == external.id)
          .status,
      ExternalMaterialStatus.keptOutside,
    );
    expect(
      (await db.inventory()).where((item) => item.id == external.id),
      isEmpty,
    );

    final vm = InventoryViewModel(db);
    addTearDown(vm.dispose);
    await vm.addExternalMaterialToInventory(external);

    expect(
      (await db.externalMaterials()).where((item) => item.id == external.id),
      isEmpty,
    );
    final promoted = (await db.inventory()).singleWhere(
      (inventoryItem) =>
          inventoryItem.brand == external.brand &&
          inventoryItem.notes?.contains(external.source!) == true,
    );
    expect(promoted.stockActual, 250);
    expect(promoted.stockInicial, 350);
    expect(promoted.finish, 'Mate');
    expect(promoted.price, 420);
    expect(promoted.enUso, isTrue);
    expect(promoted.notes, contains('Docente'));

    final discarded = ExternalMaterial(
      id: 'external-material-discard-test',
      material: 'PLA',
      color: 'Rojo',
      grams: 100,
    );
    await db.insertExternalMaterial(discarded);
    await db.deleteExternalMaterial(discarded.id);
    expect(
      (await db.externalMaterials()).where((item) => item.id == discarded.id),
      isEmpty,
    );
    expect(
      (await db.inventory()).where((item) => item.id == discarded.id),
      isEmpty,
    );
  });

  testWidgets('Inventory offers and opens the external materials tray',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(1600, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final vm = InventoryViewModel(AppDatabase());
    addTearDown(vm.dispose);
    await tester.pumpWidget(
      MaterialApp(home: InventoryScreen(vm: vm, isPinned: true)),
    );
    await tester.pumpAndSettle();

    expect(find.text('Material externo'), findsOneWidget);
    await tester.tap(find.text('Material externo'));
    await tester.pumpAndSettle();
    expect(find.text('Registrar Material Externo'), findsOneWidget);
    expect(find.text('1. IDENTIFICACIÓN DEL MATERIAL'), findsOneWidget);
    await tester.tap(find.textContaining('Bandeja ('));
    await tester.pumpAndSettle();
    expect(find.text('Bandeja de material externo'), findsOneWidget);
  });
}

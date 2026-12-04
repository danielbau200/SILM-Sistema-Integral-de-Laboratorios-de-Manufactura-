import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:silm/controllers.dart';
import 'package:silm/database.dart';
import 'package:silm/models.dart';
import 'package:silm/screens.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    AppDatabase.resetForTesting();
    SharedPreferences.setMockInitialValues({});
  });

  test('Consumables received from an order are merged into inventory',
      () async {
    final db = AppDatabase();
    final inventoryVm = InventoryViewModel(db);
    await inventoryVm.refresh();

    await inventoryVm.addConsumableToInventory(
      name: 'Boquilla 0.4 mm',
      quantity: 2,
      cost: 24.50,
      link: 'https://consumables.example.com/nozzle',
      notes: 'Pedido recibido',
    );
    await inventoryVm.addConsumableToInventory(
      name: 'Boquilla 0.4 mm',
      quantity: 1,
      cost: 12.25,
    );

    final item = inventoryVm.inventoryItems.singleWhere(
      (item) =>
          item.material == 'Consumible' && item.color == 'Boquilla 0.4 mm',
    );
    expect(item.stockActual, 3);
    expect(item.stockInicial, 3);
    expect(item.price, 36.75);
    inventoryVm.dispose();
  });

  testWidgets('Editing a consumable keeps a valid finish dropdown',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    final inventoryVm = InventoryViewModel(AppDatabase());
    await inventoryVm.refresh();
    final consumable = InventoryItem(
      id: 'test-consumable',
      material: 'Consumible',
      color: 'Boquilla de acero',
      stockActual: 4,
      stockInicial: 5,
      finish: 'Insumo',
    );

    await tester.pumpWidget(
      MaterialApp(
        home: AddProductScreen(
          vm: inventoryVm,
          itemToEdit: consumable,
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 500));

    expect(tester.takeException(), isNull);
    expect(
      find.text('Insumo'),
      findsWidgets,
    );
    inventoryVm.dispose();
  });

  testWidgets('Material orders include temporary examples and keep real orders',
      (tester) async {
    SharedPreferences.setMockInitialValues({
      'pedido_materiales_widget_v1': jsonEncode({
        'orders': [
          {
            'id': 'old-demo-order-after-edit',
            'batchId': 'demo-order-old-batch',
            'createdAt': DateTime(2026, 1, 1).toIso8601String(),
            'link': 'https://example.com/old',
            'material': 'PLA',
            'color': 'Blanco',
            'urgency': 'Verde',
            'urgencyType': 'Demo anterior',
            'urgencyDetails': 'DEMO anterior',
            'consumables': [],
            'consumableRequests': [],
            'spoolGrams': 1000,
            'usedGrams': null,
            'cost': 1,
            'isConsumableOnly': false,
          },
          {
            'id': 'real-order-1',
            'batchId': 'real-batch-1',
            'createdAt': DateTime(2026, 1, 2).toIso8601String(),
            'link': 'https://example.com/real',
            'material': 'ABS',
            'color': 'Negro',
            'urgency': 'Amarillo',
            'urgencyType': 'Compra programada',
            'urgencyDetails': 'Pedido real',
            'consumables': [],
            'consumableRequests': [],
            'spoolGrams': 750,
            'usedGrams': null,
            'cost': 2,
            'isConsumableOnly': false,
          },
        ],
      }),
    });
    tester.view.physicalSize = const Size(1600, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final inventoryVm = InventoryViewModel(AppDatabase());
    addTearDown(inventoryVm.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: MaterialOrderScreen(
          inventoryVm: inventoryVm,
          onToggleMenu: () {},
          onHoverMenu: () {},
          isPinned: true,
          loadTemporaryDemoOrders: true,
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 500));

    expect(find.text('3 pedidos (7 ítems)'), findsOneWidget);
    expect(find.text('Pedido real'), findsOneWidget);
  });
}

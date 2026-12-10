import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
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

  tearDown(() {
    AppDatabase.resetForTesting();
  });

  testWidgets(
    'PrintFormScreen lists only filament spools and excludes consumables',
    (tester) async {
      tester.view.physicalSize = const Size(1400, 1000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final db = AppDatabase();
      await db.insertItem(InventoryItem(
        id: 'spool-pla-blanco',
        material: 'PLA',
        color: 'Blanco',
        colorHex: '#FFFFFF',
        brand: 'eSun',
        stockActual: 720,
        stockInicial: 1000,
        enUso: true,
      ));
      await db.insertItem(InventoryItem(
        id: 'consumable-nozzle',
        material: 'Consumible',
        color: 'Boquilla de acero 0.4 mm',
        colorHex: '#64748B',
        brand: 'Genérica',
        finish: 'Insumo',
        stockActual: 4,
        stockInicial: 10,
        stockUnit: 'pzas',
        enUso: true,
      ));

      final printVm = PrintViewModel(db);
      final inventoryVm = InventoryViewModel(db);
      addTearDown(printVm.dispose);
      addTearDown(inventoryVm.dispose);
      await printVm.refresh();
      await inventoryVm.refresh();

      expect(
        inventoryVm.findMatchingItem(
          'Consumible',
          colorName: 'Boquilla de acero 0.4 mm',
        ),
        isNull,
      );
      expect(
        inventoryVm.findMatchingItem(
          'Consumible',
          preferredItemId: 'consumable-nozzle',
        ),
        isNull,
      );
      expect(
        inventoryVm.findMatchingItem('PLA', colorName: 'Blanco')?.id,
        'spool-pla-blanco',
      );

      await tester.pumpWidget(
        MaterialApp(
          home: PrintFormScreen(vm: printVm, inventoryVm: inventoryVm),
        ),
      );
      await tester.pumpAndSettle();

      final dropdownFinder = find.byKey(const ValueKey('spool_picker_0_null'));
      await tester.scrollUntilVisible(
        dropdownFinder,
        300,
        scrollable: find.byType(Scrollable).first,
      );
      expect(dropdownFinder, findsOneWidget);
      await tester.ensureVisible(dropdownFinder);
      await tester.pumpAndSettle();
      await tester.tap(dropdownFinder);
      await tester.pumpAndSettle();

      expect(find.textContaining('PLA Blanco (eSun)'), findsWidgets);
      expect(find.textContaining('Boquilla de acero 0.4 mm'), findsNothing);
      expect(find.textContaining('Consumible'), findsNothing);
    },
  );
}

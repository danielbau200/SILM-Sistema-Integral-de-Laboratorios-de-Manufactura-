import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:silm/controllers.dart';
import 'package:silm/database.dart';
import 'package:silm/models.dart';
import 'package:silm/screens.dart';
import 'package:silm/theme.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('External filament comments persist and it can be retired',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(1600, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final previousDarkMode = isVoxelDarkMode;
    addTearDown(() => setVoxelDarkMode(previousDarkMode));
    setVoxelDarkMode(true);

    final db = AppDatabase();
    final vm = InventoryViewModel(db);
    addTearDown(vm.dispose);
    await tester.pumpWidget(
      MaterialApp(
        theme: voxelTheme(),
        home: InventoryScreen(vm: vm, isPinned: true),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('new_material_button')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('new_spool_option')));
    await tester.pumpAndSettle();
    expect(find.text('El filamento pertenece a una persona externa.'),
        findsNothing);
    await tester.tap(find.byKey(const ValueKey('inventory_external_switch')));
    final formScrollable = find
        .descendant(
          of: find.byType(ListView),
          matching: find.byType(Scrollable),
        )
        .first;
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('inventory_external_owner_field')),
      200,
      scrollable: formScrollable,
    );
    await tester.enterText(
      find.byKey(const ValueKey('inventory_external_owner_field')),
      'Ana López',
    );
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('inventory_comments_field')),
      200,
      scrollable: formScrollable,
    );
    await tester.enterText(
      find.byKey(const ValueKey('inventory_comments_field')),
      'Prestado por el equipo de robótica.',
    );
    await tester.scrollUntilVisible(
      find.text('GUARDAR CARRETE EN INVENTARIO'),
      200,
      scrollable: formScrollable,
    );
    await tester.tap(find.text('GUARDAR CARRETE EN INVENTARIO'));
    await tester.pumpAndSettle();

    final savedItem = (await db.inventory()).single;
    expect(savedItem.isExternal, isTrue);
    expect(savedItem.externalOwner, 'Ana López');
    expect(savedItem.notes, 'Prestado por el equipo de robótica.');
    expect(InventoryItem.fromMap(savedItem.toMap()).externalOwner, 'Ana López');
    final legacyMap = savedItem.toMap()..remove('externalOwner');
    expect(InventoryItem.fromMap(legacyMap).externalOwner, isEmpty);
    expect(find.text('EXTERNO'), findsOneWidget);

    final spoolRing = find.byKey(
      ValueKey('inventory_spool_color_ring_${savedItem.id}'),
    );
    expect(spoolRing, findsOneWidget);

    Color ringBorderColor() =>
        ((tester.widget<Container>(spoolRing).decoration! as BoxDecoration)
                .border! as Border)
            .top
            .color;

    expect(ringBorderColor(), Colors.white.withValues(alpha: 0.9));

    setVoxelDarkMode(false);
    await tester.pumpWidget(
      MaterialApp(
        theme: voxelTheme(),
        home: InventoryScreen(vm: vm, isPinned: true),
      ),
    );
    await tester.pumpAndSettle();
    expect(ringBorderColor(), Colors.black.withValues(alpha: 0.45));

    await tester.tap(find.byTooltip('Opciones de carrete'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Retirar del inventario'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ElevatedButton, 'Retirar'));
    await tester.pumpAndSettle();

    expect(vm.inventoryItems, isEmpty);
    expect(await db.inventory(), isEmpty);
    final archivedItem = (await db.inventory(includeRetired: true)).single;
    expect(archivedItem.isExternal, isTrue);
    expect(archivedItem.isRetired, isTrue);
    expect(archivedItem.externalOwner, 'Ana López');
    expect(archivedItem.notes, 'Prestado por el equipo de robótica.');
  });
}

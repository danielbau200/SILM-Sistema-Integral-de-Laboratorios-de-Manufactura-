import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:silm/controllers.dart';
import 'package:silm/database.dart';
import 'package:silm/models.dart';
import 'package:silm/screens.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('Inventory filters consumables and saves them from its template',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(1920, 1080);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final vm = InventoryViewModel(AppDatabase());
    addTearDown(vm.dispose);
    await vm.refresh();
    await vm.addItem(
      InventoryItem(
        id: 'template-test-filament',
        material: 'PLA',
        color: 'Negro',
        stockActual: 95,
        stockInicial: 1000,
      ),
    );
    await vm.addConsumableToInventory(
      name: 'Boquilla de prueba',
      quantity: 2,
      cost: 40,
      unit: 'piezas',
    );

    await tester.pumpWidget(
      MaterialApp(home: InventoryScreen(vm: vm, isPinned: true)),
    );
    await tester.pump(const Duration(milliseconds: 300));

    final filament =
        vm.inventoryItems.singleWhere((item) => !item.isConsumable);
    final filamentProgress = find.byKey(
      ValueKey('inventory_filament_progress_${filament.id}'),
    );
    expect(filamentProgress, findsOneWidget);
    final filamentFill = tester.widget<Container>(
      find.descendant(
        of: filamentProgress,
        matching: find.byType(Container),
      ),
    );
    final filamentDecoration = filamentFill.decoration! as BoxDecoration;
    expect(filamentDecoration.color, const Color(0xFF888887));
    expect(filamentDecoration.border, isNotNull);
    final filamentCard = tester.widget<AnimatedContainer>(
      find
          .ancestor(
            of: filamentProgress,
            matching: find.byType(AnimatedContainer),
          )
          .first,
    );
    final consumableForCard =
        vm.inventoryItems.singleWhere((item) => item.isConsumable);
    final consumableCardLogo = find.byKey(
      ValueKey('inventory_consumable_logo_${consumableForCard.id}'),
    );
    final consumableCard = tester.widget<AnimatedContainer>(
      find
          .ancestor(
            of: consumableCardLogo,
            matching: find.byType(AnimatedContainer),
          )
          .first,
    );
    expect(
      (filamentCard.decoration! as BoxDecoration).border,
      (consumableCard.decoration! as BoxDecoration).border,
    );

    final consumable =
        vm.inventoryItems.singleWhere((item) => item.isConsumable);
    expect(
      find.byKey(ValueKey('inventory_filament_progress_${consumable.id}')),
      findsNothing,
    );

    expect(find.byKey(const ValueKey('inventory_consumables_filter')),
        findsNothing);

    await tester.tap(find.byKey(const ValueKey('inventory_material_filter')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Carretes').last);
    await tester.pumpAndSettle();
    expect(
      find.byWidgetPredicate(
        (widget) =>
            widget is RichText && widget.text.toPlainText().contains('PLA'),
      ),
      findsOneWidget,
    );
    expect(
      find.byWidgetPredicate(
        (widget) =>
            widget is RichText &&
            widget.text.toPlainText().contains('Boquilla de prueba'),
      ),
      findsNothing,
    );

    await tester.tap(find.byKey(const ValueKey('inventory_material_filter')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Consumibles').last);
    await tester.pumpAndSettle();
    expect(
      find.byWidgetPredicate(
        (widget) =>
            widget is RichText &&
            widget.text.toPlainText().contains('Boquilla de prueba'),
      ),
      findsOneWidget,
    );
    expect(
      find.byWidgetPredicate(
        (widget) =>
            widget is RichText && widget.text.toPlainText().contains('PLA'),
      ),
      findsNothing,
    );
    final consumableItem = vm.inventoryItems.singleWhere(
      (item) => item.color == 'Boquilla de prueba',
    );
    final consumableLogo = find.byKey(
      ValueKey('inventory_consumable_logo_${consumableItem.id}'),
    );
    expect(consumableLogo, findsOneWidget);
    final logoImage =
        find.descendant(of: consumableLogo, matching: find.byType(Image));
    expect(logoImage, findsOneWidget);
    expect(tester.getSize(logoImage).height, greaterThan(30));
    await tester.tap(find.byTooltip('Tabla Técnica'));
    await tester.pumpAndSettle();
    expect(consumableLogo, findsOneWidget);

    expect(
        find.byKey(const ValueKey('inventory_status_filter')), findsOneWidget);
    for (final label in [
      'Todos',
      'En uso',
      'Sellado',
      'Bajo stock',
      'Agotados'
    ]) {
      expect(find.byTooltip(label), findsOneWidget);
    }
    await tester.tap(find.byKey(const ValueKey('inventory_status_bajo_stock')));
    await tester.pump();
    expect(find.text('No se encontraron consumibles con estos filtros'),
        findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('inventory_status_todos')));
    await tester.pump();
    expect(consumableLogo, findsOneWidget);

    expect(find.byKey(const ValueKey('new_consumable_button')), findsNothing);
    expect(find.byKey(const ValueKey('new_spool_button')), findsNothing);
    final newMaterialButton = find.byKey(const ValueKey('new_material_button'));
    expect(newMaterialButton, findsOneWidget);
    await tester.tap(newMaterialButton);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('new_consumable_option')));
    await tester.pumpAndSettle();
    expect(find.byType(ConsumableTemplateScreen), findsOneWidget);
    expect(find.text('PLANTILLA DE CONSUMIBLE'), findsOneWidget);

    await tester.enterText(
      find.byKey(const ValueKey('consumable_template_name')),
      'Pegamento para cama',
    );
    await tester.enterText(
      find.byKey(const ValueKey('consumable_template_quantity')),
      '3',
    );
    expect(
        find.byKey(const ValueKey('consumable_template_brand')), findsNothing);
    expect(
        find.byKey(const ValueKey('consumable_template_cost')), findsNothing);
    await tester.tap(find.byKey(const ValueKey('consumable_template_unit')));
    await tester.pump();
    await tester.tap(find.text('frascos').last);
    await tester.pump(const Duration(milliseconds: 100));
    await tester.tap(find.byKey(const ValueKey('save_consumable_template')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    final savedConsumable = vm.inventoryItems.singleWhere(
      (item) => item.color == 'Pegamento para cama',
    );
    expect(savedConsumable.isConsumable, isTrue);
    expect(savedConsumable.stockActual, 3);
    expect(savedConsumable.stockUnit, 'frascos');
    expect(savedConsumable.brand, 'Genérica');
    expect(savedConsumable.price, 0);

    await tester.tap(
      find.byKey(ValueKey('inventory_item_menu_${savedConsumable.id}')),
    );
    await tester.pumpAndSettle();
    expect(find.text('Ajustar peso / Báscula'), findsNothing);
    expect(find.text('Eliminar consumible'), findsOneWidget);
    expect(find.text('Editar consumible'), findsOneWidget);
    await tester.tap(find.text('Editar consumible'));
    await tester.pumpAndSettle();
    expect(find.text('EDITAR CONSUMIBLE'), findsOneWidget);
    await tester.enterText(
      find.byKey(const ValueKey('consumable_template_name')),
      'Pegamento para cama actualizado',
    );
    await tester.enterText(
      find.byKey(const ValueKey('consumable_template_quantity')),
      '2',
    );
    await tester.tap(find.byKey(const ValueKey('save_consumable_template')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    final editedConsumable = vm.inventoryItems.singleWhere(
      (item) => item.id == savedConsumable.id,
    );
    expect(editedConsumable.color, 'Pegamento para cama actualizado');
    expect(editedConsumable.stockActual, 2);
    expect(editedConsumable.stockInicial, 3);
    expect(editedConsumable.stockUnit, 'frascos');
  });

  testWidgets('Consumable order selector offers a nozzle', (tester) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(1600, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final vm = InventoryViewModel(AppDatabase());
    addTearDown(vm.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: MaterialOrderScreen(
          inventoryVm: vm,
          onToggleMenu: () {},
          onHoverMenu: () {},
          isPinned: true,
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('consumable_order_logo_image')),
      findsNothing,
    );
    await tester.tap(find.text('Nuevo pedido'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Solo consumibles'));
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('consumable_order_logo_image')),
      findsOneWidget,
    );
    await tester.tap(find.text('Filamento'));
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('consumable_order_logo_image')),
      findsNothing,
    );
    await tester.tap(find.text('Solo consumibles'));
    await tester.pumpAndSettle();

    final nozzleDropdown = find.byWidgetPredicate(
      (widget) =>
          widget is DropdownButtonFormField<String> &&
          widget.key is ValueKey &&
          (widget.key! as ValueKey)
              .value
              .toString()
              .startsWith('consumable_dropdown_'),
    );
    await tester.ensureVisible(nozzleDropdown.first);
    await tester.tap(nozzleDropdown.first);
    await tester.pumpAndSettle();
    expect(find.text('Boquilla de acero 0.4 mm'), findsOneWidget);
  });
}

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:silm/controllers.dart';
import 'package:silm/database.dart';
import 'package:silm/models.dart';
import 'package:silm/screens.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('Inventory can switch to the institutional document view',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(1600, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final db = AppDatabase();
    await db.insertItem(InventoryItem(
      id: 'institutional-document-view-test',
      material: 'PLA',
      color: 'Blanco',
      stockActual: 1000,
      stockInicial: 1000,
    ));
    final vm = InventoryViewModel(db);
    addTearDown(vm.dispose);
    await vm.refresh();

    await tester.pumpWidget(
      MaterialApp(home: InventoryScreen(vm: vm, isPinned: true)),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Formato institucional'));
    await tester.pumpAndSettle();

    expect(find.text('Formato institucional'), findsOneWidget);
    expect(find.textContaining('se genera con los datos actuales'),
        findsOneWidget);
  });
}

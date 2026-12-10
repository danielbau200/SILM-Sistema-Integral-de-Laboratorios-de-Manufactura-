import 'dart:convert';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:silm/controllers.dart';
import 'package:silm/database.dart';
import 'package:silm/main.dart' as silm_app;
import 'package:silm/production_analytics_widgets.dart';
import 'package:silm/theme.dart';
import 'package:silm/models.dart';
import 'package:silm/screens.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  SharedPreferences.setMockInitialValues({});

  testWidgets('La inicialización local termina antes de mostrar el acceso',
      (WidgetTester tester) async {
    AppDatabase.resetForTesting();
    SharedPreferences.setMockInitialValues({});
    addTearDown(() {
      AppDatabase.resetForTesting();
      SharedPreferences.setMockInitialValues({});
    });

    await silm_app.main();
    await tester.pumpAndSettle();

    expect(find.text('ACCEDER AL TALLER'), findsOneWidget);
    expect(tester.takeException(), isNull);
    final inventory = await AppDatabase().inventory();
    expect(
      inventory.any((item) => item.id == 'demo-consumable-nozzle'),
      isTrue,
    );
  });

  test('Las cuentas institucionales de administrador inician sesion', () {
    final auth = AuthViewModel();
    expect(auth.login('admin', 'admin123'), isTrue);
    expect(auth.login('admin@silm.com', 'admin123'), isTrue);
    expect(auth.login('admin@voxel.com', 'admin123'), isTrue);
  });

  testWidgets('El administrador muestra un nombre generico al iniciar sesion',
      (WidgetTester tester) async {
    await tester.pumpWidget(const silm_app.VoxelcostApp());
    final fields = find.byType(TextField);
    await tester.enterText(fields.at(0), 'admin');
    await tester.enterText(fields.at(1), 'admin123');
    await tester.tap(find.text('ACCEDER AL TALLER'));
    await tester.pumpAndSettle();
    expect(find.text('Hola, Administrador'), findsOneWidget);
  });

  testWidgets('Verifica el conmutador y el modo oscuro global',
      (WidgetTester tester) async {
    await tester.pumpWidget(const silm_app.SILMApp());

    expect(find.text('SILM'), findsOneWidget);
    expect(find.text('ACCEDER AL TALLER'), findsOneWidget);

    final textFields = find.byType(TextField);
    expect(textFields, findsNWidgets(2));
    await tester.enterText(textFields.at(0), 'admin');
    await tester.enterText(textFields.at(1), 'admin123');
    await tester.tap(find.text('ACCEDER AL TALLER'));
    await tester.pumpAndSettle();

    expect(find.text('Hola, Administrador'), findsOneWidget);
    await tester.tap(find.byType(SidebarToggleIcon).first);
    await tester.pumpAndSettle();

    expect(
      find.text('MÓDULOS DE GESTIÓN'),
      findsOneWidget,
    );
    await tester.tap(find.text('Administrador'));
    await tester.pumpAndSettle();
    expect(find.text('Cambiar a Modo Oscuro'), findsOneWidget);

    await tester.tap(find.text('Cambiar a Modo Oscuro'));
    await tester.pumpAndSettle();
    expect(bgBase, const Color(0xFF0C0D0E));
    expect(surfaceCard, const Color(0xFF141416));
    expect(textPrimary, const Color(0xFFF4F4F5));
    expect(voxelTheme().brightness, Brightness.dark);
    expect(isVoxelDarkMode, isTrue);

    await tester.tap(find.text('Registro de Impresiones'));
    await tester.pumpAndSettle();
    expect(find.text('Historial Técnico'), findsOneWidget);
    expect(
      tester.widget<Scaffold>(find.byType(Scaffold).last).backgroundColor,
      const Color(0xFF0C0D0E),
    );
    await tester.tap(find.byType(SidebarToggleIcon).first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Administrador'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cambiar a Modo Claro'));
    await tester.pumpAndSettle();
    expect(bgBase, const Color(0xFFF6F8FA));
  });

  testWidgets('Verifica tokens de color y tema industrial',
      (WidgetTester tester) async {
    final theme = voxelTheme();
    expect(theme.scaffoldBackgroundColor, bgBase);
    expect(theme.colorScheme.primary, accentPetrol);
    expect(theme.colorScheme.secondary, accentAmber);
    expect(theme.colorScheme.surface, surfaceCard);
  });

  testWidgets('Los puntos de filamento tienen contorno contrastante',
      (WidgetTester tester) async {
    final previousDarkMode = isVoxelDarkMode;
    addTearDown(() => setVoxelDarkMode(previousDarkMode));
    setVoxelDarkMode(true);

    Widget buildWarehouse() => MaterialApp(
          theme: voxelTheme(),
          home: Scaffold(
            body: SingleChildScrollView(
              child: DetalleAlmacen(
                statusText: 'Óptimo',
                statusVariant: 0,
                estimatedAutonomyWeeks: 4,
                availableKg: 1,
                activeSpoolsCount: 1,
                spools: const [
                  (
                    name: 'ABS Negro',
                    color: Color(0xFF111111),
                    isConsumable: false,
                    remainingGrams: 180,
                    percentage: 0.24,
                  ),
                  (
                    name: 'Consumible Boquilla de acero 0.4 mm',
                    color: Color(0xFF888887),
                    isConsumable: true,
                    remainingGrams: 4,
                    percentage: 0.67,
                  ),
                ],
                showAll: false,
                onToggleShowAll: () {},
              ),
            ),
          ),
        );

    BoxDecoration dotDecoration() => tester
        .widget<Container>(
          find.byKey(const ValueKey('analytics_spool_color_dot_0')),
        )
        .decoration! as BoxDecoration;

    await tester.pumpWidget(buildWarehouse());
    expect(
      (dotDecoration().border! as Border).top.color,
      Colors.white.withValues(alpha: 0.9),
    );
    expect(
      ((tester
                  .widget<Container>(
                    find.byKey(const ValueKey('analytics_spool_color_dot_0')),
                  )
                  .child! as Container)
              .decoration! as BoxDecoration)
          .color,
      const Color(0xFF111111),
    );
    final consumableIcon = tester.widget<Icon>(
      find.descendant(
        of: find.byKey(const ValueKey('analytics_consumable_icon_1')),
        matching: find.byType(Icon),
      ),
    );
    expect(consumableIcon.icon, Icons.hardware_rounded);

    setVoxelDarkMode(false);
    await tester.pumpWidget(buildWarehouse());
    expect(
      (dotDecoration().border! as Border).top.color,
      Colors.black.withValues(alpha: 0.35),
    );
  });

  testWidgets('La gráfica de comunidad identifica cada proporción',
      (WidgetTester tester) async {
    final previousDarkMode = isVoxelDarkMode;
    addTearDown(() => setVoxelDarkMode(previousDarkMode));
    setVoxelDarkMode(true);
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        theme: voxelTheme(),
        home: const Scaffold(
          body: SingleChildScrollView(
            padding: EdgeInsets.all(24),
            child: DetalleComunidad(
              totalUsers: 5,
              studentsCount: 2,
              facultyCount: 2,
              othersCount: 1,
            ),
          ),
        ),
      ),
    );

    expect(find.text('Distribución por tipo'), findsOneWidget);
    expect(find.text('40%'), findsNWidgets(2));
    expect(find.text('20%'), findsOneWidget);
    expect(find.text('2 usuarios'), findsNWidgets(2));
    expect(find.text('1 usuario'), findsOneWidget);
    final studentBar = tester.widget<BarraProgreso>(
      find.byKey(const ValueKey('community_bar_students')),
    );
    expect(studentBar.percentage, 0.4);
    expect(studentBar.fillColor, AnalyticsPalette.accent);
    final facultyBar = tester.widget<BarraProgreso>(
      find.byKey(const ValueKey('community_bar_faculty')),
    );
    expect(facultyBar.percentage, 0.4);
    expect(facultyBar.fillColor, const Color(0xFF10B981));
    final otherBar = tester.widget<BarraProgreso>(
      find.byKey(const ValueKey('community_bar_others')),
    );
    expect(otherBar.percentage, 0.2);
    expect(otherBar.fillColor, const Color(0xFFF59E0B));
  });

  testWidgets('La lista de proyectos no muestra numeración ordinal',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: voxelTheme(),
        home: Scaffold(
          body: SingleChildScrollView(
            child: DetalleProyectos(
              projects: const [
                (
                  name: 'Engrane helicoidal',
                  pieces: 3,
                  tandas: 1,
                  grams: 114,
                  percentage: 0.4,
                ),
                (
                  name: 'Carcasa para sensor',
                  pieces: 2,
                  tandas: 1,
                  grams: 108,
                  percentage: 0.3,
                ),
              ],
              onSelectProject: (_) {},
            ),
          ),
        ),
      ),
    );

    expect(find.text('Engrane helicoidal'), findsOneWidget);
    expect(find.text('Carcasa para sensor'), findsOneWidget);
    expect(find.text('01'), findsNothing);
    expect(find.text('02'), findsNothing);
  });

  testWidgets('La composición muestra colores en las barras y la leyenda',
      (WidgetTester tester) async {
    final previousDarkMode = isVoxelDarkMode;
    addTearDown(() => setVoxelDarkMode(previousDarkMode));
    setVoxelDarkMode(true);
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    const blue = Color(0xFF3B82F6);
    const black = Color(0xFF111111);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: DetalleComposicion(
            tabIndex: 0,
            onTabChanged: (_) {},
            slices: const [
              (label: 'PLA', grams: 75, color: blue, percentage: 0.75),
              (label: 'Negro', grams: 25, color: black, percentage: 0.25),
            ],
            totalGrams: 100,
            dominantLabel: 'PLA',
            dominantPercentage: 0.75,
          ),
        ),
      ),
    );

    final blueSwatch = tester.widget<Container>(
      find.byKey(const ValueKey('composition_color_dot_0')),
    );
    expect(
      (blueSwatch.decoration! as BoxDecoration).color,
      blue,
    );
    expect(
      tester
          .getSize(find.byKey(const ValueKey('composition_color_dot_0')))
          .width,
      18,
    );
    expect(
      ((blueSwatch.decoration! as BoxDecoration).border! as Border).top.width,
      2,
    );
    expect(
      ((tester
                  .widget<Container>(
                    find.byKey(const ValueKey('composition_color_dot_1')),
                  )
                  .decoration! as BoxDecoration)
              .border! as Border)
          .top
          .color,
      AnalyticsPalette.distributionOutline,
    );
    final blueBar = tester.widget<BarraProgreso>(
      find.byKey(const ValueKey('composition_bar_0')),
    );
    expect(blueBar.fillColor, blue);
    expect(blueBar.height, 14);
    expect(
      tester.getSize(find.byKey(const ValueKey('composition_bar_0'))).height,
      14,
    );
    expect(blueBar.borderColor, AnalyticsPalette.distributionOutline);
    expect(blueBar.borderWidth, 1);
    expect(
      tester
          .widget<BarraProgreso>(
            find.byKey(const ValueKey('composition_bar_1')),
          )
          .fillColor,
      black,
    );
  });

  testWidgets('El resumen organiza los indicadores en tarjetas equilibradas',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1328, 768);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        theme: voxelTheme(),
        home: Scaffold(
          body: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: DetalleResumen(
              periodDescription: 'Lo esencial de agosto - diciembre 2026',
              totalInversion: 1675,
              totalKg: 0.48,
              totalTandas: 5,
              totalPiezas: 11,
              totalPedidos: 2,
              totalPedidoItems: 6,
              avgPiezasPorTanda: 2.2,
              peakMonth: 'DIC',
              peakInvestment: 1675,
              chartWidget: const SizedBox(height: 140),
              investmentTypeIndex: 2,
              onInvestmentTypeChanged: (_) {},
              investmentSublabel: 'Suma de pedidos del periodo',
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(KpiBloque), findsNWidgets(4));
    expect(tester.takeException(), isNull);

    tester.view.physicalSize = const Size(900, 768);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    tester.view.physicalSize = const Size(560, 768);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'El resumen muestra gráficas de consumo/impresoras reales y búsqueda Spotlight funcional',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final printVm = PrintViewModel(AppDatabase());
    final inventoryVm = InventoryViewModel(AppDatabase());
    addTearDown(printVm.dispose);
    addTearDown(inventoryVm.dispose);

    await tester.pumpWidget(
      MaterialApp(
        theme: voxelTheme(),
        home: AnalyticsScreen(
          vm: printVm,
          inventoryVm: inventoryVm,
        ),
      ),
    );
    await tester.pumpAndSettle();

    final now = DateTime.now().millisecondsSinceEpoch;
    printVm.allRecords = [
      PrintRecord(
        id: 1,
        date: now,
        pieceType: 'Engrane Helicoidal',
        figureCategory: 'Prototipo',
        materials: [MaterialData(type: 'PLA', color: 0xFF111111, grams: 120)],
        cantidad: 2,
        printerName: 'Bambu A1 #1',
        requesterName: 'Carlos Méndez',
        requesterType: 'Estudiante',
        requesterId: '21120001',
      ),
    ];
    printVm.notifyListeners();
    await tester.pumpAndSettle();

    // Resumen muestra desglose real de consumo e impresoras
    expect(find.text('Distribución de consumo'), findsOneWidget);
    expect(find.text('Carga por impresora'), findsOneWidget);
    expect(find.text('Bambu A1 #1'), findsOneWidget);

    // Alternar gráfica de Evolución mensual en Resumen entre Inversión, Consumo y Piezas
    await tester.tap(find.byKey(const ValueKey('summary_chart_mode_1')));
    await tester.pumpAndSettle();
    expect(find.textContaining('240 g'), findsWidgets);

    await tester.tap(find.byKey(const ValueKey('summary_chart_mode_2')));
    await tester.pumpAndSettle();
    expect(find.textContaining('2 uds'), findsWidgets);

    // Buscar en Spotlight y navegar a Impresoras
    await tester.tap(find.text('Buscar ⌘F'));
    await tester.pumpAndSettle();
    expect(find.text('ACCIONES RÁPIDAS'), findsOneWidget);
    expect(find.text('Exportar este periodo'), findsNothing);

    await tester.tap(find.text('Consultar carga de impresoras'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('detalle_impresoras')), findsOneWidget);
  });

  testWidgets('El análisis de producción se adapta al ancho de pantalla',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1440, 720);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final printVm = PrintViewModel(AppDatabase());
    final inventoryVm = InventoryViewModel(AppDatabase());
    addTearDown(printVm.dispose);
    addTearDown(inventoryVm.dispose);

    await tester.pumpWidget(
      MaterialApp(
        theme: voxelTheme(),
        home: AnalyticsScreen(
          vm: printVm,
          inventoryVm: inventoryVm,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Análisis de Producción'), findsOneWidget);
    expect(find.text('Resumen del ciclo'), findsOneWidget);
    expect(find.text('MATERIAL CONSUMIDO'), findsOneWidget);
    expect(find.text('PIEZAS FABRICADAS'), findsOneWidget);
    expect(find.text('VALOR EN MATERIAL'), findsNothing);
    expect(find.text('CATEGORÍAS DE USO'), findsNothing);
    expect(find.text('IMPRESIONES CON MAYOR CONSUMO'), findsNothing);
    expect(find.text('MATERIALES Y COLORES'), findsNothing);
    expect(
      tester.widgetList<KpiBloque>(find.byType(KpiBloque)).every(
            (kpi) => kpi.compact,
          ),
      isTrue,
    );
    expect(
      tester.getSize(find.byKey(const ValueKey('detalle_resumen'))).width,
      greaterThan(800),
    );
    expect(
      tester.getTopRight(find.byKey(const ValueKey('detalle_resumen'))).dx,
      lessThanOrEqualTo(1440),
    );
    expect(tester.takeException(), isNull);

    tester.view.physicalSize = const Size(900, 1000);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('Evolución'), findsOneWidget);
    expect(find.byKey(const ValueKey('detalle_resumen')), findsNothing);

    tester.view.physicalSize = const Size(1440, 1000);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('detalle_resumen')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'Los datos de impresora quedan arriba de la pieza en todas las pantallas',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1440, 1100);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final printVm = PrintViewModel(AppDatabase());
    final inventoryVm = InventoryViewModel(AppDatabase());
    addTearDown(printVm.dispose);
    addTearDown(inventoryVm.dispose);

    await tester.pumpWidget(
      MaterialApp(
        theme: voxelTheme(),
        home: PrintFormScreen(vm: printVm, inventoryVm: inventoryVm),
      ),
    );
    await tester.pumpAndSettle();

    final printerPanel = find.byKey(const ValueKey('printer_info_panel'));
    expect(
        find.byKey(const ValueKey('printer_select_dropdown')), findsOneWidget);
    expect(tester.getTopLeft(printerPanel).dx, lessThan(100));
    expect(
      tester.getTopLeft(find.text('DATOS DE LA IMPRESORA')).dy,
      lessThan(
        tester.getTopLeft(find.text('INFORMACIÓN DE LA PIEZA')).dy,
      ),
    );
    await tester.scrollUntilVisible(
      find.text('MATERIALES UTILIZADOS'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    expect(
      tester.getTopLeft(find.text('INFORMACIÓN DE LA PIEZA')).dy,
      lessThan(
        tester.getTopLeft(find.text('MATERIALES UTILIZADOS')).dy,
      ),
    );
    expect(tester.takeException(), isNull);

    expect(
        find.byKey(const ValueKey('material_combination_card')), findsNothing);
    final combinationToggle =
        find.byKey(const ValueKey('material_combination_toggle'));

    final firstGrams = find.byKey(const ValueKey('material_grams_0'));
    await tester.ensureVisible(firstGrams);
    await tester.enterText(firstGrams, '12.5');
    await tester.pump();

    final addMaterialButton = find.text('AGREGAR OTRO MATERIAL');
    await tester.ensureVisible(addMaterialButton);
    await tester.tap(addMaterialButton);
    await tester.pumpAndSettle();
    final secondGrams = find.byKey(const ValueKey('material_grams_1'));
    await tester.ensureVisible(secondGrams);
    await tester.enterText(secondGrams, '7.5');
    await tester.pump();

    // Verificamos que no existe el campo de cantidad de piezas (eliminado por nuevo flujo)
    expect(find.byKey(const ValueKey('print_quantity_field')), findsNothing);

    // Verificamos el tope de 60 minutos en el tiempo de impresión
    final minutesField = find.byKey(const ValueKey('print_minutes_field'));
    await tester.ensureVisible(minutesField);
    await tester.enterText(minutesField, '75');
    await tester.pump();
    expect(find.text('60'), findsOneWidget);

    await tester.ensureVisible(combinationToggle);
    await tester.tap(combinationToggle);
    await tester.pumpAndSettle();
    expect(find.text('COMBINACIÓN DE MATERIAL Y COLORES'), findsOneWidget);
    expect(find.text('MATERIAL'), findsOneWidget);
    expect(find.text('COLOR'), findsOneWidget);
    expect(find.text('GRAMOS'), findsOneWidget);
    expect(find.text('12.5 g'), findsOneWidget);
    expect(find.text('7.5 g'), findsOneWidget);
    expect(find.text('20.0 g / pieza'), findsOneWidget);
    expect(find.text('1 impresión'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.tap(combinationToggle);
    await tester.pumpAndSettle();
    expect(
        find.byKey(const ValueKey('material_combination_card')), findsNothing);

    await tester.drag(find.byType(ListView).last, const Offset(0, 2000));
    await tester.pumpAndSettle();
    tester.view.physicalSize = const Size(800, 1100);
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(printerPanel).dx, lessThan(100));
    expect(tester.takeException(), isNull);
  });

  testWidgets('El formulario de bobinas omite costos y ocupa todo el ancho',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1200, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final vm = InventoryViewModel(AppDatabase())
      ..materialCatalog = [MaterialCatalogItem('PLA', false)];
    addTearDown(vm.dispose);

    await tester.pumpWidget(
      MaterialApp(
        theme: voxelTheme(),
        home: AddProductScreen(vm: vm),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('3. CAPACIDAD Y PESAJE'), findsOneWidget);
    expect(find.text('4. PARÁMETROS TÉCNICOS Y UBICACIÓN'), findsNothing);
    expect(find.text('5. PARÁMETROS TÉCNICOS Y UBICACIÓN'), findsNothing);
    expect(find.text('4. COSTOS Y PRECIOS'), findsNothing);
    expect(find.text('Precio de compra de la bobina'), findsNothing);
    expect(find.text('Costo unitario calculado:'), findsNothing);
    expect(tester.getSize(find.byType(ListView).last).width, 1200);

    final colorNameField = find.byWidgetPredicate(
      (widget) =>
          widget is TextField &&
          widget.decoration?.hintText == 'Ej: Rojo Carmesí, Gris Galáctico...',
    );
    await tester.ensureVisible(colorNameField);
    await tester.enterText(colorNameField, 'Oro');
    await tester.pump();
    final preview = tester.widget<KeyedSubtree>(
      find.byKey(const ValueKey('product_color_preview')),
    );
    final previewCircle = preview.child as Container;
    expect(
      (previewCircle.decoration! as BoxDecoration).color,
      const Color(0xFFD4AF37),
    );
  });

  testWidgets(
      'El pedido conserva el inventario y despliega el formulario nuevo',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(800, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    SharedPreferences.setMockInitialValues({});
    final vm = InventoryViewModel(AppDatabase());
    addTearDown(vm.dispose);
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(
          brightness: Brightness.dark,
          colorScheme: ColorScheme.fromSeed(
            seedColor: Colors.blue,
            brightness: Brightness.dark,
          ),
        ),
        home: MaterialOrderScreen(
          inventoryVm: vm,
          onToggleMenu: () {},
          onHoverMenu: () {},
          isPinned: false,
        ),
      ),
    );
    await tester.pumpAndSettle();

    vm.inventoryItems = [
      InventoryItem(
        material: 'PLA',
        color: 'Negro',
        stockInicial: 1000,
        stockActual: 150,
      ),
      InventoryItem(
        material: 'PETG',
        color: 'Azul',
        stockInicial: 1000,
        stockActual: 0,
      ),
      InventoryItem(
        material: 'ABS',
        color: 'Blanco',
        stockInicial: 1000,
        stockActual: 850,
      ),
    ];
    vm.notifyListeners();
    await tester.pumpAndSettle();

    expect(find.text('MATERIALES POR PEDIR'), findsNothing);
    expect(find.text('Lista de pedido'), findsNothing);
    expect(find.text('Aún no hay pedidos'), findsOneWidget);
    expect(find.text('PLA'), findsNothing);
    expect(find.text('PETG'), findsNothing);
    expect(find.text('ABS'), findsNothing);
    expect(find.text('Nuevo pedido'), findsOneWidget);
    expect(find.byType(SidebarToggleIcon), findsOneWidget);
    expect(find.text('Link de la página donde se encontró el material'),
        findsNothing);

    await tester.tap(find.text('Nuevo pedido'));
    await tester.pump();
    expect(find.text('Link de la página donde se encontró el material'),
        findsOneWidget);
    expect(find.text('Material'), findsOneWidget);
    expect(find.text('Color del filamento'), findsOneWidget);
    expect(
      tester.getTopLeft(find.text('Material').first).dy,
      tester.getTopLeft(find.text('Color del filamento').first).dy,
    );
    expect(
      tester.getTopLeft(find.text('Material').first).dy,
      tester.getTopLeft(find.text('Peso del carrete').first).dy,
    );

    final firstOrderLink = find.byWidgetPredicate(
      (widget) =>
          widget is TextField &&
          widget.key is ValueKey &&
          (widget.key! as ValueKey).value.toString().startsWith('order_link_'),
    );
    await tester.enterText(firstOrderLink, 'https://example.com/product');
    expect(find.text('Agregar otro pedido'), findsOneWidget);
    expect(find.text('Datos Combinados del Material'), findsOneWidget);
    expect(find.text('Pedido 1'), findsOneWidget);
    expect(find.byTooltip('Agregar otro pedido'), findsOneWidget);
    final orderLinks = find.byWidgetPredicate(
      (widget) =>
          widget is TextField &&
          widget.key is ValueKey &&
          (widget.key! as ValueKey).value.toString().startsWith('order_link_'),
    );
    final orderDraftId =
        (tester.widget<TextField>(orderLinks.first).key! as ValueKey)
            .value
            .toString()
            .replaceFirst('order_link_', '');
    final orderUrgencyDropdown = find.byKey(
      ValueKey('urgency_order_$orderDraftId'),
    );
    expect(tester.getSize(orderUrgencyDropdown).width, 400);
    final orderUrgencyDetails = find.byKey(
      ValueKey('order_urgency_details_$orderDraftId'),
    );
    final orderCost = find.byKey(ValueKey('order_cost_$orderDraftId'));
    expect(tester.getSize(orderUrgencyDetails).width, greaterThan(500));
    expect(
      tester
          .getSize(find.byKey(ValueKey('order_cost_container_$orderDraftId')))
          .width,
      220,
    );
    expect(
      tester.getTopLeft(orderCost).dy,
      greaterThan(tester.getBottomRight(orderUrgencyDetails).dy),
    );
    expect(orderLinks, findsOneWidget);
    expect(find.byTooltip('Abrir página web'), findsOneWidget);
    expect(
      tester.widget<TextField>(orderLinks.first).controller!.text,
      'https://example.com/product',
    );

    expect(
        find.byKey(const ValueKey('show_consumables_button')), findsOneWidget);
    expect(find.text('Consumibles'), findsNothing);
    final showConsumablesButton =
        find.byKey(const ValueKey('show_consumables_button'));
    final addOrderDraftButton = find.byKey(const ValueKey('add_order_draft_0'));
    expect(find.text('Agregar consumibles'), findsOneWidget);
    expect(tester.getSize(addOrderDraftButton).width, 220);
    expect(tester.getSize(showConsumablesButton).width, 220);
    expect(tester.getSize(addOrderDraftButton).height, 40);
    expect(tester.getSize(showConsumablesButton).height, 40);
    expect(
      tester.getTopLeft(showConsumablesButton).dy,
      closeTo(tester.getTopLeft(addOrderDraftButton).dy, 1),
    );
    expect(
      tester.getTopLeft(showConsumablesButton).dx -
          tester.getBottomRight(addOrderDraftButton).dx,
      closeTo(10, 1),
    );
    await tester.ensureVisible(showConsumablesButton);
    await tester.tap(showConsumablesButton);
    await tester.pumpAndSettle();
    expect(find.text('Agregar consumibles'), findsNothing);
    expect(find.text('Agregar otro consumible'), findsOneWidget);
    expect(
      find.ancestor(
        of: showConsumablesButton,
        matching: find.byKey(ValueKey('consumables_panel_$orderDraftId')),
      ),
      findsNothing,
    );
    expect(
        find.byKey(const ValueKey('hide_consumables_button')), findsOneWidget);
    expect(find.text('Agregar otro consumible'), findsOneWidget);
    expect(
      find.byKey(ValueKey('add_consumable_$orderDraftId')),
      findsNothing,
    );
    expect(find.text('Urgencia en el laboratorio'), findsNWidgets(4));
    expect(find.text('Detalle y Texto de Urgencia'), findsNWidgets(2));
    expect(find.text('Peso usado (opcional)'), findsNothing);
    expect(find.text('Consumible y peso'), findsNothing);
    final urgencySectionY = tester
        .getTopLeft(find.byKey(ValueKey('order_urgency_details_$orderDraftId')))
        .dy;
    final consumableSectionY =
        tester.getTopLeft(find.text('Consumibles').first).dy;
    expect(urgencySectionY, lessThan(consumableSectionY));

    final addConsumable = find.text('Agregar otro consumible').first;
    await tester.ensureVisible(addConsumable);
    await tester.pumpAndSettle();
    await tester.tap(addConsumable);
    await tester.pumpAndSettle();
    expect(find.text('Consumible 1'), findsOneWidget);
    expect(find.text('Consumible 2'), findsOneWidget);
    expect(find.byTooltip('Quitar consumible'), findsOneWidget);
    expect(find.text('Urgencia en el laboratorio'), findsNWidgets(6));
    expect(find.text('Detalle y Texto de Urgencia'), findsNWidgets(3));
    final consumableLinkLabel =
        find.text('Link de donde se encontró el consumible').first;
    final firstConsumableLabel = find.text('Consumible 1');
    final firstConsumableCard =
        find.byKey(ValueKey('consumable_card_${orderDraftId}_0'));
    final secondConsumableCard =
        find.byKey(ValueKey('consumable_card_${orderDraftId}_1'));
    expect(firstConsumableCard, findsOneWidget);
    expect(secondConsumableCard, findsOneWidget);
    expect(
      tester.getTopLeft(firstConsumableLabel).dy,
      lessThan(tester.getTopLeft(consumableLinkLabel).dy),
    );
    expect(
      tester.getTopLeft(firstConsumableCard).dy,
      lessThan(tester.getTopLeft(firstConsumableLabel).dy),
    );
    expect(
      tester.getTopLeft(firstConsumableCard).dy,
      lessThan(tester.getTopLeft(secondConsumableCard).dy),
    );
    final firstConsumableDropdown = find.byWidgetPredicate(
      (widget) =>
          widget is DropdownButtonFormField<String> &&
          widget.key is ValueKey &&
          (widget.key! as ValueKey)
              .value
              .toString()
              .startsWith('consumable_dropdown_') &&
          (widget.key! as ValueKey).value.toString().endsWith('_0'),
    );
    final firstConsumableQuantity = find.byKey(
      ValueKey('consumable_quantity_${orderDraftId}_0'),
    );
    expect(firstConsumableQuantity, findsOneWidget);
    expect(
      tester.getSize(firstConsumableDropdown).width,
      tester.getSize(firstConsumableQuantity).width,
    );
    expect(
      tester.getTopLeft(firstConsumableDropdown).dy,
      tester.getTopLeft(firstConsumableQuantity).dy,
    );
    final firstConsumableCost =
        find.byKey(ValueKey('consumable_cost_${orderDraftId}_0'));
    expect(firstConsumableCost, findsOneWidget);
    final firstConsumableUrgency = find.byWidgetPredicate(
      (widget) =>
          widget is DropdownButtonFormField<String> &&
          widget.key is ValueKey &&
          (widget.key! as ValueKey)
              .value
              .toString()
              .startsWith('urgency_consumable_') &&
          (widget.key! as ValueKey).value.toString().endsWith('_0'),
    );
    expect(
      tester.getSize(firstConsumableUrgency).width,
      tester.getSize(orderUrgencyDropdown).width,
    );
    final firstConsumableUrgencyDetails =
        find.byKey(const ValueKey('consumable_urgency_details_0'));
    expect(
      tester
          .getSize(
            find.byKey(
              ValueKey('consumable_cost_container_${orderDraftId}_0'),
            ),
          )
          .width,
      295,
    );
    expect(
      tester.getTopLeft(firstConsumableCost).dy,
      greaterThan(
        tester.getBottomRight(firstConsumableUrgencyDetails).dy,
      ),
    );
    expect(
      tester.getSize(firstConsumableUrgencyDetails).width,
      lessThan(tester.getSize(orderUrgencyDetails).width),
    );

    final secondConsumable = find.byWidgetPredicate((widget) {
      if (widget is! DropdownButtonFormField<String> ||
          widget.key is! ValueKey) {
        return false;
      }
      final key = (widget.key! as ValueKey).value.toString();
      return key.startsWith('consumable_dropdown_') && key.endsWith('_1');
    });
    await tester.ensureVisible(secondConsumable);
    await tester.tap(secondConsumable);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Otro (escribir)').last);
    await tester.pumpAndSettle();
    expect(find.text('Escribe el consumible'), findsOneWidget);
    final secondConsumableCost =
        find.byKey(const ValueKey('consumable_cost_0_1'));
    expect(secondConsumableCost, findsOneWidget);
    expect(
      tester
          .getSize(
            find.byKey(
              const ValueKey('consumable_cost_container_0_1'),
            ),
          )
          .width,
      295,
    );
    expect(
      tester.getTopLeft(secondConsumableCost).dy,
      greaterThan(
        tester
            .getBottomRight(
              find.byKey(const ValueKey('consumable_urgency_details_1')),
            )
            .dy,
      ),
    );
    expect(
      find.text('Link de donde se encontró el consumible'),
      findsNWidgets(2),
    );
    await tester.enterText(
      find.byKey(const ValueKey('consumable_link_0_1')),
      'consumables.example.com/nozzle',
    );
    await tester.enterText(
      find.byKey(const ValueKey('consumable_cost_0_1')),
      '24.50',
    );
    tester.testTextInput.hide();
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pumpAndSettle();

    final colorDropdown = find.byType(DropdownButtonFormField<String>).at(1);
    await tester.ensureVisible(colorDropdown);
    await tester.pumpAndSettle();
    await tester.tap(colorDropdown);
    await tester.pumpAndSettle();
    expect(find.text('Marrón Van Dyke'), findsOneWidget);
    expect(
      find.byKey(const ValueKey('filament_palette_swatch_marrón van dyke')),
      findsOneWidget,
    );
    await tester.tap(find.text('Marrón Van Dyke'));
    await tester.pump();
    expect(
        find.byKey(const ValueKey('selected_filament_swatch')), findsOneWidget);

    await tester.ensureVisible(colorDropdown);
    await tester.pumpAndSettle();
    await tester.tap(colorDropdown);
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Oro'),
      180,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.tap(find.text('Oro'));
    await tester.pump();
    final goldSwatch = tester.widget<Container>(
      find.byKey(const ValueKey('selected_filament_swatch')),
    );
    expect(
      (goldSwatch.decoration! as BoxDecoration).color,
      const Color(0xFFD4AF37),
    );

    await tester.ensureVisible(colorDropdown);
    await tester.pumpAndSettle();
    await tester.tap(colorDropdown);
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Silver'),
      180,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.tap(find.text('Silver'));
    await tester.pump();
    final silverSwatch = tester.widget<Container>(
      find.byKey(const ValueKey('selected_filament_swatch')),
    );
    expect(
      (silverSwatch.decoration! as BoxDecoration).color,
      const Color(0xFFC0C0C0),
    );

    await tester.ensureVisible(colorDropdown);
    await tester.pumpAndSettle();
    await tester.tap(colorDropdown);
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Agregar otro color'),
      180,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.tap(find.text('Agregar otro color'));
    await tester.pump();
    final customColorField = find.byWidgetPredicate(
      (widget) =>
          widget is TextField &&
          widget.decoration?.hintText == 'Ej. Azul marino o #123ABC',
    );
    await tester.ensureVisible(customColorField);
    await tester.enterText(customColorField, 'oro');
    await tester.pump();
    final namedColorPreview = tester.widget<Container>(
      find.byKey(const ValueKey('filament_preview_swatch')),
    );
    expect(
      (namedColorPreview.decoration! as BoxDecoration).color,
      const Color(0xFFD4AF37),
    );
    await tester.enterText(customColorField, '#123ABC');
    await tester.pump();
    final liveColorPreview = tester.widget<Container>(
      find.byKey(const ValueKey('filament_preview_swatch')),
    );
    expect(
      (liveColorPreview.decoration! as BoxDecoration).color,
      const Color(0xFF123ABC),
    );
    await tester.ensureVisible(colorDropdown);
    await tester.pumpAndSettle();
    await tester.tap(colorDropdown);
    await tester.pumpAndSettle();
    expect(find.text('#123ABC'), findsNWidgets(3));
    await tester.tap(find.text('#123ABC').last);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(
      find.byKey(const ValueKey('selected_filament_swatch')),
      findsOneWidget,
    );

    final urgencyDropdown = find
        .byWidgetPredicate(
          (widget) =>
              widget is DropdownButtonFormField<String> &&
              widget.key is ValueKey &&
              (widget.key! as ValueKey)
                  .value
                  .toString()
                  .startsWith('urgency_order_'),
        )
        .first;
    await tester.ensureVisible(urgencyDropdown);
    await tester.pumpAndSettle();
    await tester.tap(urgencyDropdown);
    await tester.pumpAndSettle();
    expect(
      tester.widget<Text>(find.text('Rojo').last).style?.color,
      Theme.of(tester.element(urgencyDropdown)).colorScheme.onSurface,
    );
    await tester.tap(find.text('Rojo').last);
    await tester.pump();
    expect(find.text('Detalle y Texto de Urgencia'), findsNWidgets(3));
    expect(
      tester
          .widget<DropdownButtonFormField<String>>(urgencyDropdown)
          .decoration
          .fillColor,
      const Color(0xFFDC2626),
    );

    await tester.tap(urgencyDropdown);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Amarillo').last);
    await tester.pump();
    expect(
      tester
          .widget<DropdownButtonFormField<String>>(urgencyDropdown)
          .decoration
          .fillColor,
      const Color(0xFFFACC15),
    );
    expect(
      tester
          .widget<Text>(
            find.descendant(
              of: urgencyDropdown,
              matching: find.text('Amarillo'),
            ),
          )
          .style
          ?.color,
      Colors.white,
    );

    await tester.tap(urgencyDropdown);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Verde').last);
    await tester.pump();
    expect(
      tester
          .widget<DropdownButtonFormField<String>>(urgencyDropdown)
          .decoration
          .fillColor,
      const Color(0xFF15803D),
    );
    final secondConsumableUrgency = find
        .byWidgetPredicate(
          (widget) =>
              widget is DropdownButtonFormField<String> &&
              widget.key is ValueKey &&
              (widget.key! as ValueKey)
                  .value
                  .toString()
                  .startsWith('urgency_consumable_'),
        )
        .last;
    await tester.ensureVisible(secondConsumableUrgency);
    await tester.pumpAndSettle();
    await tester.tap(secondConsumableUrgency);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Amarillo').last);
    await tester.pump();
    expect(find.text('Detalle y Texto de Urgencia'), findsNWidgets(3));

    final addAnotherOrder = find.byKey(const ValueKey('add_order_draft_0'));
    await tester.ensureVisible(addAnotherOrder);
    await tester.pumpAndSettle();
    await tester.tap(addAnotherOrder);
    await tester.pumpAndSettle();
    expect(find.text('Pedido 2'), findsOneWidget);
    expect(orderLinks, findsNWidgets(2));
    expect(find.byKey(const ValueKey('order_draft_template')), findsOneWidget);
    expect(find.text('Urgencia en el laboratorio'), findsNWidgets(8));
    expect(
      find.byWidgetPredicate(
        (widget) =>
            widget is DropdownButtonFormField<String> &&
            widget.key is ValueKey &&
            (widget.key! as ValueKey).value.toString().startsWith('urgency_'),
      ),
      findsNWidgets(4),
    );
    expect(find.text('Detalle y Texto de Urgencia'), findsNWidgets(4));

    final secondUrgencyDropdown = find
        .byWidgetPredicate(
          (widget) =>
              widget is DropdownButtonFormField<String> &&
              widget.key is ValueKey &&
              (widget.key! as ValueKey)
                  .value
                  .toString()
                  .startsWith('urgency_order_'),
        )
        .last;
    await tester.ensureVisible(secondUrgencyDropdown);
    await tester.pumpAndSettle();
    await tester.tap(secondUrgencyDropdown);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Amarillo').last);
    await tester.pump();
    expect(find.text('Detalle y Texto de Urgencia'), findsNWidgets(4));
    expect(
      tester
          .widget<DropdownButtonFormField<String>>(urgencyDropdown)
          .initialValue,
      'Verde',
    );
    expect(
      tester
          .widget<DropdownButtonFormField<String>>(secondConsumableUrgency)
          .initialValue,
      'Amarillo',
    );
    expect(find.text('Consumibles'), findsOneWidget);
    expect(find.text('Costo del material'), findsNothing);
    expect(find.byKey(ValueKey('order_cost_$orderDraftId')), findsOneWidget);
    expect(find.text('Agregar a la tabla'), findsNWidgets(2));
    expect(
      tester.widget<TextField>(orderLinks.first).controller!.text,
      'https://example.com/product',
    );

    final removeSecondOrder =
        find.byKey(const ValueKey('remove_order_draft_1'));
    expect(removeSecondOrder, findsOneWidget);
    expect(
      tester.widget<IconButton>(removeSecondOrder).tooltip,
      'Quitar pedido',
    );
    expect(
      tester.widget<IconButton>(removeSecondOrder).icon,
      isA<Icon>().having(
        (icon) => icon.icon,
        'icon',
        Icons.remove_circle_outline_rounded,
      ),
    );
    await tester.ensureVisible(removeSecondOrder);
    await tester.pumpAndSettle();
    await tester.tap(removeSecondOrder);
    await tester.pumpAndSettle();
    expect(find.text('Pedido 2'), findsNothing);
    expect(orderLinks, findsOneWidget);
    expect(find.byKey(const ValueKey('remove_order_draft_1')), findsNothing);

    await tester.enterText(
      find.byKey(const ValueKey('consumable_urgency_details_0')),
      'Reposición del consumible principal, Se requiere para continuar',
    );
    await tester.enterText(
      find.byKey(const ValueKey('consumable_urgency_details_1')),
      'Reposición de la boquilla, La boquilla actual está desgastada',
    );
    await tester.enterText(
      find.byKey(const ValueKey('consumable_manual_0_1')),
      'Boquilla de 0.4 mm',
    );
    await tester.enterText(
      find.byKey(const ValueKey('consumable_quantity_0_1')),
      '10 piezas',
    );
    await tester.enterText(
      find.byKey(ValueKey('order_urgency_details_$orderDraftId')),
      'Reposición urgente, Filamento necesario para la impresión',
    );
    await tester.enterText(
      find.byKey(ValueKey('order_cost_$orderDraftId')),
      '525.75',
    );
    final materialDropdown = find.byKey(const ValueKey('order_material_0'));
    await tester.scrollUntilVisible(
      materialDropdown,
      200,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.pumpAndSettle();
    await tester.tap(materialDropdown);
    await tester.pumpAndSettle();
    await tester.tap(find.text('PLA').last);
    await tester.pumpAndSettle();
    final submitOrder = find.byKey(const ValueKey('submit_order_0'));
    await tester.ensureVisible(submitOrder);
    await tester.pumpAndSettle();
    await tester.tap(submitOrder);
    await tester.pumpAndSettle();
    final preferences = await SharedPreferences.getInstance();
    final savedOrders = jsonDecode(
      preferences.getString('pedido_materiales_widget_v1')!,
    ) as Map<String, dynamic>;
    final savedOrder = (savedOrders['orders'] as List).first as Map;
    expect(find.byKey(const ValueKey('material_orders_list')), findsOneWidget);
    expect(
      find.byKey(const ValueKey('batch_action_receive_consumables')),
      findsNothing,
    );
    final orderHeader = find.byKey(const ValueKey('material_orders_header'));
    expect(orderHeader, findsOneWidget);
    for (final headerLabel in ['Fecha', 'Alertas', 'Cantidad', 'Precio']) {
      expect(
        find.descendant(of: orderHeader, matching: find.text(headerLabel)),
        findsNothing,
      );
    }
    expect(find.text('PLA'), findsOneWidget);
    expect(find.text('example.com'), findsOneWidget);
    expect(
      find.byKey(
        ValueKey('order_consumable_item_${savedOrder['id']}_0'),
      ),
      findsOneWidget,
    );
    expect(savedOrder['urgency'], 'Verde');
    expect(savedOrder['urgencyType'], 'Reposición urgente');
    expect(
      savedOrder['urgencyDetails'],
      'Filamento necesario para la impresión',
    );
    expect(savedOrder['cost'], 525.75);
    expect(savedOrder['createdAt'], isA<String>());
    final createdAt = DateTime.parse(savedOrder['createdAt'] as String);
    final displayedDate = '${createdAt.day.toString().padLeft(2, '0')}/'
        '${createdAt.month.toString().padLeft(2, '0')}/${createdAt.year}';
    expect(find.text(displayedDate), findsOneWidget);
    expect(find.text('Filamento necesario para la impresión'), findsOneWidget);
    final savedRequests = savedOrder['consumableRequests'] as List;
    expect(savedRequests, hasLength(1));
    expect(savedRequests.single['name'], 'Boquilla de 0.4 mm');
    expect(savedRequests.single['quantity'], '10 piezas');
    expect(savedRequests.single['cost'], 24.5);
    expect(
      savedRequests.single['link'],
      'https://consumables.example.com/nozzle',
    );
    expect(savedRequests.single['urgency'], 'Amarillo');
    expect(
      savedRequests.single['urgencyType'],
      'Reposición de la boquilla',
    );
    expect(
      savedRequests.single['urgencyDetails'],
      'La boquilla actual está desgastada',
    );
    expect(
        savedOrder['urgencyDetails'], 'Filamento necesario para la impresión');

    final editOrderButton = find.byKey(
      ValueKey('edit_order_${savedOrder['id']}'),
    );
    await tester.ensureVisible(editOrderButton);
    await tester.pumpAndSettle();
    await tester.tap(editOrderButton);
    await tester.pumpAndSettle();

    Future<void> editField(Key key, String value) async {
      final field = find.byKey(key);
      await tester.ensureVisible(field);
      await tester.enterText(field, value);
    }

    final addFilament = find.byKey(const ValueKey('edit_add_filament'));
    await tester.ensureVisible(addFilament);
    await tester.tap(addFilament);
    await tester.pumpAndSettle();
    expect(find.text('Filamento 2'), findsOneWidget);
    await editField(const ValueKey('edit_order_material_1'), 'PLA');
    await editField(const ValueKey('edit_order_color_1'), 'Negro');
    await editField(
      const ValueKey('edit_order_urgency_details_1'),
      'Reposición normal, Pedido agregado desde edición',
    );

    await editField(
      const ValueKey('edit_order_link'),
      'https://store.example.com/updated',
    );
    await editField(const ValueKey('edit_order_material'), 'PETG');
    await editField(const ValueKey('edit_order_color'), 'Azul marino');
    await editField(const ValueKey('edit_order_weight'), '1500 g');
    await editField(
      const ValueKey('edit_order_urgency_details'),
      'Compra planeada, Se actualizó la prioridad del material',
    );
    await editField(const ValueKey('edit_order_cost'), '875.50');
    await editField(
      const ValueKey('edit_consumable_name_0'),
      'Boquilla de 0.6 mm',
    );
    await editField(
      const ValueKey('edit_consumable_quantity_0'),
      '12 piezas',
    );
    await editField(
      const ValueKey('edit_consumable_link_0'),
      'https://store.example.com/nozzle-06',
    );
    await editField(const ValueKey('edit_consumable_cost_0'), '31.75');
    await editField(
      const ValueKey('edit_consumable_details_0'),
      'Compra planeada, La nueva boquilla se requiere para PETG',
    );
    final editUrgency = find.byKey(const ValueKey('edit_order_urgency'));
    final redUrgency = find.descendant(
      of: editUrgency,
      matching: find.text('Rojo (Alta)'),
    );
    await tester.ensureVisible(editUrgency);
    await tester.tap(redUrgency);
    await tester.pumpAndSettle();
    final saveEdits = find.byKey(const ValueKey('save_order_edits'));
    await tester.ensureVisible(saveEdits);
    await tester.tap(saveEdits);
    await tester.pumpAndSettle();

    final updatedSavedOrders = jsonDecode(
      preferences.getString('pedido_materiales_widget_v1')!,
    ) as Map<String, dynamic>;
    final savedAfterEdit = updatedSavedOrders['orders'] as List;
    expect(savedAfterEdit, hasLength(2));
    final updatedSavedOrder = savedAfterEdit.first as Map;
    expect(updatedSavedOrder['link'], 'https://store.example.com/updated');
    expect(updatedSavedOrder['material'], 'PETG');
    expect(updatedSavedOrder['color'], 'Azul marino');
    expect(updatedSavedOrder['spoolGrams'], 1500);
    expect(updatedSavedOrder['urgency'], 'Rojo');
    expect(updatedSavedOrder['urgencyType'], 'Compra planeada');
    expect(updatedSavedOrder['urgencyDetails'],
        'Se actualizó la prioridad del material');
    expect(updatedSavedOrder['cost'], 875.5);
    final updatedRequests = updatedSavedOrder['consumableRequests'] as List;
    expect(updatedRequests.single['name'], 'Boquilla de 0.6 mm');
    expect(updatedRequests.single['quantity'], '12 piezas');
    expect(
      updatedRequests.single['link'],
      'https://store.example.com/nozzle-06',
    );
    expect(updatedRequests.single['cost'], 31.75);
    expect((savedAfterEdit.last as Map)['material'], 'PLA');
    expect(updatedRequests.single['urgency'], 'Amarillo');
    expect(
      updatedRequests.single['urgencyDetails'],
      'La nueva boquilla se requiere para PETG',
    );
    expect(updatedRequests.single['urgencyType'], 'Compra planeada');

    final closeOrderForm = find.text('Cerrar formulario de pedido');
    await tester.ensureVisible(closeOrderForm);
    await tester.pumpAndSettle();
    await tester.tap(closeOrderForm);
    await tester.pump();
    expect(find.text('Link de la página donde se encontró el material'),
        findsNothing);
  });

  test('Verifica PrintRecord con soporte de cantidad y cálculo total de gramos',
      () {
    final record = PrintRecord(
      id: 1,
      date: DateTime.now().millisecondsSinceEpoch,
      pieceType: 'Soporte Engrane',
      figureCategory: 'Prototipo',
      materials: [
        MaterialData(
          type: 'PLA',
          colorName: 'Negro',
          color: 0xFF111111,
          grams: 30.0,
        ),
      ],
      printerName: 'Bambu Lab A1',
      printerCount: 3,
      hasMaterialCombination: true,
      cantidad: 10,
    );

    expect(record.cantidad, 10);
    expect(record.unitGrams, 30.0);
    expect(record.totalGrams, 300.0);

    // Verificación de serialización toMap y fromMap
    final map = record.toMap();
    expect(map['cantidad'], 10);
    expect(map['printerName'], 'Bambu Lab A1');
    expect(map['printerCount'], 3);
    expect(map['hasMaterialCombination'], isTrue);

    final fromMapRecord = PrintRecord.fromMap(map);
    expect(fromMapRecord.cantidad, 10);
    expect(fromMapRecord.printerName, 'Bambu Lab A1');
    expect(fromMapRecord.printerCount, 3);
    expect(fromMapRecord.hasMaterialCombination, isTrue);
    expect(fromMapRecord.totalGrams, 300.0);

    // Verificación de migración heredada (cantidad ausente o null)
    final legacyMap = Map<String, dynamic>.from(map);
    legacyMap.remove('cantidad');
    legacyMap.remove('printerName');
    legacyMap.remove('printerCount');
    legacyMap.remove('hasMaterialCombination');
    final migratedRecord = PrintRecord.fromMap(legacyMap);
    expect(migratedRecord.cantidad, 1);
    expect(migratedRecord.printerName, isNull);
    expect(migratedRecord.printerCount, 1);
    expect(migratedRecord.hasMaterialCombination, isFalse);
    expect(migratedRecord.totalGrams, 30.0);

    // Verificación de salvaguarda de mínimo 1
    final invalidQuantityRecord = PrintRecord(
      id: 2,
      date: DateTime.now().millisecondsSinceEpoch,
      pieceType: 'Pieza Test',
      figureCategory: 'Miniatura',
      materials: [
        MaterialData(
          type: 'PETG',
          colorName: 'Rojo',
          color: 0xFFE53935,
          grams: 15.0,
        ),
      ],
      cantidad: 0,
    );
    expect(invalidQuantityRecord.cantidad, 1);

    final cappedPrinterRecord = PrintRecord(
      date: DateTime.now().millisecondsSinceEpoch,
      pieceType: 'Pieza Test',
      figureCategory: 'Miniatura',
      materials: const [],
      printerCount: 101,
    );
    expect(cappedPrinterRecord.printerCount, 100);
  });

  test(
      'Verifica PrintRecord con datos de solicitante, número de control/empleado y tiempo de impresión',
      () {
    final record = PrintRecord(
      id: 5,
      date: DateTime.now().millisecondsSinceEpoch,
      pieceType: 'Soporte de Sensor Ultrasónico',
      figureCategory: 'Pieza Funcional',
      materials: [
        MaterialData(
          type: 'PLA',
          colorName: 'Azul',
          color: 0xFF1976D2,
          grams: 45.5,
        ),
      ],
      printerName: 'Bambulab A1 Mini Combo',
      printerCount: 1,
      cantidad: 2,
      requesterType: 'Estudiante',
      requesterName: 'Juan Pérez Morales',
      requesterId: '21120456',
      printTime: '3h 15m',
      notes: 'Pieza para proyecto final de Mecatrónica',
    );

    expect(record.requesterType, 'Estudiante');
    expect(record.requesterName, 'Juan Pérez Morales');
    expect(record.requesterId, '21120456');
    expect(record.printTime, '3h 15m');
    expect(record.totalGrams, 91.0);

    final map = record.toMap();
    expect(map['requesterType'], 'Estudiante');
    expect(map['requesterName'], 'Juan Pérez Morales');
    expect(map['requesterId'], '21120456');
    expect(map['printTime'], '3h 15m');

    final deserialized = PrintRecord.fromMap(map);
    expect(deserialized.requesterType, 'Estudiante');
    expect(deserialized.requesterName, 'Juan Pérez Morales');
    expect(deserialized.requesterId, '21120456');
    expect(deserialized.printTime, '3h 15m');
    expect(deserialized.pieceType, 'Soporte de Sensor Ultrasónico');
  });

  test('Verifica PrintRecord con nombre del proyecto y deserialización', () {
    final record = PrintRecord(
      id: 10,
      date: DateTime.now().millisecondsSinceEpoch,
      pieceType: 'brazo_robotico_v3.stl',
      projectName: 'Proyecto Automatización SILM',
      figureCategory: 'Prototipo',
      materials: [
        MaterialData(
          type: 'PLA',
          colorName: 'Negro',
          color: 0xFF111111,
          grams: 25.0,
        ),
      ],
      printerName: 'Bambu Lab X1-Carbon',
      printerCount: 1,
      cantidad: 1,
      requesterType: 'Docente',
      requesterName: 'Dr. Roberto Mendoza',
      requesterId: 'DOC-5012',
      printTime: '1h 45m',
    );

    expect(record.projectName, 'Proyecto Automatización SILM');
    expect(record.pieceType, 'brazo_robotico_v3.stl');
    expect(record.cantidad, 1);

    final map = record.toMap();
    expect(map['projectName'], 'Proyecto Automatización SILM');
    expect(map['pieceType'], 'brazo_robotico_v3.stl');

    final copy = PrintRecord.fromMap(map);
    expect(copy.projectName, 'Proyecto Automatización SILM');
    expect(copy.pieceType, 'brazo_robotico_v3.stl');
  });

  testWidgets('Permite alternar entre inversión de filamento y consumibles',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final printVm = PrintViewModel(AppDatabase());
    final inventoryVm = InventoryViewModel(AppDatabase());
    addTearDown(printVm.dispose);
    addTearDown(inventoryVm.dispose);
    final preferences = await SharedPreferences.getInstance();
    final orderDate = DateTime.now().toIso8601String();
    await preferences.setString(
      'pedido_materiales_widget_v1',
      jsonEncode({
        'orders': [
          {
            'id': 'test-filament-order',
            'batchId': 'test-order-batch',
            'createdAt': orderDate,
            'link': '',
            'material': 'PLA',
            'color': 'Negro',
            'urgency': 'Verde',
            'urgencyType': 'Compra programada',
            'urgencyDetails': '',
            'consumables': [],
            'consumableRequests': [],
            'spoolGrams': 1000,
            'usedGrams': null,
            'cost': 300,
            'isConsumableOnly': false,
          },
          {
            'id': 'test-consumable-order',
            'batchId': 'test-order-batch',
            'createdAt': orderDate,
            'link': '',
            'material': '',
            'color': '',
            'urgency': 'Verde',
            'urgencyType': 'Compra programada',
            'urgencyDetails': '',
            'consumables': ['Boquilla'],
            'consumableRequests': [
              {
                'name': 'Boquilla',
                'quantity': '2 piezas',
                'link': null,
                'urgency': 'Verde',
                'urgencyType': 'Compra programada',
                'urgencyDetails': '',
                'cost': 100,
              },
            ],
            'spoolGrams': null,
            'usedGrams': null,
            'cost': 0,
            'isConsumableOnly': true,
          },
        ],
      }),
    );
    addTearDown(() => preferences.remove('pedido_materiales_widget_v1'));

    await tester.pumpWidget(
      MaterialApp(
        theme: voxelTheme(),
        home: AnalyticsScreen(
          vm: printVm,
          inventoryVm: inventoryVm,
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('PEDIDOS'), findsOneWidget);
    expect(find.text('2 artículos'), findsOneWidget);
    expect(find.textContaining('1 pedido'), findsOneWidget);

    inventoryVm.inventoryItems = [
      InventoryItem(
        id: 'analytics-consumable-test',
        material: 'Consumible',
        color: 'Boquilla',
        stockActual: 2,
        stockInicial: 2,
        price: 725,
      ),
    ];
    inventoryVm.notifyListeners();
    await tester.pumpAndSettle();

    expect(find.text('Suma de pedidos del periodo'), findsOneWidget);
    expect(find.text('Total'), findsOneWidget);
    expect(find.text('\$400.00'), findsOneWidget);

    final totalButton = find.byKey(const ValueKey('analytics_investment_type_2'));
    final filamentButton =
        find.byKey(const ValueKey('analytics_investment_type_0'));
    final consumablesButton =
        find.byKey(const ValueKey('analytics_investment_type_1'));
    expect(
      tester.getTopLeft(totalButton).dx,
      lessThan(tester.getTopLeft(filamentButton).dx),
    );
    expect(
      tester.getTopLeft(filamentButton).dx,
      lessThan(tester.getTopLeft(consumablesButton).dx),
    );

    await tester.tap(filamentButton);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('\$300.00'), findsOneWidget);

    await tester.tap(consumablesButton);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('\$100.00'), findsOneWidget);

    await tester.tap(totalButton);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('\$400.00'), findsOneWidget);
  });

  testWidgets(
      'Verifica filtro por semestres académicos en el análisis de producción',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final printVm = PrintViewModel(AppDatabase());
    final inventoryVm = InventoryViewModel(AppDatabase());
    addTearDown(printVm.dispose);
    addTearDown(inventoryVm.dispose);
    await tester.pumpWidget(
      MaterialApp(
        theme: voxelTheme(),
        home: AnalyticsScreen(
          vm: printVm,
          inventoryVm: inventoryVm,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('Sem. actual'), findsOneWidget);
    expect(find.text('Sem. anterior'), findsOneWidget);
    expect(find.text('Historial'), findsOneWidget);

    // Conmutar a Semestre Anterior
    await tester.tap(find.text('Sem. anterior'));
    await tester.pump();
    expect(tester.takeException(), isNull);

    // Conmutar a Historial
    await tester.tap(find.text('Historial'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    // Seleccionar opción de Historial para cerrar el popup
    expect(find.text('Ver todo el histórico'), findsOneWidget);
    await tester.tap(find.text('Ver todo el histórico'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    // Conmutar a Semestre Actual
    await tester.tap(find.text('Sem. actual'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'ExportScreen permite filtrar por semestres y en inventario por material y bajo stock',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final printVm = PrintViewModel(AppDatabase());
    final inventoryVm = InventoryViewModel(AppDatabase());
    addTearDown(printVm.dispose);
    addTearDown(inventoryVm.dispose);

    // Agregar items al inventario: uno con bajo stock y otro normal
    inventoryVm.inventoryItems = [
      InventoryItem(
        id: 'item_1',
        material: 'PLA',
        color: 'Rojo',
        stockActual: 100,
        stockInicial: 1000, // 10% -> Bajo stock
      ),
      InventoryItem(
        id: 'item_2',
        material: 'PETG',
        color: 'Azul',
        stockActual: 800,
        stockInicial: 1000, // 80% -> Normal
      ),
    ];

    await tester.pumpWidget(
      MaterialApp(
        theme: voxelTheme(),
        home: ExportScreen(
          vm: printVm,
          inventoryVm: inventoryVm,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.textContaining('EXPORTAR PDF'), findsNothing);
    expect(find.textContaining('EXPORTAR EXCEL'), findsOneWidget);

    // 1. Verificar selector de periodos / semestres en pestaña Impresiones
    expect(find.byType(DropdownButton<String>), findsOneWidget);
    // Abrir dropdown de periodos
    await tester.tap(find.byType(DropdownButton<String>));
    await tester.pumpAndSettle();

    expect(find.textContaining('Semestre Actual'), findsWidgets);
    expect(find.textContaining('Semestre Anterior'), findsWidgets);

    // Seleccionar Semestre Anterior
    await tester.tap(find.textContaining('Semestre Anterior').last);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    // 2. Cambiar a la pestaña de Inventario
    await tester.tap(find.textContaining('INVENTARIO'));
    await tester.pumpAndSettle();

    // Deben encontrarse los dropdowns de material y bajo stock
    expect(find.text('Todos los materiales'), findsOneWidget);
    expect(find.text('Todo el stock'), findsOneWidget);
    expect(find.textContaining('PLA - Rojo'), findsOneWidget);
    expect(find.textContaining('PETG - Azul'), findsOneWidget);

    // Filtrar por Bajo stock
    await tester.tap(find.text('Todo el stock'));
    await tester.pumpAndSettle();
    expect(find.text('Bajo stock (≤ 20%)'), findsWidgets);

    await tester.tap(find.text('Bajo stock (≤ 20%)').last);
    await tester.pumpAndSettle();

    // Solo debe mostrarse el item con bajo stock (PLA)
    expect(find.textContaining('PLA - Rojo'), findsOneWidget);
    expect(find.textContaining('PETG - Azul'), findsNothing);

    // Filtrar por tipo de material: PETG
    await tester.tap(find.text('Todos los materiales'));
    await tester.pumpAndSettle();
    expect(find.text('PETG'), findsWidgets);

    await tester.tap(find.text('PETG').last);
    await tester.pumpAndSettle();

    // Ninguno cumple ambos criterios (PETG tiene stock normal)
    expect(find.textContaining('No hay materiales en este filtro'),
        findsOneWidget);

    // Cambiar filtro de stock de nuevo a 'Todo el stock'
    await tester.tap(find.text('Bajo stock (≤ 20%)'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Todo el stock').last);
    await tester.pumpAndSettle();

    // Ahora sí se muestra PETG
    expect(find.textContaining('PETG - Azul'), findsOneWidget);
    expect(find.textContaining('PLA - Rojo'), findsNothing);
  });

  testWidgets('Permite guardar un pedido de consumible sin filamento',
      (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({});
    final vm = InventoryViewModel(AppDatabase());
    addTearDown(vm.dispose);

    await tester.pumpWidget(
      MaterialApp(
        theme: voxelTheme(),
        home: MaterialOrderScreen(
          inventoryVm: vm,
          onToggleMenu: () {},
          onHoverMenu: () {},
          isPinned: false,
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Nuevo pedido'));
    await tester.pumpAndSettle();
    final orderTypeSelector = find.byKey(const ValueKey('order_type_selector'));
    var selectorSegments =
        tester.widget<SegmentedButton<bool>>(orderTypeSelector).segments;
    expect(
      (selectorSegments.first.icon as Icon).icon,
      Icons.check_rounded,
    );
    expect(
      (selectorSegments.last.icon as Icon).icon,
      Icons.build_outlined,
    );
    await tester.tap(find.text('Solo consumibles'));
    await tester.pumpAndSettle();
    selectorSegments =
        tester.widget<SegmentedButton<bool>>(orderTypeSelector).segments;
    expect(find.byKey(const ValueKey('filament_spool_selector_icon')),
        findsOneWidget);
    expect(
      (selectorSegments.last.icon as Icon).icon,
      Icons.check_rounded,
    );

    expect(find.byKey(const ValueKey('order_material_0')), findsNothing);
    final addConsumableButton =
        find.byKey(const ValueKey('show_consumables_button'));
    expect(find.text('Agregar otro consumible'), findsOneWidget);
    expect(find.text('Pedido 1'), findsOneWidget);
    final consumableLink = find.byWidgetPredicate(
      (widget) =>
          widget is TextField &&
          widget.key is ValueKey &&
          (widget.key! as ValueKey)
              .value
              .toString()
              .startsWith('consumable_link_'),
    );
    final consumableDraftId =
        (tester.widget<TextField>(consumableLink.first).key! as ValueKey)
            .value
            .toString()
            .split('_')[2];
    final firstConsumableCost = find.byWidgetPredicate(
      (widget) =>
          widget is TextField &&
          widget.key is ValueKey &&
          (widget.key! as ValueKey)
              .value
              .toString()
              .startsWith('consumable_cost_') &&
          (widget.key! as ValueKey).value.toString().endsWith('_0'),
    );
    await tester.scrollUntilVisible(
      addConsumableButton,
      200,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.pumpAndSettle();
    final consumablesPanel = find.byKey(
      ValueKey('consumables_panel_$consumableDraftId'),
    );
    expect(
      tester.getTopLeft(addConsumableButton).dy,
      greaterThan(tester.getBottomRight(firstConsumableCost).dy),
    );
    expect(tester.getSize(addConsumableButton).width, 220);
    expect(tester.getSize(addConsumableButton).height, 40);
    expect(
      tester.getTopLeft(addConsumableButton).dy -
          tester.getBottomRight(consumablesPanel).dy,
      closeTo(16, 1),
    );
    await tester.tap(addConsumableButton);
    await tester.pumpAndSettle();
    expect(find.text('Consumible 1'), findsOneWidget);
    expect(find.text('Consumible 2'), findsOneWidget);

    final consumableDropdown = find.byKey(
      ValueKey('consumable_dropdown_${consumableDraftId}_0'),
    );
    await tester.scrollUntilVisible(
      consumableDropdown,
      200,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.pumpAndSettle();
    await tester.tap(consumableDropdown);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Otro (escribir)').last);
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(
        ValueKey('consumable_manual_${consumableDraftId}_0'),
      ),
      'Boquilla de 0.6 mm',
    );
    await tester.enterText(
      find.byKey(
        ValueKey('consumable_quantity_${consumableDraftId}_0'),
      ),
      '3 piezas',
    );
    await tester.enterText(
      find.byKey(
        ValueKey('consumable_cost_${consumableDraftId}_0'),
      ),
      '45.50',
    );
    await tester.enterText(
      find.byKey(const ValueKey('consumable_urgency_details_0')),
      'Reposición urgente, Se necesita para el siguiente trabajo',
    );
    tester.testTextInput.hide();
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pumpAndSettle();

    final submitOrder = find.byKey(const ValueKey('submit_order_0'));
    await tester.ensureVisible(submitOrder);
    await tester.pumpAndSettle();
    await tester.tap(submitOrder);
    await tester.pumpAndSettle();

    final preferences = await SharedPreferences.getInstance();
    final savedData = jsonDecode(
      preferences.getString('pedido_materiales_widget_v1')!,
    ) as Map<String, dynamic>;
    final savedOrders = savedData['orders'] as List;
    expect(savedOrders, hasLength(1));
    final savedOrder = savedOrders.single as Map<String, dynamic>;
    expect(savedOrder['isConsumableOnly'], isTrue);
    expect(savedOrder['material'], isEmpty);
    expect(savedOrder['consumables'], ['Boquilla de 0.6 mm']);
    expect(
      (savedOrder['consumableRequests'] as List).single['quantity'],
      '3 piezas',
    );
    expect(
      (savedOrder['consumableRequests'] as List).single['cost'],
      45.5,
    );
    expect(find.byKey(const ValueKey('material_orders_list')), findsOneWidget);
    expect(
      find.byKey(
        ValueKey('order_consumable_item_${savedOrder['id']}_0'),
      ),
      findsOneWidget,
    );
    expect(
      find.byKey(
        ValueKey('remove_consumable_order_${savedOrder['id']}'),
      ),
      findsOneWidget,
    );
    final editConsumableButton = find.byKey(
      ValueKey('edit_order_consumable_${savedOrder['id']}_0'),
    );
    expect(editConsumableButton, findsOneWidget);
    await tester.ensureVisible(editConsumableButton);
    await tester.pumpAndSettle();
    await tester.tap(editConsumableButton);
    await tester.pumpAndSettle();
    expect(find.text('Editar consumible'), findsOneWidget);
    await tester.enterText(
      find.byKey(const ValueKey('edit_single_consumable_name')),
      'Boquilla de 0.8 mm',
    );
    final saveConsumableEdit =
        find.byKey(const ValueKey('save_single_consumable_edit'));
    await tester.ensureVisible(saveConsumableEdit);
    await tester.tap(saveConsumableEdit);
    await tester.pumpAndSettle();

    final editedData = jsonDecode(
      preferences.getString('pedido_materiales_widget_v1')!,
    ) as Map<String, dynamic>;
    final editedOrder = (editedData['orders'] as List).single as Map;
    expect(editedOrder['consumables'], ['Boquilla de 0.8 mm']);
    expect(
      (editedOrder['consumableRequests'] as List).single['name'],
      'Boquilla de 0.8 mm',
    );

    final removeConsumableButton = find.byKey(
      ValueKey('remove_consumable_order_${savedOrder['id']}'),
    );
    await tester.ensureVisible(removeConsumableButton);
    await tester.tap(removeConsumableButton);
    await tester.pumpAndSettle();
    final deletedData = jsonDecode(
      preferences.getString('pedido_materiales_widget_v1')!,
    ) as Map<String, dynamic>;
    expect(deletedData['orders'], isEmpty);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Edita y elimina un consumible sin quitar su pedido de filamento',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1920, 1080);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    const storageKey = 'pedido_materiales_widget_v1';
    SharedPreferences.setMockInitialValues({
      storageKey: jsonEncode({
        'materials': ['PLA'],
        'colors': ['Negro'],
        'consumables': ['Boquilla guardada'],
        'orders': [
          {
            'id': 'mixed-order',
            'createdAt': '2024-07-03T12:00:00.000',
            'link': 'https://example.com/filament',
            'material': 'PLA',
            'color': 'Negro',
            'urgency': 'Verde',
            'urgencyType': 'Reposición planeada',
            'urgencyDetails': 'Mantener inventario',
            'consumables': ['Boquilla guardada'],
            'consumableRequests': [
              {
                'name': 'Boquilla guardada',
                'quantity': '2 piezas',
                'link': 'https://example.com/nozzle',
                'urgency': 'Rojo',
                'urgencyType': 'Compra urgente',
                'urgencyDetails': 'La boquilla se desgastó',
                'cost': 25,
              },
            ],
            'spoolGrams': 1000,
            'usedGrams': 100,
            'cost': 500,
          },
        ],
      }),
      'pedido_materiales_consumables_reset_v1': true,
    });
    final vm = InventoryViewModel(AppDatabase());
    addTearDown(vm.dispose);

    await tester.pumpWidget(
      MaterialApp(
        theme: voxelTheme(),
        home: MaterialOrderScreen(
          inventoryVm: vm,
          onToggleMenu: () {},
          onHoverMenu: () {},
          isPinned: false,
        ),
      ),
    );
    await tester.pumpAndSettle();

    final ordersCard = find.byKey(const ValueKey('material_orders_list'));
    final ordersTable = find.byType(DataTable);
    final tableViewport =
        find.byKey(const ValueKey('material_orders_table_viewport'));
    expect(find.text('Acciones de Vista'), findsOneWidget);
    expect(tester.widget<DataTable>(ordersTable).columns, hasLength(10));
    expect(
      tester.getSize(tableViewport).width,
      lessThanOrEqualTo(tester.getSize(ordersCard).width),
    );

    final viewButton = find.byKey(const ValueKey('view_order_mixed-order'));
    expect(viewButton, findsOneWidget);
    final consumableViewButton =
        find.byKey(const ValueKey('view_order_mixed-order_consumable_0'));
    expect(consumableViewButton, findsOneWidget);
    await tester.ensureVisible(viewButton);
    await tester.pumpAndSettle();
    expect(
      tester.widget<IconButton>(viewButton).tooltip,
      'Ver detalles',
    );
    await tester.tap(viewButton);
    await tester.pumpAndSettle();
    expect(find.text('Detalles del pedido y factura'), findsOneWidget);
    final orderDetailsDialog = find.byType(AlertDialog).last;
    expect(
      find.descendant(
        of: orderDetailsDialog,
        matching: find.text('Factura'),
      ),
      findsOneWidget,
    );
    final orderPageLink = find.byKey(const ValueKey('order_details_page_link'));
    expect(orderPageLink, findsOneWidget);
    expect(find.text('https://example.com/filament'), findsOneWidget);
    expect(tester.widget<TextButton>(orderPageLink).onPressed, isNotNull);
    expect(find.text('PLA · Negro · 1 kg (1000 g)'), findsOneWidget);
    expect(find.text('Boquilla guardada · 2 piezas'), findsOneWidget);
    expect(find.text('\$525.00'), findsOneWidget);
    await tester.tap(find.text('Cerrar'));
    await tester.pumpAndSettle();

    expect(consumableViewButton, findsOneWidget);
    await tester.ensureVisible(consumableViewButton);
    await tester.pumpAndSettle();
    await tester.tap(consumableViewButton);
    await tester.pumpAndSettle();
    expect(find.text('https://example.com/nozzle'), findsOneWidget);
    expect(tester.widget<TextButton>(orderPageLink).onPressed, isNotNull);
    await tester.tap(find.text('Cerrar'));
    await tester.pumpAndSettle();

    final editButton =
        find.byKey(const ValueKey('edit_order_consumable_mixed-order_0'));
    await tester.ensureVisible(editButton);
    await tester.pumpAndSettle();
    await tester.tap(editButton);
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('edit_single_consumable_name')),
      'Boquilla actualizada',
    );
    final saveButton =
        find.byKey(const ValueKey('save_single_consumable_edit'));
    await tester.ensureVisible(saveButton);
    await tester.tap(saveButton);
    await tester.pumpAndSettle();

    final preferences = await SharedPreferences.getInstance();
    final editedData =
        jsonDecode(preferences.getString(storageKey)!) as Map<String, dynamic>;
    final editedOrder = (editedData['orders'] as List).single as Map;
    expect(editedOrder['material'], 'PLA');
    expect(editedOrder['consumables'], ['Boquilla actualizada']);

    final removeButton =
        find.byKey(const ValueKey('remove_consumable_order_mixed-order'));
    await tester.ensureVisible(removeButton);
    await tester.tap(removeButton);
    await tester.pumpAndSettle();

    final removedData =
        jsonDecode(preferences.getString(storageKey)!) as Map<String, dynamic>;
    final order = (removedData['orders'] as List).single as Map;
    expect(order['material'], 'PLA');
    expect(order['color'], 'Negro');
    expect(order['consumables'], isEmpty);
    expect(order['consumableRequests'], isEmpty);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'Elimina consumibles guardados y conserva los pedidos y filamentos',
      (WidgetTester tester) async {
    const storageKey = 'pedido_materiales_widget_v1';
    SharedPreferences.setMockInitialValues({
      storageKey: jsonEncode({
        'materials': ['PLA'],
        'colors': ['Negro'],
        'consumables': ['Boquilla guardada'],
        'orders': [
          {
            'id': '1720000000000000_0',
            'createdAt': '2024-07-03T12:00:00.000',
            'link': 'https://example.com/filament',
            'material': 'PLA',
            'color': 'Negro',
            'urgency': 'Verde',
            'urgencyType': 'Reposición planeada',
            'urgencyDetails': 'Mantener inventario',
            'consumables': ['Boquilla guardada'],
            'consumableRequests': [
              {
                'name': 'Boquilla guardada',
                'quantity': '2 piezas',
                'link': 'https://example.com/nozzle',
                'urgency': 'Rojo',
                'urgencyType': 'Compra urgente',
                'urgencyDetails': 'La boquilla se desgastó',
                'cost': 25,
              },
            ],
            'spoolGrams': 1000,
            'usedGrams': 100,
            'cost': 500,
          },
        ],
      }),
    });
    final vm = InventoryViewModel(AppDatabase());
    addTearDown(vm.dispose);

    await tester.pumpWidget(
      MaterialApp(
        theme: voxelTheme(),
        home: MaterialOrderScreen(
          inventoryVm: vm,
          onToggleMenu: () {},
          onHoverMenu: () {},
          isPinned: false,
        ),
      ),
    );
    await tester.pumpAndSettle();

    final preferences = await SharedPreferences.getInstance();
    final storedData =
        jsonDecode(preferences.getString(storageKey)!) as Map<String, dynamic>;
    expect(storedData['consumables'], isEmpty);
    final storedOrder =
        (storedData['orders'] as List).single as Map<String, dynamic>;
    expect(storedOrder['consumables'], isEmpty);
    expect(storedOrder['consumableRequests'], isEmpty);
    expect(storedOrder.containsKey('consumable'), isFalse);
    expect(storedOrder['material'], 'PLA');
    expect(storedOrder['color'], 'Negro');
    expect(storedOrder['spoolGrams'], 1000);
    expect(storedOrder['usedGrams'], 100);
    expect(storedOrder['cost'], 500);
    expect(storedOrder['urgencyDetails'], 'Mantener inventario');
  });
}

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:silm/main.dart';
import 'package:silm/production_analytics_widgets.dart';
import 'package:silm/screens.dart';
import 'package:silm/theme.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const windowChannel = MethodChannel('silm/window');
  late List<String> invokedMethods;

  setUp(() {
    invokedMethods = <String>[];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(windowChannel, (call) async {
      invokedMethods.add(call.method);
      if (call.method == 'isMaximized') {
        return SilmWindowControls.isMaximizedNotifier.value;
      }
      return null;
    });
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(windowChannel, null);
    SilmWindowControls.isMaximizedNotifier.value = false;
  });

  testWidgets(
    'WindowResizeOverlay hides resize handles when maximized and restores them without remounting child',
    (tester) async {
      SilmWindowControls.isMaximizedNotifier.value = false;
      var initCount = 0;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: WindowResizeOverlay(
              child: _StateProbe(
                onInit: () => initCount++,
              ),
            ),
          ),
        ),
      );
      expect(initCount, 1);

      await tester.tap(find.text('Increment 0'));
      await tester.pump();
      expect(find.text('Increment 1'), findsOneWidget);

      final overlayFinder = find.byType(WindowResizeOverlay);
      final resizeHandles = find.descendant(
        of: overlayFinder,
        matching: find.byWidgetPredicate(
          (w) =>
              w is MouseRegion &&
              w.opaque &&
              (w.cursor == SystemMouseCursors.resizeUpDown ||
                  w.cursor == SystemMouseCursors.resizeLeftRight ||
                  w.cursor == SystemMouseCursors.resizeUpLeftDownRight ||
                  w.cursor == SystemMouseCursors.resizeUpRightDownLeft),
        ),
      );
      expect(resizeHandles, findsNWidgets(8));

      SilmWindowControls.isMaximizedNotifier.value = true;
      await tester.pump();
      expect(resizeHandles, findsNothing);
      expect(initCount, 1);
      expect(find.text('Increment 1'), findsOneWidget);

      SilmWindowControls.isMaximizedNotifier.value = false;
      await tester.pump();
      expect(resizeHandles, findsNWidgets(8));
      expect(initCount, 1);
      expect(find.text('Increment 1'), findsOneWidget);
    },
  );

  testWidgets(
    'AnalisisHeader keeps interactive buttons outside WindowDragArea in desktop and compact modes',
    (tester) async {
      tester.view.physicalSize = const Size(1400, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      var searchClicks = 0;
      var exportClicks = 0;
      var compareChanged = false;

      Widget buildHeader({required bool isCompact}) {
        return MaterialApp(
          home: Scaffold(
            body: AnalisisHeader(
              periodLabel: 'ENE-MAY 2026',
              totalOrders: 5,
              cicloSelector: ElevatedButton(
                onPressed: () {},
                child: const Text('Ciclo'),
              ),
              compareWithPrevious: false,
              onCompareChanged: (_) => compareChanged = true,
              onSearch: () => searchClicks++,
              onExport: () => exportClicks++,
              isCompact: isCompact,
            ),
          ),
        );
      }

      // Desktop layout
      await tester.pumpWidget(buildHeader(isCompact: false));
      await tester.pumpAndSettle();

      expect(
        find.ancestor(
          of: find.byType(WindowCaptionButtons),
          matching: find.byType(WindowDragArea),
        ),
        findsNothing,
      );
      expect(
        find.ancestor(
          of: find.text('Exportar'),
          matching: find.byType(WindowDragArea),
        ),
        findsNothing,
      );
      expect(
        find.ancestor(
          of: find.text('Ciclo'),
          matching: find.byType(WindowDragArea),
        ),
        findsNothing,
      );

      await tester.tap(find.text('Buscar ⌘F'));
      await tester.tap(find.text('Exportar'));
      await tester.tap(find.byType(Switch));
      await tester.pump();
      expect(searchClicks, 1);
      expect(exportClicks, 1);
      expect(compareChanged, isTrue);

      // Compact layout
      await tester.pumpWidget(buildHeader(isCompact: true));
      await tester.pumpAndSettle();

      expect(
        find.ancestor(
          of: find.byType(WindowCaptionButtons),
          matching: find.byType(WindowDragArea),
        ),
        findsNothing,
      );
      expect(
        find.ancestor(
          of: find.byTooltip('Exportar informe'),
          matching: find.byType(WindowDragArea),
        ),
        findsNothing,
      );

      await tester.tap(find.byTooltip('Buscar ⌘F'));
      await tester.tap(find.byTooltip('Exportar informe'));
      await tester.pump();
      expect(searchClicks, 2);
      expect(exportClicks, 2);
    },
  );

  testWidgets(
    'Caption buttons and right-side actions work on darkAppBar and LoginScreen in normal and maximized sizes',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      for (final scenario in <(Size, bool)>[
        (const Size(1280, 693), false),
        (const Size(1366, 741), true),
      ]) {
        tester.view.physicalSize = scenario.$1;
        SilmWindowControls.isMaximizedNotifier.value = scenario.$2;

        var actionClicks = 0;
        invokedMethods.clear();

        await tester.pumpWidget(
          MaterialApp(
            home: WindowResizeOverlay(
              child: Scaffold(
                appBar: darkAppBar(
                  'INVENTARIO',
                  () {},
                  actions: [
                    ElevatedButton(
                      onPressed: () => actionClicks++,
                      child: const Text('Acción'),
                    ),
                  ],
                ),
                body: const SizedBox.expand(),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.text('Acción'));
        await tester.tap(find.byTooltip('Minimizar'));
        await tester.tap(
          find.byTooltip(scenario.$2 ? 'Restaurar' : 'Maximizar'),
        );
        await tester.tap(find.byTooltip('Cerrar'));
        await tester.pumpAndSettle();

        expect(actionClicks, 1);
        expect(invokedMethods, containsAllInOrder(['minimize', 'maximize', 'close']));

        invokedMethods.clear();
        await tester.pumpWidget(
          MaterialApp(
            home: WindowResizeOverlay(
              child: LoginScreen(onLoginSuccess: (_) {}),
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.byTooltip('Minimizar'));
        await tester.tap(
          find.byTooltip(scenario.$2 ? 'Restaurar' : 'Maximizar'),
        );
        await tester.tap(find.byTooltip('Cerrar'));
        await tester.pumpAndSettle();

        expect(invokedMethods, containsAllInOrder(['minimize', 'maximize', 'close']));
      }
    },
  );

  testWidgets(
    'Top-right buttons remain clickable in SILMApp when zoomed out below 100%',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      tester.view.physicalSize = const Size(1280, 693);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(const SILMApp());
      await tester.pumpAndSettle();

      // Zoom out to 80% (Ctrl + - twice)
      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await tester.sendKeyDownEvent(LogicalKeyboardKey.minus);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.minus);
      await tester.sendKeyDownEvent(LogicalKeyboardKey.minus);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.minus);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      await tester.pump(const Duration(milliseconds: 1400));
      await tester.pumpAndSettle();

      expect(find.byTooltip('Minimizar'), findsOneWidget);
      await tester.tap(find.byTooltip('Minimizar'));
      await tester.tap(find.byTooltip('Maximizar'));
      await tester.tap(find.byTooltip('Cerrar'));
      await tester.pumpAndSettle();

      expect(invokedMethods, containsAllInOrder(['minimize', 'maximize', 'close']));
    },
  );
}

class _StateProbe extends StatefulWidget {
  final VoidCallback onInit;
  const _StateProbe({required this.onInit});

  @override
  State<_StateProbe> createState() => _StateProbeState();
}

class _StateProbeState extends State<_StateProbe> {
  int _count = 0;

  @override
  void initState() {
    super.initState();
    widget.onInit();
  }

  @override
  Widget build(BuildContext context) {
    return Center(
      child: ElevatedButton(
        onPressed: () => setState(() => _count++),
        child: Text('Increment $_count'),
      ),
    );
  }
}

import 'dart:convert';

import 'package:archive/archive.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:silm/controllers.dart';
import 'package:silm/database.dart';
import 'package:silm/models.dart';
import 'package:silm/screens.dart';
import 'package:silm/templates/xlsx_template_exporter.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    AppDatabase.resetForTesting();
  });

  testWidgets(
      'ExportScreen filters impressions by single or multiple selected printers cleanly',
      (tester) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final db = AppDatabase();
    final now = DateTime.now().millisecondsSinceEpoch;
    await db.insertRecord(PrintRecord(
      pieceType: 'Engrane Bambu',
      figureCategory: 'Prototipo',
      date: now,
      materials: [MaterialData(type: 'PLA', grams: 50, color: 0xFF000000)],
      printerName: 'Bambulab A1 Mini Combo (Impresora #3)',
      cantidad: 1,
    ));
    await db.insertRecord(PrintRecord(
      pieceType: 'Soporte H2C',
      figureCategory: 'Soporte',
      date: now,
      materials: [MaterialData(type: 'PETG', grams: 80, color: 0xFF0000FF)],
      printerName: 'Bambu Lab H2C (Impresora #1)',
      cantidad: 2,
    ));
    await db.insertRecord(PrintRecord(
      pieceType: 'Carcasa Ender',
      figureCategory: 'Pieza Funcional',
      date: now,
      materials: [MaterialData(type: 'ABS', grams: 120, color: 0xFFFF0000)],
      printerName: 'Creality Ender V3 SE',
      cantidad: 1,
    ));

    final vm = PrintViewModel(db);
    final invVm = InventoryViewModel(db);

    await tester.pumpWidget(
      MaterialApp(
        home: ExportScreen(
          vm: vm,
          inventoryVm: invVm,
          isPinned: true,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('export_printer_filter_button')),
        findsOneWidget);
    expect(find.text('Engrane Bambu'), findsOneWidget);
    expect(find.text('Soporte H2C'), findsOneWidget);
    expect(find.text('Carcasa Ender'), findsOneWidget);
    expect(find.text('EXPORTAR EXCEL (3)'), findsOneWidget);

    // Open sleek macOS printer selector popover
    await tester
        .tap(find.byKey(const ValueKey('export_printer_filter_button')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('export_printer_popover')),
        findsOneWidget);

    // 1. Select single specific physical printer: A1 Mini #3
    await tester.tap(find.byKey(const ValueKey(
        'export_printer_chip_Bambulab A1 Mini Combo (Impresora #3)')));
    await tester.pumpAndSettle();
    expect(find.text('EXPORTAR EXCEL (1)'), findsOneWidget);

    // 2. Add second specific physical printer: H2C #1 (multi-select!)
    await tester.tap(find.byKey(
        const ValueKey('export_printer_chip_Bambu Lab H2C (Impresora #1)')));
    await tester.pumpAndSettle();
    expect(find.text('EXPORTAR EXCEL (2)'), findsOneWidget);

    // Close popover
    await tester.tap(find.text('Listo'));
    await tester.pumpAndSettle();

    expect(find.text('Engrane Bambu'), findsOneWidget);
    expect(find.text('Soporte H2C'), findsOneWidget);
    expect(find.text('Carcasa Ender'), findsNothing);

    // 3. Clear via inline X button
    await tester.tap(find.byKey(const ValueKey('export_printer_clear_btn')));
    await tester.pumpAndSettle();

    expect(find.text('Engrane Bambu'), findsOneWidget);
    expect(find.text('Soporte H2C'), findsOneWidget);
    expect(find.text('Carcasa Ender'), findsOneWidget);
    expect(find.text('EXPORTAR EXCEL (3)'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  test(
      'XlsxTemplateExporter preserves top-left image, drawings, headers, and exports only filtered printer rows',
      () async {
    final tplData = await rootBundle.load('assets/cmi_template.xlsx');
    final tplBytes = tplData.buffer.asUint8List();
    final origArchive = ZipDecoder().decodeBytes(tplBytes);
    final origImage = origArchive.files
        .singleWhere((f) => f.name == 'xl/media/image1.png')
        .content as List<int>;
    final origDrawing = origArchive.files
        .singleWhere((f) => f.name == 'xl/drawings/drawing1.xml')
        .content as List<int>;

    final now = DateTime(2026, 12, 18, 12, 0).millisecondsSinceEpoch;
    final filteredOnly = [
      PrintRecord(
        pieceType: 'Engrane A1 Mini #3',
        figureCategory: 'Prototipo',
        date: now,
        materials: [
          MaterialData(
              type: 'PLA',
              grams: 40,
              color: 0xFFFFFFFF,
              colorName: 'Blanco',
              brand: 'eSun')
        ],
        printerName: 'Bambulab A1 Mini Combo (Impresora #3)',
        requesterType: 'Estudiante',
        requesterName: 'Ana López',
        requesterId: '21070001',
        printTime: '1h 30m',
        projectName: 'Proyecto Filtrado A1 Mini',
        notes: 'Solo esta impresora',
      ),
    ];

    final outBytes = XlsxTemplateExporter.generateFromTemplate(
      templateBytes: tplBytes,
      prints: filteredOnly,
      department: 'Departamento de Ingeniería Industrial',
      labName: 'Centro de Manufactura Integral (Laboratorio 3D)',
      sheetName: 'Agosto - Diciembre 2026',
    );

    final outArchive = ZipDecoder().decodeBytes(outBytes);
    // 1. Top-left logo image and drawing XML preserved byte-for-byte
    expect(
      outArchive.files
          .singleWhere((f) => f.name == 'xl/media/image1.png')
          .content,
      equals(origImage),
    );
    expect(
      outArchive.files
          .singleWhere((f) => f.name == 'xl/drawings/drawing1.xml')
          .content,
      equals(origDrawing),
    );
    expect(
      outArchive.files
          .any((f) => f.name == 'xl/worksheets/_rels/sheet1.xml.rels'),
      isTrue,
    );

    // 2. Sheet XML contains B5/B6 headers, row 8 table headers, and only the filtered print
    final sheetXml = utf8.decode(
      outArchive.files
          .singleWhere((f) => f.name == 'xl/worksheets/sheet1.xml')
          .content as List<int>,
    );
    expect(sheetXml, contains('Departamento de Ingeniería Industrial'));
    expect(sheetXml,
        contains('Centro de Manufactura Integral (Laboratorio 3D)'));
    expect(sheetXml, contains('Proyecto Filtrado A1 Mini'));
    expect(sheetXml, contains('Bambulab A1 Mini Combo (Impresora #3)'));
    expect(sheetXml, contains('<drawing r:id="rId2"/>'));
    expect(sheetXml, contains('topLeftCell="A1"'));
    expect(sheetXml, isNot(contains('vernier.gcode')));
  });
}

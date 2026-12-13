import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:silm/institutional_settings.dart';
import 'package:silm/models.dart';
import 'package:silm/templates/docx_template_service.dart';
import 'package:silm/templates/template_models.dart';
import 'package:silm/templates/template_storage_service.dart';
import 'package:silm/templates/templates_panel.dart';
import 'package:silm/word_inventory_exporter.dart';
import 'package:xml/xml.dart';

Uint8List _buildMinimalDocx({
  String? documentXml,
  String? headerXml,
  String? footerXml,
  bool includeContentTypes = true,
  bool includeRootRels = true,
  String? extraEntryName,
  List<int>? extraEntryBytes,
}) {
  final archive = Archive();

  void addStr(String name, String content) {
    final bytes = utf8.encode(content);
    archive.addFile(ArchiveFile(name, bytes.length, bytes));
  }

  if (includeContentTypes) {
    addStr(
      '[Content_Types].xml',
      '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
          '<Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types">'
          '<Default Extension="xml" ContentType="application/xml"/>'
          '</Types>',
    );
  }
  if (includeRootRels) {
    addStr(
      '_rels/.rels',
      '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
          '<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships"/>',
    );
  }
  if (documentXml != null) {
    addStr('word/document.xml', documentXml);
  }
  if (headerXml != null) {
    addStr('word/header1.xml', headerXml);
  }
  if (footerXml != null) {
    addStr('word/footer1.xml', footerXml);
  }
  if (extraEntryName != null) {
    final data = extraEntryBytes ?? utf8.encode('payload');
    archive.addFile(ArchiveFile(extraEntryName, data.length, data));
  }

  return Uint8List.fromList(ZipEncoder().encode(archive)!);
}

const String _validCustomDocXml =
    '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
    '<w:document xmlns:w="http://schemas.openxmlformats.org/wordprocessingml/2006/main">'
    '<w:body>'
    '<w:p><w:r><w:t>{{FE</w:t></w:r><w:r><w:t>CHA}}</w:t></w:r></w:p>'
    '<w:p><w:r><w:t>{{OFICIO_NO}}</w:t></w:r></w:p>'
    '<w:p><w:r><w:t>{{DIR</w:t></w:r><w:r><w:t>ECTOR}}</w:t></w:r></w:p>'
    '<w:p><w:r><w:t>{{ENCARGADO}}</w:t></w:r></w:p>'
    '<w:p><w:t>{{LEMA}}</w:t></w:p>'
    '<w:sectPr>'
    '<w:pgSz w:w="12240" w:h="15840" w:orient="portrait"/>'
    '<w:pgMar w:top="1000" w:right="900" w:bottom="1100" w:left="1200" w:header="500" w:footer="500"/>'
    '</w:sectPr>'
    '</w:body>'
    '</w:document>';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory tempDir;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    tempDir = await Directory.systemTemp.createTemp('silm_tpl_test_');
    InstitutionalSettings.instance.configureStorageForTesting(
      TemplateStorageService(directoryProvider: () => tempDir),
    );
    await InstitutionalSettings.instance.resetWordTemplate();
    await InstitutionalSettings.instance.resetExcelTemplate();
  });

  tearDown(() async {
    InstitutionalSettings.instance.configureStorageForTesting(
      const TemplateStorageService(),
    );
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  group('DocxTemplateService validation & security', () {
    test('accepts valid custom .docx and extracts metadata accurately', () {
      final bytes = _buildMinimalDocx(
        documentXml: _validCustomDocXml,
        headerXml:
            '<w:hdr xmlns:w="http://schemas.openxmlformats.org/wordprocessingml/2006/main">'
            '<w:p><w:r><w:t>Instituto {{DEPARTAMENTO}}</w:t></w:r></w:p>'
            '</w:hdr>',
        footerXml:
            '<w:ftr xmlns:w="http://schemas.openxmlformats.org/wordprocessingml/2006/main">'
            '<w:p><w:r><w:t>{{CCP1}} - {{CCP2}}</w:t></w:r></w:p>'
            '</w:ftr>',
      );

      final result = DocxTemplateService.validateAndInspectDocx(
        bytes,
        fileName: 'oficio_2027.docx',
      );

      expect(result.isValid, isTrue);
      expect(result.errors, isEmpty);
      expect(result.inspection, isNotNull);
      expect(result.inspection!.pageSize.formatLabel, 'Carta (vertical)');
      expect(result.inspection!.margins.leftTwips, 1200);
      expect(result.inspection!.detectedPlaceholders,
          containsAll(['{{FECHA}}', '{{OFICIO_NO}}', '{{DIRECTOR}}', '{{ENCARGADO}}', '{{LEMA}}', '{{DEPARTAMENTO}}']));
      expect(result.inspection!.headerLines.single,
          'Instituto {{DEPARTAMENTO}}');
      expect(result.inspection!.footerLines.single, '{{CCP1}} - {{CCP2}}');
      // Warns because < 2 tables are present
      expect(result.warnings.any((w) => w.code == 'FEW_TABLES'), isTrue);
    });

    test('rejects empty file', () {
      final result = DocxTemplateService.validateAndInspectDocx(
        Uint8List(0),
        fileName: 'vacio.docx',
      );
      expect(result.isValid, isFalse);
      expect(result.errors.first.code, 'EMPTY_FILE');
    });

    test('rejects non-ZIP file renamed to .docx', () {
      final fakeBytes = Uint8List.fromList(utf8.encode('not a real docx'));
      final result = DocxTemplateService.validateAndInspectDocx(
        fakeBytes,
        fileName: 'falso.docx',
      );
      expect(result.isValid, isFalse);
      expect(result.errors.first.code, 'INVALID_ZIP_SIGNATURE');
    });

    test('rejects corrupted ZIP bytes', () {
      final corruptBytes = Uint8List.fromList([0x50, 0x4B, 0x03, 0x04, 1, 2, 3]);
      final result = DocxTemplateService.validateAndInspectDocx(
        corruptBytes,
        fileName: 'corrupto.docx',
      );
      expect(result.isValid, isFalse);
      expect(result.errors.first.code, 'CORRUPT_ARCHIVE');
    });

    test('rejects ZIP missing word/document.xml', () {
      final bytes = _buildMinimalDocx(documentXml: null);
      final result = DocxTemplateService.validateAndInspectDocx(
        bytes,
        fileName: 'sin_doc.docx',
      );
      expect(result.isValid, isFalse);
      expect(result.errors.first.code, 'MISSING_OOXML_PARTS');
    });

    test('rejects ZIP entry with path traversal (../)', () {
      final bytes = _buildMinimalDocx(
        documentXml: _validCustomDocXml,
        extraEntryName: '../evil.txt',
      );
      final result = DocxTemplateService.validateAndInspectDocx(
        bytes,
        fileName: 'traversal.docx',
      );
      expect(result.isValid, isFalse);
      expect(result.errors.first.code, 'UNSAFE_ENTRY_PATH');
    });

    test('rejects XML containing unsafe DOCTYPE/ENTITY (XXE protection)', () {
      const xxeXml = '<!DOCTYPE foo [<!ENTITY xxe SYSTEM "file:///etc/passwd">]>'
          '<w:document xmlns:w="http://schemas.openxmlformats.org/wordprocessingml/2006/main">'
          '<w:body><w:p><w:r><w:t>&xxe;</w:t></w:r></w:p></w:body></w:document>';
      final bytes = _buildMinimalDocx(documentXml: xxeXml);
      final result = DocxTemplateService.validateAndInspectDocx(
        bytes,
        fileName: 'xxe.docx',
      );
      expect(result.isValid, isFalse);
      expect(result.errors.first.code, 'UNSAFE_XML_DTD');
    });

    test('sanitizes uploaded filenames safely', () {
      final safe = TemplateStorageService.sanitizeFileName(
        '../../carpeta/Oficio 2027 (final)?.docx',
        extension: '.docx',
      );
      expect(safe.contains('..'), isFalse);
      expect(safe.contains('/'), isFalse);
      expect(safe.contains('\\'), isFalse);
      expect(safe.endsWith('.docx'), isTrue);
    });
  });

  group('Token replacement & real generation with custom template', () {
    test('replaces split-run placeholders and escapes XML special chars safely',
        () {
      final replaced = DocxTemplateService.replaceTokensInXml(
        xmlContent: _validCustomDocXml,
        replacements: const {
          '{{DIRECTOR}}': 'DR. "JOSÉ" & <MARÍA> O\'CONNOR',
          '{{FECHA}}': 'Cd. Madero, 12/diciembre/2026',
          '{{LEMA}}': 'Año de la Ciencia & Tecnología',
        },
      );

      // Output MUST remain valid well-formed XML
      final parsed = XmlDocument.parse(replaced);
      final text = parsed.findAllElements('w:t').map((e) => e.innerText).join(' ');
      expect(text, contains('DR. "JOSÉ" & <MARÍA> O\'CONNOR'));
      expect(text, contains('Cd. Madero, 12/diciembre/2026'));
      expect(text, contains('Año de la Ciencia & Tecnología'));
      expect(text, isNot(contains('{{DIRECTOR}}')));
      expect(text, isNot(contains('{{FECHA}}')));
    });

    test(
        'custom valid template is really used by WordInventoryExporter.generateDocx and preserved when an invalid upload fails',
        () async {
      final customBytes = _buildMinimalDocx(
        documentXml: _validCustomDocXml,
        headerXml:
            '<w:hdr xmlns:w="http://schemas.openxmlformats.org/wordprocessingml/2006/main">'
            '<w:p><w:r><w:t>MEMBRETE PERSONALIZADO - {{DEPARTAMENTO}}</w:t></w:r></w:p>'
            '</w:hdr>',
      );

      final saved = await InstitutionalSettings.instance.setCustomWordTemplate(
        customBytes,
        'plantilla_oficial_custom.docx',
      );
      expect(saved.isCustom, isTrue);

      // Attempting to upload an invalid file MUST throw and keep previous intact
      await expectLater(
        InstitutionalSettings.instance.setCustomWordTemplate(
          Uint8List.fromList(utf8.encode('corrupt')),
          'rota.docx',
        ),
        throwsA(isA<TemplateOperationException>()),
      );
      expect(
        InstitutionalSettings.instance.customWordName,
        'plantilla_oficial_custom.docx',
      );

      final generated = await WordInventoryExporter.generateDocx(
        items: [
          InventoryItem(
            id: '1',
            material: 'PLA',
            color: 'Rojo',
            stockActual: 1000,
            stockInicial: 1000,
          ),
        ],
        config: WordInventoryReportConfig(
          date: DateTime(2026, 12, 12),
          oficioNo: 'OFICIO No.: P. 9999/2026',
          directorName: 'ING. PRUEBA & ASOCIADOS',
          encargadoName: 'DRA. LUNA PÉREZ',
          department: 'Lab. Impresión 3D',
          lema: 'Lema Personalizado 2026',
        ),
      );

      final outArchive = ZipDecoder().decodeBytes(generated);
      final docXml = utf8.decode(
        outArchive.files
            .singleWhere((f) => f.name == 'word/document.xml')
            .content as List<int>,
      );
      final hdrXml = utf8.decode(
        outArchive.files
            .singleWhere((f) => f.name == 'word/header1.xml')
            .content as List<int>,
      );

      expect(docXml, contains('ING. PRUEBA &amp; ASOCIADOS'));
      expect(docXml, contains('DRA. LUNA PÉREZ'));
      expect(docXml, contains('Lema Personalizado 2026'));
      expect(hdrXml, contains('MEMBRETE PERSONALIZADO - Lab. Impresión 3D'));
    });
  });

  group('TemplatesPanel widget tests', () {
    testWidgets('renders dedicated panel with realistic preview on wide screen without overflow',
        (tester) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        const MaterialApp(
          home: TemplatesPanel(isPinned: true),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Plantillas de Oficios'), findsOneWidget);
      expect(
        find.byKey(const ValueKey('templates_realistic_word_paper')),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);

      // Navigate to Autoridades tab and edit live preview
      await tester.tap(find.text('Autoridades'));
      await tester.pumpAndSettle();
      await tester.enterText(
          find.byType(TextField).first, 'DIRECTOR DE PRUEBA');
      await tester.pump();
      expect(find.text('DIRECTOR DE PRUEBA'), findsWidgets);
      expect(tester.takeException(), isNull);

      // Navigate to Marcadores tab
      await tester.tap(find.text('Marcadores'));
      await tester.pumpAndSettle();
      expect(find.text('{{DIRECTOR}}'), findsOneWidget);
      expect(tester.takeException(), isNull);

      // Switch to Pedido de Materiales (.docx)
      await tester.tap(find.byKey(const ValueKey('template_kind_orderWord')));
      await tester.pumpAndSettle();
      expect(find.text('Material y Filamentos solicitados'), findsOneWidget);
      expect(find.text('Insumos y Consumibles solicitados'), findsOneWidget);
      expect(tester.takeException(), isNull);

      // Switch to Control CMI (.xlsx) and verify editable Datos del libro & Columnas
      await tester.tap(find.byKey(const ValueKey('template_kind_controlExcel')));
      await tester.pumpAndSettle();
      expect(find.text('Datos del libro'), findsOneWidget);
      expect(find.text('Columnas'), findsOneWidget);
      expect(find.byKey(const ValueKey('templates_excel_preview')),
          findsOneWidget);
      await tester.tap(find.text('Datos del libro'));
      await tester.pumpAndSettle();
      expect(find.text('ENCABEZADOS DEL LIBRO EXCEL (CMI)'), findsOneWidget);
      await tester.tap(find.text('Columnas'));
      await tester.pumpAndSettle();
      expect(find.text('Consumo de Material (g)'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('stacks cleanly on narrower width without overflow',
        (tester) async {
      tester.view.physicalSize = const Size(720, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        const MaterialApp(
          home: TemplatesPanel(isPinned: true),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Plantillas de Oficios'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}

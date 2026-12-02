import 'dart:convert';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:silm/institutional_settings.dart';
import 'package:silm/models.dart';
import 'package:silm/word_inventory_exporter.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  SharedPreferences.setMockInitialValues({});

  test('Word report uses the repaired reference template and shared rows',
      () async {
    final preferences = await SharedPreferences.getInstance();
    await preferences.setString(
      'inst_custom_word_path',
      File('assets/silm_icon.png').absolute.path,
    );
    addTearDown(() async {
      await preferences.remove('inst_custom_word_path');
      InstitutionalSettings.instance.customWordPath = null;
      InstitutionalSettings.instance.customWordName = null;
    });

    final items = [
      InventoryItem(
        id: 'sealed-1',
        material: 'PLA',
        color: 'Blanco',
        stockActual: 1000,
        stockInicial: 1000,
      ),
      InventoryItem(
        id: 'sealed-2',
        material: 'PLA',
        color: 'Blanco',
        stockActual: 1000,
        stockInicial: 1000,
      ),
      InventoryItem(
        id: 'used',
        material: 'PETG',
        color: 'Azul',
        stockActual: 425.6,
        stockInicial: 1000,
        brand: 'FUTUR3D',
        enUso: true,
        location: 'Estante B',
      ),
    ];

    final bytes = await WordInventoryExporter.generateDocx(
      items: items,
      config: WordInventoryReportConfig(
        date: DateTime(2027, 9, 22),
        oficioNo: 'OFICIO No.: P. 0042/2027',
      ),
    );
    final archive = ZipDecoder().decodeBytes(bytes);
    final templateData = await rootBundle.load(
      InstitutionalSettings.inventoryWordTemplateAsset,
    );
    final templateArchive =
        ZipDecoder().decodeBytes(templateData.buffer.asUint8List());
    final templateDocument = utf8.decode(
      templateArchive.files
          .singleWhere((file) => file.name == 'word/document.xml')
          .content as List<int>,
    );
    final document =
        archive.files.singleWhere((file) => file.name == 'word/document.xml');
    final xml = utf8.decode(document.content as List<int>);

    expect(RegExp(r'<w:tbl(?:\s|>)').allMatches(xml), hasLength(2));
    expect(xml, contains('Material sellado'));
    expect(xml, contains('Material en uso'));
    expect(xml, contains('OFICIO No.: P. 0042/2027'));
    expect(xml, contains('2 KG.'));
    expect(xml, contains('PLA BLANCO'));
    expect(xml, isNot(contains('PLA BLANCO +')));
    expect(xml, contains('426 G DE PETG AZUL (MARCA:FUTUR3D)'));
    expect(xml, isNot(contains('200 G DE PLA+ BLANCO')));
    expect(xml, contains('Ciudad Madero, Tamaulipas, 22/septiembre/2027'));
    final originalTables = RegExp(r'<w:tbl(?:[\s\S]*?)<\/w:tbl>')
        .allMatches(templateDocument)
        .map((match) => match.group(0)!)
        .toList();
    final generatedTables = RegExp(r'<w:tbl(?:[\s\S]*?)<\/w:tbl>')
        .allMatches(xml)
        .map((match) => match.group(0)!)
        .toList();
    List<String> paragraphProperties(String row) {
      return RegExp(r'<w:pPr(?:\s[^>]*)?>[\s\S]*?</w:pPr>')
          .allMatches(row)
          .map((match) => match.group(0)!)
          .toList();
    }

    for (var tableIndex = 0; tableIndex < 2; tableIndex++) {
      final originalDataRow = RegExp(r'<w:tr(?:[\s\S]*?)<\/w:tr>')
          .allMatches(originalTables[tableIndex])
          .elementAt(1)
          .group(0)!;
      final generatedDataRow = RegExp(r'<w:tr(?:[\s\S]*?)<\/w:tr>')
          .allMatches(generatedTables[tableIndex])
          .elementAt(1)
          .group(0)!;

      expect(
        paragraphProperties(generatedDataRow),
        paragraphProperties(originalDataRow),
      );
      expect(generatedDataRow, isNot(contains('w14:paraId')));
    }
    expect(
        archive.files.any((file) => file.name == 'word/header1.xml'), isTrue);
    for (final part in ['word/header1.xml', 'word/footer1.xml']) {
      final originalPart =
          templateArchive.files.singleWhere((file) => file.name == part);
      final generatedPart =
          archive.files.singleWhere((file) => file.name == part);
      expect(generatedPart.content, equals(originalPart.content));
    }
    for (final image in templateArchive.files.where(
      (file) => file.name.startsWith('word/media/'),
    )) {
      final generatedImage =
          archive.files.singleWhere((file) => file.name == image.name);
      expect(generatedImage.content, equals(image.content));
    }
  });

  test('empty report sections contain the official empty-state rows', () {
    final rows = WordInventoryExporter.buildInventoryReportRows([]);

    expect(
        rows.sealed.single.descripcion, 'SIN MATERIAL SELLADO EN INVENTARIO');
    expect(rows.inUse.single.descripcion, 'SIN MATERIAL EN USO ACTUALMENTE');
  });
}

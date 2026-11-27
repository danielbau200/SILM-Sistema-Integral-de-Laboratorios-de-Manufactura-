import 'dart:convert';

import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:silm/models.dart';
import 'package:silm/word_inventory_exporter.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  SharedPreferences.setMockInitialValues({});

  test('Word report preserves the institutional template and shared rows',
      () async {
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
    final document =
        archive.files.singleWhere((file) => file.name == 'word/document.xml');
    final xml = utf8.decode(document.content as List<int>);

    expect(RegExp(r'<w:tbl(?:\s|>)').allMatches(xml), hasLength(2));
    expect(xml, contains('Material sellado'));
    expect(xml, contains('Material en uso'));
    expect(xml, contains('OFICIO No.: P. 0042/2027'));
    expect(xml, contains('2 KG.'));
    expect(xml, contains('PLA BLANCO'));
    expect(xml, contains('426 G DE PETG AZUL (MARCA:FUTUR3D)'));
    expect(xml, contains('Ciudad Madero, Tamaulipas, 22/septiembre/2027'));
    expect(
        archive.files.any((file) => file.name == 'word/header1.xml'), isTrue);
  });

  test('empty report sections contain the official empty-state rows', () {
    final rows = WordInventoryExporter.buildInventoryReportRows([]);

    expect(
        rows.sealed.single.descripcion, 'SIN MATERIAL SELLADO EN INVENTARIO');
    expect(rows.inUse.single.descripcion, 'SIN MATERIAL EN USO ACTUALMENTE');
  });
}

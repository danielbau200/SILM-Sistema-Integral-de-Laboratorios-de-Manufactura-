import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:xml/xml.dart';

import '../models.dart';

/// Pure-OOXML `.xlsx` exporter that preserves the original workbook's
/// embedded images (`xl/media/*`), drawings (`xl/drawings/*`), styles,
/// borders, column widths, and header rows while populating filtered prints.
class XlsxTemplateExporter {
  const XlsxTemplateExporter._();

  static const List<String> _colLetters = [
    'B',
    'C',
    'D',
    'E',
    'F',
    'G',
    'H',
    'I',
    'J',
    'K',
    'L',
  ];

  static String formatPrintMaterials(PrintRecord r) {
    return r.materials.map((m) {
      final totalGrams = m.grams * r.cantidad;
      final grStr = (totalGrams == totalGrams.roundToDouble())
          ? totalGrams.toStringAsFixed(0)
          : totalGrams.toStringAsFixed(2);
      final cName = (m.colorName != null && m.colorName!.trim().isNotEmpty)
          ? m.colorName!.trim()
          : '';
      final mType = m.type.trim();
      final finishStr = (m.finish != null && m.finish!.trim().isNotEmpty)
          ? m.finish!.trim()
          : '';
      final brandStr = (m.brand != null && m.brand!.trim().isNotEmpty)
          ? m.brand!.trim()
          : '';
      final descParts = [
        mType,
        if (finishStr.isNotEmpty) finishStr,
        if (cName.isNotEmpty) cName,
        if (brandStr.isNotEmpty) brandStr,
      ];
      return '${grStr}g de ${descParts.join(' ')}';
    }).join(', ');
  }

  /// Generates an `.xlsx` workbook from [templateBytes] preserving all images,
  /// drawings, styles, and header text, and populating [prints] from row 9.
  static Uint8List generateFromTemplate({
    required Uint8List templateBytes,
    required List<PrintRecord> prints,
    required String department,
    required String labName,
    String? sheetName,
  }) {
    final archive = ZipDecoder().decodeBytes(templateBytes);

    ArchiveFile? sheetFile;
    ArchiveFile? workbookFile;
    for (final f in archive.files) {
      if (f.name == 'xl/worksheets/sheet1.xml') sheetFile = f;
      if (f.name == 'xl/workbook.xml') workbookFile = f;
    }
    if (sheetFile == null || workbookFile == null) {
      throw const FormatException(
          'La plantilla Excel no contiene xl/worksheets/sheet1.xml o xl/workbook.xml.');
    }

    // 1. Update sheet1.xml preserving rows 1..8 (headers, styles, drawing ref)
    final sheetXml = utf8.decode(sheetFile.content as List<int>);
    final sheetDoc = XmlDocument.parse(sheetXml);
    final sheetData = sheetDoc.findAllElements('sheetData').firstOrNull;
    if (sheetData == null) {
      throw const FormatException(
          'La hoja de cálculo no contiene el nodo <sheetData>.');
    }

    // Capture template styles from row 9 (data row template) if present
    final row9 = sheetData.children.whereType<XmlElement>().firstWhere(
          (el) => el.name.local == 'row' && el.getAttribute('r') == '9',
          orElse: () => XmlElement(XmlName('row')),
        );
    final templateStyles = <String, String>{};
    for (final c in row9.children.whereType<XmlElement>()) {
      if (c.name.local != 'c') continue;
      final ref = c.getAttribute('r') ?? '';
      final col = ref.replaceAll(RegExp(r'\d+'), '');
      final style = c.getAttribute('s');
      if (col.isNotEmpty && style != null) {
        // Column C in row 9 might use date-serial format; use text style from D9
        // for formatted dd/MM/yyyy strings so Excel doesn't show ### or raw numbers.
        templateStyles[col] = style;
      }
    }
    final defaultTextStyle = templateStyles['D'] ?? templateStyles['B'] ?? '5';
    final row9Height = row9.getAttribute('ht') ?? '29.1';

    // Update B5 (department) and B6 (labName) inline while preserving styles
    _setInlineCellInSheetData(
      sheetData: sheetData,
      rowNum: 5,
      cellRef: 'B5',
      value: department,
      fallbackStyle: '3',
    );
    _setInlineCellInSheetData(
      sheetData: sheetData,
      rowNum: 6,
      cellRef: 'B6',
      value: labName,
      fallbackStyle: '3',
    );

    // Remove all existing data rows >= 9
    sheetData.children.removeWhere((node) {
      if (node is! XmlElement || node.name.local != 'row') return false;
      final r = int.tryParse(node.getAttribute('r') ?? '') ?? 0;
      return r >= 9;
    });

    // Insert filtered prints starting at row 9
    for (var i = 0; i < prints.length; i++) {
      final record = prints[i];
      final rowNum = 9 + i;
      final dt = DateTime.fromMillisecondsSinceEpoch(record.date);
      final fechaStr =
          '${dt.day.toString().padLeft(2, '0')}/${dt.month.toString().padLeft(2, '0')}/${dt.year}';
      final folio = 'CMI-${(i + 1).toString().padLeft(3, '0')}';
      final proyecto = (record.projectName != null &&
              record.projectName!.trim().isNotEmpty)
          ? record.projectName!.trim()
          : record.figureCategory;

      final values = [
        folio,
        fechaStr,
        record.requesterType ?? '',
        record.requesterName ?? '',
        record.requesterId ?? '',
        proyecto,
        record.pieceType,
        record.printerName ?? '',
        record.printTime ?? '',
        formatPrintMaterials(record),
        record.notes ?? '',
      ];

      final rowEl = XmlElement(
        XmlName('row'),
        [
          XmlAttribute(XmlName('r'), '$rowNum'),
          XmlAttribute(XmlName('spans'), '2:12'),
          XmlAttribute(XmlName('ht'), row9Height),
          XmlAttribute(XmlName('customHeight'), '1'),
        ],
        [
          for (var c = 0; c < _colLetters.length; c++)
            _buildInlineStringCell(
              ref: '${_colLetters[c]}$rowNum',
              value: values[c],
              style: _colLetters[c] == 'C'
                  ? defaultTextStyle
                  : (templateStyles[_colLetters[c]] ?? defaultTextStyle),
            ),
        ],
      );
      sheetData.children.add(rowEl);
    }

    final lastRow = prints.isEmpty ? 9 : 8 + prints.length;
    final dimEl = sheetDoc.findAllElements('dimension').firstOrNull;
    dimEl?.setAttribute('ref', 'A1:L$lastRow');
    final sheetViewEl = sheetDoc.findAllElements('sheetView').firstOrNull;
    if (sheetViewEl?.getAttribute('topLeftCell') != null) {
      sheetViewEl!.setAttribute('topLeftCell', 'A1');
    }
    final autoFilterEl = sheetDoc.findAllElements('autoFilter').firstOrNull;
    autoFilterEl?.setAttribute('ref', 'B8:L$lastRow');

    final updatedSheetBytes =
        utf8.encode(sheetDoc.toXmlString(pretty: false));

    // 2. Optionally update sheet name in xl/workbook.xml
    Uint8List? updatedWorkbookBytes;
    final cleanSheetName = (sheetName ?? '').trim();
    if (cleanSheetName.isNotEmpty) {
      final safeName = cleanSheetName
          .replaceAll(RegExp(r'[\[\]:*?/\\]'), ' ')
          .trim();
      final truncated =
          safeName.length > 31 ? safeName.substring(0, 31) : safeName;
      if (truncated.isNotEmpty) {
        final wbXml = utf8.decode(workbookFile.content as List<int>);
        final wbDoc = XmlDocument.parse(wbXml);
        final firstSheet = wbDoc.findAllElements('sheet').firstOrNull;
        final oldName = firstSheet?.getAttribute('name');
        firstSheet?.setAttribute('name', truncated);

        if (oldName != null) {
          for (final def in wbDoc.findAllElements('definedName')) {
            if (def.getAttribute('name') == '_xlnm._FilterDatabase') {
              def.children
                ..clear()
                ..add(XmlText("'$truncated'!\$B\$8:\$L\$$lastRow"));
            }
          }
        }
        updatedWorkbookBytes =
            Uint8List.fromList(utf8.encode(wbDoc.toXmlString(pretty: false)));
      }
    }

    // 3. Re-package archive preserving ALL media, drawings, styles, and rels
    final newArchive = Archive();
    for (final f in archive.files) {
      if (f.name == 'xl/worksheets/sheet1.xml') {
        newArchive.addFile(
            ArchiveFile(f.name, updatedSheetBytes.length, updatedSheetBytes));
      } else if (updatedWorkbookBytes != null &&
          f.name == 'xl/workbook.xml') {
        newArchive.addFile(ArchiveFile(
            f.name, updatedWorkbookBytes.length, updatedWorkbookBytes));
      } else {
        newArchive.addFile(ArchiveFile(f.name, f.size, f.content));
      }
    }

    final encoded = ZipEncoder().encode(newArchive);
    if (encoded == null) {
      throw StateError('No se pudo generar el archivo Excel .xlsx.');
    }
    return Uint8List.fromList(encoded);
  }

  static void _setInlineCellInSheetData({
    required XmlElement sheetData,
    required int rowNum,
    required String cellRef,
    required String value,
    required String fallbackStyle,
  }) {
    final rowEl = sheetData.children.whereType<XmlElement>().firstWhere(
          (el) => el.name.local == 'row' && el.getAttribute('r') == '$rowNum',
          orElse: () {
            final created = XmlElement(
              XmlName('row'),
              [XmlAttribute(XmlName('r'), '$rowNum')],
            );
            sheetData.children.add(created);
            return created;
          },
        );

    final existingCell = rowEl.children.whereType<XmlElement>().firstWhere(
          (el) => el.name.local == 'c' && el.getAttribute('r') == cellRef,
          orElse: () => XmlElement(XmlName('c')),
        );

    final style = existingCell.getAttribute('s') ?? fallbackStyle;
    final replacement = _buildInlineStringCell(
      ref: cellRef,
      value: value,
      style: style,
    );

    final idx = rowEl.children.indexOf(existingCell);
    if (idx >= 0) {
      rowEl.children[idx] = replacement;
    } else {
      rowEl.children.add(replacement);
    }
  }

  static XmlElement _buildInlineStringCell({
    required String ref,
    required String value,
    required String style,
  }) {
    final tEl = XmlElement(XmlName('t'));
    if (value.startsWith(' ') || value.endsWith(' ')) {
      tEl.setAttribute('xml:space', 'preserve');
    }
    tEl.children.add(XmlText(value));
    return XmlElement(
      XmlName('c'),
      [
        XmlAttribute(XmlName('r'), ref),
        XmlAttribute(XmlName('s'), style),
        XmlAttribute(XmlName('t'), 'inlineStr'),
      ],
      [
        XmlElement(XmlName('is'), const [], [tEl]),
      ],
    );
  }
}

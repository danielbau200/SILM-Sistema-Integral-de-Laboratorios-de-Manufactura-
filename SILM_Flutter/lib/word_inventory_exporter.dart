import 'dart:convert';
import 'package:archive/archive.dart';
import 'package:flutter/services.dart';
import 'institutional_settings.dart';
import 'models.dart';

class WordInventoryReportConfig {
  final DateTime date;
  final String oficioNo;
  final String directorName;
  final String directorRole;
  final String remitenteName;
  final String remitenteRole;
  final String encargadoName;
  final String encargadoRole;
  final String ccp1;
  final String ccp2;

  const WordInventoryReportConfig({
    required this.date,
    this.oficioNo = '',
    this.directorName = 'JUAN DIONISIO CRUZ GUERRERO',
    this.directorRole = 'Director del Instituto Tecnológico de Ciudad Madero',
    this.remitenteName = 'Néstor Hilario Torres Campa',
    this.remitenteRole = 'Auxiliar administrativo',
    this.encargadoName = 'CÉSAR DAVID RIVERA TOSCANO',
    this.encargadoRole = 'ENCARGADO DEL DEPTO. DE ING. INDUSTRIAL',
    this.ccp1 = 'ccp. Archivo',
    this.ccp2 = 'ccp. Subdirección Académica',
  });
}

class InventoryReportRow {
  final String cantidad;
  final String ubicacion;
  final String descripcion;

  const InventoryReportRow({
    required this.cantidad,
    required this.ubicacion,
    required this.descripcion,
  });
}

class WordInventoryReportRows {
  final List<InventoryReportRow> sealed;
  final List<InventoryReportRow> inUse;

  const WordInventoryReportRows({
    required this.sealed,
    required this.inUse,
  });
}

class WordInventoryExporter {
  static const List<String> spanishMonths = [
    'enero',
    'febrero',
    'marzo',
    'abril',
    'mayo',
    'junio',
    'julio',
    'agosto',
    'septiembre',
    'octubre',
    'noviembre',
    'diciembre',
  ];

  static String _xmlEscape(String text) {
    return text
        .replaceAll('&', '&amp;')
        .replaceAll('<', '&lt;')
        .replaceAll('>', '&gt;')
        .replaceAll('"', '&quot;')
        .replaceAll("'", '&apos;');
  }

  static String _replaceCellText(String cellXml, String value) {
    var replaced = false;
    final updatedCell = cellXml.replaceAllMapped(
      RegExp(r'(<w:t(?:\s[^>]*)?>)[\s\S]*?</w:t>'),
      (match) {
        if (replaced) return '${match.group(1)}</w:t>';
        replaced = true;
        return '${match.group(1)}${_xmlEscape(value)}</w:t>';
      },
    );
    if (!replaced) {
      throw const FormatException(
        'La fila de la plantilla Word no contiene texto en una celda.',
      );
    }
    return updatedCell;
  }

  static String _buildInventoryRowXml({
    required String templateRowXml,
    required String cantidad,
    required String ubicacion,
    required String descripcion,
  }) {
    final values = <String?>[null, cantidad, ubicacion, descripcion];
    var cellIndex = 0;
    final rowXml = templateRowXml.replaceAllMapped(
      RegExp(r'<w:tc(?:\s[^>]*)?>[\s\S]*?</w:tc>'),
      (match) {
        final index = cellIndex++;
        if (index >= values.length) {
          throw const FormatException(
            'La fila de la plantilla Word contiene más columnas de las esperadas.',
          );
        }
        final value = values[index];
        if (value == null) return match.group(0)!;
        return _replaceCellText(match.group(0)!, value);
      },
    );
    if (cellIndex != values.length) {
      throw const FormatException(
        'La fila de la plantilla Word no contiene las cuatro columnas esperadas.',
      );
    }
    return rowXml.replaceAll(
      RegExp(r'\s+w14:(?:paraId|textId)="[^"]*"'),
      '',
    );
  }

  static String _buildRowXml({
    required int numId,
    required String cantidad,
    required String ubicacion,
    required String descripcion,
  }) {
    return '<w:tr>'
        '<w:trPr><w:trHeight w:val="340"/></w:trPr>'
        '<w:tc>'
        '<w:tcPr><w:tcBorders/><w:tcW w:w="846" w:type="dxa"/></w:tcPr>'
        '<w:p>'
        '<w:pPr>'
        '<w:numPr><w:ilvl w:val="0"/><w:numId w:val="$numId"/></w:numPr>'
        '<w:jc w:val="center"/>'
        '<w:rPr><w:rFonts w:ascii="Noto Sans" w:hAnsi="Noto Sans" w:cs="Noto Sans"/><w:sz w:val="16"/><w:szCs w:val="16"/></w:rPr>'
        '</w:pPr>'
        '<w:r>'
        '<w:rPr><w:rFonts w:ascii="Noto Sans" w:hAnsi="Noto Sans" w:cs="Noto Sans"/><w:sz w:val="16"/><w:szCs w:val="16"/></w:rPr>'
        '</w:r>'
        '</w:p>'
        '</w:tc>'
        '<w:tc>'
        '<w:tcPr><w:tcBorders/><w:tcW w:w="1276" w:type="dxa"/></w:tcPr>'
        '<w:p>'
        '<w:pPr>'
        '<w:jc w:val="center"/>'
        '<w:rPr><w:rFonts w:ascii="Noto Sans" w:hAnsi="Noto Sans" w:cs="Noto Sans"/><w:sz w:val="16"/><w:szCs w:val="16"/></w:rPr>'
        '</w:pPr>'
        '<w:r>'
        '<w:rPr><w:rFonts w:ascii="Noto Sans" w:hAnsi="Noto Sans" w:cs="Noto Sans"/><w:sz w:val="16"/><w:szCs w:val="16"/></w:rPr>'
        '<w:t xml:space="preserve">${_xmlEscape(cantidad)}</w:t>'
        '</w:r>'
        '</w:p>'
        '</w:tc>'
        '<w:tc>'
        '<w:tcPr><w:tcBorders/><w:tcW w:w="2409" w:type="dxa"/></w:tcPr>'
        '<w:p>'
        '<w:pPr>'
        '<w:jc w:val="center"/>'
        '<w:rPr><w:rFonts w:ascii="Noto Sans" w:hAnsi="Noto Sans" w:cs="Noto Sans"/><w:sz w:val="16"/><w:szCs w:val="16"/></w:rPr>'
        '</w:pPr>'
        '<w:r>'
        '<w:rPr><w:rFonts w:ascii="Noto Sans" w:hAnsi="Noto Sans" w:cs="Noto Sans"/><w:sz w:val="16"/><w:szCs w:val="16"/></w:rPr>'
        '<w:t xml:space="preserve">${_xmlEscape(ubicacion)}</w:t>'
        '</w:r>'
        '</w:p>'
        '</w:tc>'
        '<w:tc>'
        '<w:tcPr><w:tcBorders/><w:tcW w:w="5812" w:type="dxa"/></w:tcPr>'
        '<w:p>'
        '<w:pPr>'
        '<w:rPr><w:rFonts w:ascii="Noto Sans" w:hAnsi="Noto Sans" w:cs="Noto Sans"/><w:sz w:val="16"/><w:szCs w:val="16"/></w:rPr>'
        '</w:pPr>'
        '<w:r>'
        '<w:rPr><w:rFonts w:ascii="Noto Sans" w:hAnsi="Noto Sans" w:cs="Noto Sans"/><w:sz w:val="16"/><w:szCs w:val="16"/></w:rPr>'
        '<w:t xml:space="preserve">${_xmlEscape(descripcion)}</w:t>'
        '</w:r>'
        '</w:p>'
        '</w:tc>'
        '</w:tr>';
  }

  static String? _replaceParagraphText(
      String xml, String needle, String replacement) {
    final paragraphs =
        RegExp(r'<w:p(?:\s[^>]*)?>[\s\S]*?</w:p>').allMatches(xml);
    for (final paragraphMatch in paragraphs) {
      final paragraph = paragraphMatch.group(0)!;
      if (!paragraph.contains(needle)) continue;

      var replaced = false;
      final updatedParagraph = paragraph.replaceAllMapped(
        RegExp(r'(<w:t[^>]*>)([\s\S]*?)(</w:t>)'),
        (match) {
          final text = match.group(2)!;
          if (!replaced && text.contains(needle)) {
            replaced = true;
            final prefix = text.substring(0, text.indexOf(needle));
            return '${match.group(1)}${_xmlEscape('$prefix$replacement')}${match.group(3)}';
          }
          if (replaced) {
            return '${match.group(1)}${match.group(3)}';
          }
          return match.group(0)!;
        },
      );
      if (!replaced) return null;
      return xml.replaceRange(
          paragraphMatch.start, paragraphMatch.end, updatedParagraph);
    }
    return null;
  }

  static Future<Uint8List> _loadTemplateBytes() async {
    return InstitutionalSettings.instance.getWordTemplateBytes();
  }

  static Future<Uint8List> _loadInventoryTemplateBytes() async {
    final data =
        await rootBundle.load(InstitutionalSettings.inventoryWordTemplateAsset);
    return data.buffer.asUint8List();
  }

  static WordInventoryReportRows buildInventoryReportRows(
      List<InventoryItem> items) {
    final activeItems = items.where((i) => i.stockActual > 0.001).toList();
    final sealedItems = activeItems.where((i) => i.isSellado).toList();
    final inUseItems = activeItems.where((i) => i.isEnUso).toList();

    final sealedGroupMap = <String, List<InventoryItem>>{};
    for (final item in sealedItems) {
      final key =
          '${item.material.trim().toUpperCase()}__${item.color.trim().toUpperCase()}__${item.brand.trim().toUpperCase()}__${item.effectiveLocation.toUpperCase()}';
      sealedGroupMap.putIfAbsent(key, () => []).add(item);
    }

    final sealedRows = <InventoryReportRow>[];
    if (sealedGroupMap.isEmpty) {
      sealedRows.add(const InventoryReportRow(
        cantidad: '-',
        ubicacion: 'CMI',
        descripcion: 'SIN MATERIAL SELLADO EN INVENTARIO',
      ));
    } else {
      for (final entry in sealedGroupMap.entries) {
        final group = entry.value;
        final sample = group.first;
        final count = group.length;
        final totalGrams =
            group.fold<double>(0.0, (sum, i) => sum + i.stockActual);

        String cantidadStr;
        if (sample.stockInicial == 1000 && count >= 1) {
          cantidadStr = '$count KG.';
        } else if (totalGrams >= 1000 && totalGrams % 1000 == 0) {
          cantidadStr = '${(totalGrams / 1000).toInt()} KG.';
        } else if (count == 1 && totalGrams < 1000) {
          cantidadStr = '1 PZA.';
        } else {
          cantidadStr = '$count PZAS.';
        }

        var desc =
            '${sample.material.toUpperCase()} ${sample.color.toUpperCase()}';
        final brandClean = sample.brand.trim();
        final genericBrand = 'gen${String.fromCharCode(233)}rica';
        if (brandClean.isNotEmpty &&
            brandClean.toLowerCase() != genericBrand &&
            brandClean.toLowerCase() != 'generica') {
          desc =
              '${sample.material.toUpperCase()} ${brandClean.toUpperCase()} ${sample.color.toUpperCase()}';
        }
        final standardFinish = 'est${String.fromCharCode(225)}ndar';
        if (sample.finish.trim().isNotEmpty &&
            sample.finish.toLowerCase() != standardFinish &&
            sample.finish.toLowerCase() != 'estandar') {
          desc += ' (${sample.finish.toUpperCase()})';
        }
        if (sample.stockInicial < 1000 && count > 1) {
          desc = '${sample.stockInicial.toInt()} GRAMOS DE FILAMENTO $desc';
        }

        sealedRows.add(InventoryReportRow(
          cantidad: cantidadStr,
          ubicacion: sample.effectiveLocation,
          descripcion: desc,
        ));
      }
    }

    final inUseRows = <InventoryReportRow>[];
    if (inUseItems.isEmpty) {
      inUseRows.add(const InventoryReportRow(
        cantidad: '-',
        ubicacion: 'CMI',
        descripcion: 'SIN MATERIAL EN USO ACTUALMENTE',
      ));
    } else {
      for (final item in inUseItems) {
        final g = item.stockActual % 1 == 0
            ? item.stockActual.toInt().toString()
            : item.stockActual.toStringAsFixed(0);
        var desc =
            '$g G DE ${item.material.toUpperCase()} ${item.color.toUpperCase()}';
        final brandClean = item.brand.trim();
        final genericBrand = 'gen${String.fromCharCode(233)}rica';
        if (brandClean.isNotEmpty &&
            brandClean.toLowerCase() != genericBrand &&
            brandClean.toLowerCase() != 'generica') {
          desc += ' (MARCA:${brandClean.toUpperCase()})';
        }
        final standardFinish = 'est${String.fromCharCode(225)}ndar';
        if (item.finish.trim().isNotEmpty &&
            item.finish.toLowerCase() != standardFinish &&
            item.finish.toLowerCase() != 'estandar') {
          desc += ' [${item.finish.toUpperCase()}]';
        }

        inUseRows.add(InventoryReportRow(
          cantidad: '1 PZA.',
          ubicacion: item.effectiveLocation,
          descripcion: desc,
        ));
      }
    }

    return WordInventoryReportRows(
      sealed: List.unmodifiable(sealedRows),
      inUse: List.unmodifiable(inUseRows),
    );
  }

  /// Genera los bytes de un documento .docx oficial de inventario de laboratorio
  /// utilizando la plantilla institucional con encabezados, firmas y logos.
  static Future<List<int>> generateDocx({
    required List<InventoryItem> items,
    WordInventoryReportConfig? config,
  }) async {
    await InstitutionalSettings.instance.load();
    final inst = InstitutionalSettings.instance;

    final reportConfig = config ??
        WordInventoryReportConfig(
          date: DateTime.now(),
          directorName: inst.directorName,
          directorRole: inst.directorRole,
          remitenteName: inst.remitenteName,
          remitenteRole: inst.remitenteRole,
          encargadoName: inst.encargadoName,
          encargadoRole: inst.encargadoRole,
          ccp1: inst.ccp1,
          ccp2: inst.ccp2,
        );

    final templateBytes = await _loadInventoryTemplateBytes();
    final archive = ZipDecoder().decodeBytes(templateBytes);

    ArchiveFile? docXmlFile;
    for (final f in archive.files) {
      if (f.name == 'word/document.xml') {
        docXmlFile = f;
        break;
      }
    }

    if (docXmlFile == null) {
      throw StateError('Plantilla corrupta: no contiene "word/document.xml".');
    }

    var xml = utf8.decode(docXmlFile.content as List<int>);

    // 1. Fecha oficial
    final monthName = spanishMonths[reportConfig.date.month - 1];
    final dateStr =
        'Ciudad Madero, Tamaulipas, ${reportConfig.date.day}/$monthName/${reportConfig.date.year}';
    xml = _replaceParagraphText(xml, 'Ciudad Madero, Tamaulipas, ', dateStr) ??
        xml.replaceFirst(RegExp(r'Ciudad Madero, Tamaulipas, [^<]+'), dateStr);

    // 2. Número de Oficio
    final oficioFinal = reportConfig.oficioNo.trim().isNotEmpty
        ? reportConfig.oficioNo.trim()
        : 'OFICIO No.: P. XXXX/${reportConfig.date.year}';
    xml = _replaceParagraphText(xml, 'OFICIO No.: P. ', oficioFinal) ??
        xml.replaceFirst(RegExp(r'OFICIO No\.: [^<]+'), oficioFinal);

    // Reemplazo dinámico de autoridades y firmas oficiales
    if (reportConfig.directorName.isNotEmpty) {
      xml = xml.replaceAll(
          'JUAN DIONISIO CRUZ GUERRERO', _xmlEscape(reportConfig.directorName));
      xml =
          xml.replaceAll('{{DIRECTOR}}', _xmlEscape(reportConfig.directorName));
    }
    if (reportConfig.directorRole.isNotEmpty) {
      xml = xml.replaceAll(
          '{{DIRECTOR_CARGO}}', _xmlEscape(reportConfig.directorRole));
    }
    if (reportConfig.encargadoName.isNotEmpty) {
      xml = xml.replaceAll(
          'CÉSAR DAVID RIVERA TOSCANO', _xmlEscape(reportConfig.encargadoName));
      xml = xml.replaceAll(
          '{{ENCARGADO}}', _xmlEscape(reportConfig.encargadoName));
    }
    if (reportConfig.encargadoRole.isNotEmpty) {
      xml = xml.replaceAll(
          '{{ENCARGADO_CARGO}}', _xmlEscape(reportConfig.encargadoRole));
    }
    if (reportConfig.remitenteName.isNotEmpty) {
      xml = xml.replaceAll('Néstor Hilario Torres Campa',
          _xmlEscape(reportConfig.remitenteName));
      xml = xml.replaceAll(
          '{{REMITENTE}}', _xmlEscape(reportConfig.remitenteName));
    }
    if (reportConfig.remitenteRole.isNotEmpty) {
      xml = xml.replaceAll(
          '{{REMITENTE_CARGO}}', _xmlEscape(reportConfig.remitenteRole));
    }

    // 3. Separación de materiales en Sellado y En Uso
    final reportRows = buildInventoryReportRows(items);
    final tblMatches =
        RegExp(r'<w:tbl(?:[\s\S]*?)<\/w:tbl>').allMatches(xml).toList();
    if (tblMatches.length >= 2) {
      // Tabla 0 (Material sellado)
      final tbl0Xml = tblMatches[0].group(0)!;
      final rows0 =
          RegExp(r'<w:tr(?:[\s\S]*?)<\/w:tr>').allMatches(tbl0Xml).toList();
      if (rows0.length < 2) {
        throw const FormatException(
          'La tabla de material sellado no contiene una fila de ejemplo.',
        );
      }
      final firstRowMatch0 = rows0.first;
      final header0End = tbl0Xml.indexOf(firstRowMatch0.group(0)!) +
          firstRowMatch0.group(0)!.length;
      final tbl0Prefix = tbl0Xml.substring(0, header0End);
      final sealedRowsXml = reportRows.sealed
          .map((row) => _buildInventoryRowXml(
                templateRowXml: rows0[1].group(0)!,
                cantidad: row.cantidad,
                ubicacion: row.ubicacion,
                descripcion: row.descripcion,
              ))
          .toList();
      final newTbl0 = '$tbl0Prefix${sealedRowsXml.join()}</w:tbl>';

      // Tabla 1 (Material en uso)
      final tbl1Xml = tblMatches[1].group(0)!;
      final rows1 =
          RegExp(r'<w:tr(?:[\s\S]*?)<\/w:tr>').allMatches(tbl1Xml).toList();
      if (rows1.length < 2) {
        throw const FormatException(
          'La tabla de material en uso no contiene una fila de ejemplo.',
        );
      }
      final firstRowMatch1 = rows1.first;
      final header1End = tbl1Xml.indexOf(firstRowMatch1.group(0)!) +
          firstRowMatch1.group(0)!.length;
      final tbl1Prefix = tbl1Xml.substring(0, header1End);
      final inUseRowsXml = reportRows.inUse
          .map((row) => _buildInventoryRowXml(
                templateRowXml: rows1[1].group(0)!,
                cantidad: row.cantidad,
                ubicacion: row.ubicacion,
                descripcion: row.descripcion,
              ))
          .toList();
      final newTbl1 = '$tbl1Prefix${inUseRowsXml.join()}</w:tbl>';

      // Reemplazo de atrás hacia adelante para no alterar offsets
      xml = xml.substring(0, tblMatches[1].start) +
          newTbl1 +
          xml.substring(tblMatches[1].end);
      xml = xml.substring(0, tblMatches[0].start) +
          newTbl0 +
          xml.substring(tblMatches[0].end);
    }

    // 5. Re-empaquetar zip docx
    final newArchive = Archive();
    final newDocXmlBytes = utf8.encode(xml);
    for (final f in archive.files) {
      if (f.name == 'word/document.xml') {
        newArchive.addFile(
            ArchiveFile(f.name, newDocXmlBytes.length, newDocXmlBytes));
      } else {
        newArchive.addFile(ArchiveFile(f.name, f.size, f.content));
      }
    }

    final outBytes = ZipEncoder().encode(newArchive);
    if (outBytes == null) {
      throw StateError('Error al codificar el archivo Word .docx.');
    }
    return outBytes;
  }

  /// Genera un documento .docx oficial de Solicitud de Pedido de Materiales e Insumos
  /// utilizando la misma plantilla institucional con encabezados y autoridades oficiales.
  /// Adapta las dos tablas:
  ///   - Tabla 1: Materiales y Filamentos Solicitados
  ///   - Tabla 2: Insumos, Refacciones y Consumibles Solicitados
  static Future<List<int>> generateOrderRequestDocx({
    required List<MaterialOrderReportItem> materialOrders,
    required List<ConsumableOrderReportItem> consumableOrders,
    WordInventoryReportConfig? config,
    String? asuntoCustom,
  }) async {
    await InstitutionalSettings.instance.load();
    final inst = InstitutionalSettings.instance;

    final reportConfig = config ??
        WordInventoryReportConfig(
          date: DateTime.now(),
          directorName: inst.directorName,
          directorRole: inst.directorRole,
          remitenteName: inst.remitenteName,
          remitenteRole: inst.remitenteRole,
          encargadoName: inst.encargadoName,
          encargadoRole: inst.encargadoRole,
          ccp1: inst.ccp1,
          ccp2: inst.ccp2,
        );

    final templateBytes = await _loadTemplateBytes();
    final archive = ZipDecoder().decodeBytes(templateBytes);

    ArchiveFile? docXmlFile;
    for (final f in archive.files) {
      if (f.name == 'word/document.xml') {
        docXmlFile = f;
        break;
      }
    }

    if (docXmlFile == null) {
      throw StateError('Plantilla corrupta: no contiene "word/document.xml".');
    }

    var xml = utf8.decode(docXmlFile.content as List<int>);

    // 1. Fecha oficial
    final monthName = spanishMonths[reportConfig.date.month - 1];
    final dateStr =
        'Ciudad Madero, Tamaulipas, ${reportConfig.date.day}/$monthName/${reportConfig.date.year}';
    xml =
        xml.replaceFirst(RegExp(r'Ciudad Madero, Tamaulipas, [^<]+'), dateStr);

    // 2. Número de Oficio
    final oficioFinal = reportConfig.oficioNo.trim().isNotEmpty
        ? reportConfig.oficioNo.trim()
        : 'OFICIO No.: P. XXXX/${reportConfig.date.year}';
    xml = xml.replaceFirst(RegExp(r'OFICIO No\.: [^<]+'), oficioFinal);

    // 3. Asunto oficial
    final asuntoFinal =
        asuntoCustom ?? 'Solicitud de Materiales e Insumos para Laboratorio 3D';
    xml = xml.replaceFirst('El que se indica', _xmlEscape(asuntoFinal));

    // 4. Firmas y autoridades institucionales
    if (reportConfig.directorName.isNotEmpty) {
      xml = xml.replaceAll(
          'JUAN DIONISIO CRUZ GUERRERO', _xmlEscape(reportConfig.directorName));
      xml =
          xml.replaceAll('{{DIRECTOR}}', _xmlEscape(reportConfig.directorName));
    }
    if (reportConfig.directorRole.isNotEmpty) {
      xml = xml.replaceAll(
          '{{DIRECTOR_CARGO}}', _xmlEscape(reportConfig.directorRole));
    }
    if (reportConfig.encargadoName.isNotEmpty) {
      xml = xml.replaceAll(
          'CÉSAR DAVID RIVERA TOSCANO', _xmlEscape(reportConfig.encargadoName));
      xml = xml.replaceAll(
          '{{ENCARGADO}}', _xmlEscape(reportConfig.encargadoName));
    }
    if (reportConfig.encargadoRole.isNotEmpty) {
      xml = xml.replaceAll(
          '{{ENCARGADO_CARGO}}', _xmlEscape(reportConfig.encargadoRole));
    }
    if (reportConfig.remitenteName.isNotEmpty) {
      xml = xml.replaceAll('Néstor Hilario Torres Campa',
          _xmlEscape(reportConfig.remitenteName));
      xml = xml.replaceAll(
          '{{REMITENTE}}', _xmlEscape(reportConfig.remitenteName));
    }
    if (reportConfig.remitenteRole.isNotEmpty) {
      xml = xml.replaceAll(
          '{{REMITENTE_CARGO}}', _xmlEscape(reportConfig.remitenteRole));
    }

    // 5. Renombrar encabezados de sección
    // "Material sellado " -> "Material y Filamentos solicitados"
    // "Material en uso "  -> "Insumos y Consumibles solicitados"
    xml = xml.replaceFirst(
      RegExp(
          r'<w:p [^>]*>(?:(?!<w:p )[\s\S])*?<w:t[^>]*>Material sellado </w:t>[\s\S]*?</w:p>'),
      '<w:p><w:pPr><w:pStyle w:val="995" /><w:pBdr/><w:spacing w:line="276" w:lineRule="auto" /><w:ind /><w:jc w:val="both" /><w:rPr><w:rFonts w:ascii="Noto Sans" w:hAnsi="Noto Sans" w:cs="Noto Sans" /><w:b/><w:sz w:val="20" /><w:szCs w:val="20" /></w:rPr></w:pPr><w:r><w:rPr><w:rFonts w:ascii="Noto Sans" w:hAnsi="Noto Sans" w:cs="Noto Sans" /><w:b/><w:sz w:val="20" /><w:szCs w:val="20" /></w:rPr><w:t xml:space="preserve">Material y Filamentos solicitados</w:t></w:r></w:p>',
    );

    xml = xml.replaceFirst(
      RegExp(
          r'<w:p [^>]*>(?:(?!<w:p )[\s\S])*?<w:t[^>]*>Material en uso </w:t>[\s\S]*?</w:p>'),
      '<w:p><w:pPr><w:pStyle w:val="994" /><w:pBdr/><w:spacing w:line="276" w:lineRule="auto" /><w:ind /><w:rPr><w:rFonts w:ascii="Noto Sans" w:hAnsi="Noto Sans" w:cs="Noto Sans" /><w:b/><w:sz w:val="20" /><w:szCs w:val="20" /></w:rPr></w:pPr><w:r><w:rPr><w:rFonts w:ascii="Noto Sans" w:hAnsi="Noto Sans" w:cs="Noto Sans" /><w:b/><w:sz w:val="20" /><w:szCs w:val="20" /></w:rPr><w:t xml:space="preserve">Insumos y Consumibles solicitados</w:t></w:r></w:p>',
    );

    // --- TABLA 1: Filamentos / Carretes Solicitados ---
    final filamentRowsXml = <String>[];
    if (materialOrders.isEmpty) {
      filamentRowsXml.add(_buildRowXml(
        numId: 14,
        cantidad: '-',
        ubicacion: 'CMI',
        descripcion: 'NO SE SOLICITAN CARRETES DE FILAMENTO EN ESTE LOTE',
      ));
    } else {
      for (final order in materialOrders) {
        var cant = '1 PZA.';
        if (order.spoolGrams != null && order.spoolGrams! >= 1000) {
          final kg = order.spoolGrams! / 1000;
          cant = kg == kg.roundToDouble()
              ? '${kg.toInt()} KG.'
              : '${kg.toStringAsFixed(1)} KG.';
        } else if (order.spoolGrams != null && order.spoolGrams! > 0) {
          cant = '${order.spoolGrams!.toInt()} G';
        }

        var desc =
            '${order.material.toUpperCase()} ${order.color.toUpperCase()}';
        if (order.urgency.isNotEmpty) {
          desc += ' [URGENCIA: ${order.urgency.toUpperCase()}]';
        }
        if (order.urgencyDetails.trim().isNotEmpty) {
          desc += ' · ${order.urgencyDetails.trim()}';
        }

        filamentRowsXml.add(_buildRowXml(
          numId: 14,
          cantidad: cant,
          ubicacion: 'CMI',
          descripcion: desc,
        ));
      }
    }

    // --- TABLA 2: Insumos / Consumibles Solicitados ---
    final consumableRowsXml = <String>[];
    if (consumableOrders.isEmpty) {
      consumableRowsXml.add(_buildRowXml(
        numId: 12,
        cantidad: '-',
        ubicacion: 'CMI',
        descripcion: 'NO SE SOLICITAN INSUMOS NI CONSUMIBLES EN ESTE LOTE',
      ));
    } else {
      for (final item in consumableOrders) {
        var cant = item.quantity.trim().isNotEmpty
            ? item.quantity.trim().toUpperCase()
            : '1 PZA.';
        if (!cant.contains('KG') &&
            !cant.contains('PZA') &&
            !cant.contains('L') &&
            !cant.contains('G') &&
            RegExp(r'^\d+$').hasMatch(cant)) {
          cant = '$cant PZAS.';
        }

        var desc = item.name.toUpperCase();
        if (item.urgency.isNotEmpty) {
          desc += ' [URGENCIA: ${item.urgency.toUpperCase()}]';
        }
        if (item.urgencyDetails.trim().isNotEmpty) {
          desc += ' · ${item.urgencyDetails.trim()}';
        }

        consumableRowsXml.add(_buildRowXml(
          numId: 12,
          cantidad: cant,
          ubicacion: 'CMI',
          descripcion: desc,
        ));
      }
    }

    // 6. Inserción de filas en las 2 tablas en document.xml
    final tblMatches =
        RegExp(r'<w:tbl(?:[\s\S]*?)<\/w:tbl>').allMatches(xml).toList();
    if (tblMatches.length >= 2) {
      // Tabla 0 (Materiales)
      final tbl0Xml = tblMatches[0].group(0)!;
      final firstRowMatch0 =
          RegExp(r'<w:tr(?:[\s\S]*?)<\/w:tr>').firstMatch(tbl0Xml)!;
      final header0End = tbl0Xml.indexOf(firstRowMatch0.group(0)!) +
          firstRowMatch0.group(0)!.length;
      final tbl0Prefix = tbl0Xml.substring(0, header0End);
      final newTbl0 = '$tbl0Prefix${filamentRowsXml.join()}</w:tbl>';

      // Tabla 1 (Consumibles)
      final tbl1Xml = tblMatches[1].group(0)!;
      final firstRowMatch1 =
          RegExp(r'<w:tr(?:[\s\S]*?)<\/w:tr>').firstMatch(tbl1Xml)!;
      final header1End = tbl1Xml.indexOf(firstRowMatch1.group(0)!) +
          firstRowMatch1.group(0)!.length;
      final tbl1Prefix = tbl1Xml.substring(0, header1End);
      final newTbl1 = '$tbl1Prefix${consumableRowsXml.join()}</w:tbl>';

      // Reemplazo de atrás hacia adelante
      xml = xml.substring(0, tblMatches[1].start) +
          newTbl1 +
          xml.substring(tblMatches[1].end);
      xml = xml.substring(0, tblMatches[0].start) +
          newTbl0 +
          xml.substring(tblMatches[0].end);
    }

    // 7. Re-empaquetar archivo Word .docx
    final newArchive = Archive();
    final newDocXmlBytes = utf8.encode(xml);
    for (final f in archive.files) {
      if (f.name == 'word/document.xml') {
        newArchive.addFile(
            ArchiveFile(f.name, newDocXmlBytes.length, newDocXmlBytes));
      } else {
        newArchive.addFile(ArchiveFile(f.name, f.size, f.content));
      }
    }

    final outBytes = ZipEncoder().encode(newArchive);
    if (outBytes == null) {
      throw StateError(
          'Error al codificar el archivo Word .docx de solicitud.');
    }
    return outBytes;
  }
}

class MaterialOrderReportItem {
  final String material;
  final String color;
  final double? spoolGrams;
  final String urgency;
  final String urgencyDetails;
  final double cost;

  const MaterialOrderReportItem({
    required this.material,
    required this.color,
    this.spoolGrams,
    required this.urgency,
    required this.urgencyDetails,
    required this.cost,
  });
}

class ConsumableOrderReportItem {
  final String name;
  final String quantity;
  final String urgency;
  final String urgencyDetails;
  final double cost;

  const ConsumableOrderReportItem({
    required this.name,
    required this.quantity,
    required this.urgency,
    required this.urgencyDetails,
    required this.cost,
  });
}

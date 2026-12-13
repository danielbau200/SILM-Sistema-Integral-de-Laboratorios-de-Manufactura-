import 'dart:convert';

import 'package:archive/archive.dart';
import 'package:flutter/foundation.dart';
import 'package:xml/xml.dart';

import 'template_models.dart';

/// Security validator, OOXML inspector, and single-source-of-truth `.docx`
/// token replacement engine.
class DocxTemplateService {
  const DocxTemplateService._();

  static const Set<String> _requiredOoxmlEntries = {
    '[Content_Types].xml',
    '_rels/.rels',
    'word/document.xml',
  };

  static const Set<String> _previewImageExtensions = {
    '.png',
    '.jpg',
    '.jpeg',
    '.gif',
    '.webp',
  };

  /// Known legacy literal markers present in the original ITCM templates.
  static const Map<String, String> legacyFieldLabels = {
    TemplateConstants.defaultDirectorName: '{{DIRECTOR}}',
    TemplateConstants.defaultDirectorRole: '{{DIRECTOR_CARGO}}',
    TemplateConstants.defaultEncargadoName: '{{ENCARGADO}}',
    TemplateConstants.defaultEncargadoRole: '{{ENCARGADO_CARGO}}',
    TemplateConstants.defaultRemitenteName: '{{REMITENTE}}',
    TemplateConstants.defaultRemitenteRole: '{{REMITENTE_CARGO}}',
    TemplateConstants.defaultDepartment: '{{DEPARTAMENTO}}',
    'Ciudad Madero, Tamaulipas, ': '{{FECHA}}',
    'OFICIO No.: P. ': '{{OFICIO_NO}}',
  };

  /// Escapes plain text safely for XML content nodes.
  static String xmlEscape(String text) {
    return text
        .replaceAll('&', '&amp;')
        .replaceAll('<', '&lt;')
        .replaceAll('>', '&gt;')
        .replaceAll('"', '&quot;')
        .replaceAll("'", '&apos;');
  }

  /// Verifies ZIP magic bytes (`PK\x03\x04`, `PK\x05\x06`, or `PK\x07\x08`).
  static bool hasZipSignature(Uint8List bytes) {
    if (bytes.length < 4) return false;
    return bytes[0] == 0x50 &&
        bytes[1] == 0x4B &&
        ((bytes[2] == 0x03 && bytes[3] == 0x04) ||
            (bytes[2] == 0x05 && bytes[3] == 0x06) ||
            (bytes[2] == 0x07 && bytes[3] == 0x08));
  }

  /// Rejects path traversal, absolute paths, backslashes, null bytes, or drive prefixes.
  static bool isSafeArchiveEntryPath(String name) {
    if (name.isEmpty) return false;
    if (name.contains('\x00')) return false;
    if (name.startsWith('/') || name.startsWith('\\')) return false;
    if (name.contains('\\')) return false;
    if (RegExp(r'^[a-zA-Z]:').hasMatch(name)) return false;

    final segments = name.split('/');
    for (final segment in segments) {
      if (segment == '..') return false;
    }
    return true;
  }

  /// Checks whether an XML string contains dangerous DTD/ENTITY declarations.
  static bool containsUnsafeXmlDeclaration(String xmlText) {
    final lower = xmlText.toLowerCase();
    return lower.contains('<!entity') || lower.contains('<!doctype');
  }

  /// Validates and inspects a candidate `.docx` file thoroughly.
  ///
  /// Never throws on malformed input; instead returns a structured
  /// [TemplateValidationResult] containing actionable Spanish errors/warnings.
  static TemplateValidationResult validateAndInspectDocx(
    Uint8List bytes, {
    String? fileName,
  }) {
    final issues = <TemplateValidationIssue>[];

    // 1. Empty check
    if (bytes.isEmpty) {
      issues.add(const TemplateValidationIssue(
        severity: TemplateIssueSeverity.error,
        code: 'EMPTY_FILE',
        title: 'El archivo está vacío',
        detail: 'El archivo seleccionado no contiene datos (0 bytes).',
        suggestion:
            'Verifica que el documento se haya guardado correctamente en Word antes de subirlo.',
      ));
      return TemplateValidationResult(isValid: false, issues: issues);
    }

    // 2. Compressed size limit
    if (bytes.length > TemplateSecurityLimits.maxCompressedBytes) {
      final sizeMb = (bytes.length / (1024 * 1024)).toStringAsFixed(1);
      final limitMb =
          (TemplateSecurityLimits.maxCompressedBytes / (1024 * 1024))
              .toStringAsFixed(0);
      issues.add(TemplateValidationIssue(
        severity: TemplateIssueSeverity.error,
        code: 'FILE_TOO_LARGE',
        title: 'El archivo supera el tamaño máximo permitido',
        detail: 'El archivo pesa $sizeMb MB y el límite seguro es $limitMb MB.',
        suggestion:
            'Comprime las imágenes incrustadas en Word o elimina elementos innecesarios.',
      ));
      return TemplateValidationResult(isValid: false, issues: issues);
    }

    // 3. Binary ZIP signature check (not just file extension)
    if (!hasZipSignature(bytes)) {
      final display = fileName != null && fileName.isNotEmpty
          ? '"$fileName"'
          : 'El archivo';
      issues.add(TemplateValidationIssue(
        severity: TemplateIssueSeverity.error,
        code: 'INVALID_ZIP_SIGNATURE',
        title: 'El archivo no es un documento Word (.docx) auténtico',
        detail:
            '$display no tiene una firma binaria ZIP/OOXML válida. Puede ser un archivo renombrado (como PDF, PNG, DOC antiguo o texto).',
        suggestion:
            'Ábrelo en Microsoft Word o LibreOffice Writer y guárdalo con formato "Documento de Word (*.docx)".',
      ));
      return TemplateValidationResult(isValid: false, issues: issues);
    }

    // 4. Decode ZIP archive safely
    Archive archive;
    try {
      archive = ZipDecoder().decodeBytes(bytes, verify: true);
    } catch (e) {
      debugPrint('DocxTemplateService: ZIP decode failed: $e');
      issues.add(const TemplateValidationIssue(
        severity: TemplateIssueSeverity.error,
        code: 'CORRUPT_ARCHIVE',
        title: 'El archivo .docx está dañado o corrupto',
        detail:
            'No fue posible descomprimir la estructura interna del documento.',
        suggestion:
            'Vuelve a exportar o descargar la plantilla original y verifica que pueda abrirse en Word.',
      ));
      return TemplateValidationResult(isValid: false, issues: issues);
    }

    // 5. Entry count limit
    if (archive.files.length > TemplateSecurityLimits.maxEntryCount) {
      issues.add(TemplateValidationIssue(
        severity: TemplateIssueSeverity.error,
        code: 'TOO_MANY_ENTRIES',
        title: 'Demasiados elementos internos en el archivo',
        detail:
            'El archivo contiene ${archive.files.length} entradas (límite seguro: ${TemplateSecurityLimits.maxEntryCount}).',
        suggestion:
            'Usa una plantilla limpia de Word sin archivos incrustados excesivos.',
      ));
      return TemplateValidationResult(isValid: false, issues: issues);
    }

    // 6. Path traversal & Zip Bomb checks across every entry
    int totalUncompressed = 0;
    final entryMap = <String, ArchiveFile>{};

    for (final file in archive.files) {
      if (!isSafeArchiveEntryPath(file.name)) {
        issues.add(TemplateValidationIssue(
          severity: TemplateIssueSeverity.error,
          code: 'UNSAFE_ENTRY_PATH',
          title: 'El archivo contiene rutas internas no seguras',
          detail:
              'Se detectó una ruta sospechosa ("${file.name}") dentro del paquete .docx.',
          suggestion:
              'Por seguridad, el archivo fue rechazado. Usa únicamente una plantilla generada por Word o LibreOffice.',
        ));
        return TemplateValidationResult(isValid: false, issues: issues);
      }

      if (!file.isFile) continue;

      final entrySize = file.size;
      if (entrySize > TemplateSecurityLimits.maxSingleEntryBytes) {
        issues.add(TemplateValidationIssue(
          severity: TemplateIssueSeverity.error,
          code: 'ENTRY_TOO_LARGE',
          title: 'Un elemento interno excede el límite seguro',
          detail: 'La entrada "${file.name}" supera el máximo permitido.',
          suggestion:
              'Reduce el tamaño de las imágenes o archivos incrustados en la plantilla.',
        ));
        return TemplateValidationResult(isValid: false, issues: issues);
      }

      totalUncompressed += entrySize;
      if (totalUncompressed > TemplateSecurityLimits.maxUncompressedBytes) {
        issues.add(const TemplateValidationIssue(
          severity: TemplateIssueSeverity.error,
          code: 'ZIP_BOMB_SIZE',
          title: 'El contenido descomprimido supera el límite seguro',
          detail:
              'El tamaño total al descomprimir la plantilla es anormalmente alto (protección contra archivos maliciosos).',
          suggestion:
              'Revisa las imágenes incrustadas o crea una copia limpia de la plantilla.',
        ));
        return TemplateValidationResult(isValid: false, issues: issues);
      }

      entryMap[file.name] = file;
    }

    if (bytes.isNotEmpty) {
      final ratio = totalUncompressed / bytes.length;
      if (ratio > TemplateSecurityLimits.maxCompressionRatio) {
        issues.add(TemplateValidationIssue(
          severity: TemplateIssueSeverity.error,
          code: 'ZIP_BOMB_RATIO',
          title: 'Relación de compresión sospechosa',
          detail:
              'El archivo tiene un ratio de compresión de ${ratio.toStringAsFixed(1)}× (máximo seguro: ${TemplateSecurityLimits.maxCompressionRatio.toStringAsFixed(0)}×).',
          suggestion:
              'El archivo fue bloqueado por seguridad. Vuelve a guardarlo desde Word.',
        ));
        return TemplateValidationResult(isValid: false, issues: issues);
      }
    }

    // 7. Required OOXML parts
    final missingParts = _requiredOoxmlEntries
        .where((entry) => !entryMap.containsKey(entry))
        .toList();
    if (missingParts.isNotEmpty) {
      issues.add(TemplateValidationIssue(
        severity: TemplateIssueSeverity.error,
        code: 'MISSING_OOXML_PARTS',
        title: 'No tiene estructura válida de documento Word (.docx)',
        detail:
            'Faltan componentes esenciales de Office Open XML: ${missingParts.join(', ')}.',
        suggestion:
            'Asegúrate de subir un archivo .docx válido (no un .xlsx, .pptx u otro archivo ZIP).',
      ));
      return TemplateValidationResult(isValid: false, issues: issues);
    }

    // 8. Parse and validate critical XML parts (no XXE / DTD expansion)
    String readUtf8Part(String name) {
      final content = entryMap[name]!.content as List<int>;
      return utf8.decode(content, allowMalformed: false);
    }

    final xmlPartsToValidate = <String>[
      ..._requiredOoxmlEntries,
      ...entryMap.keys.where((k) =>
          (k.startsWith('word/header') || k.startsWith('word/footer')) &&
          k.endsWith('.xml')),
    ];

    final parsedDocs = <String, XmlDocument>{};
    for (final partName in xmlPartsToValidate) {
      String rawXml;
      try {
        rawXml = readUtf8Part(partName);
      } catch (e) {
        debugPrint('DocxTemplateService: UTF-8 error in $partName: $e');
        issues.add(TemplateValidationIssue(
          severity: TemplateIssueSeverity.error,
          code: 'INVALID_ENCODING',
          title: 'Codificación inválida en la estructura XML',
          detail: 'No se pudo leer "$partName" como UTF-8 válido.',
          suggestion: 'Vuelve a guardar el documento desde Word o LibreOffice.',
        ));
        return TemplateValidationResult(isValid: false, issues: issues);
      }

      if (containsUnsafeXmlDeclaration(rawXml)) {
        issues.add(TemplateValidationIssue(
          severity: TemplateIssueSeverity.error,
          code: 'UNSAFE_XML_DTD',
          title: 'Declaraciones XML no permitidas por seguridad',
          detail:
              'La parte "$partName" contiene declaraciones DOCTYPE o ENTITY externas.',
          suggestion:
              'Rechazado por protección XXE. Usa un archivo .docx estándar.',
        ));
        return TemplateValidationResult(isValid: false, issues: issues);
      }

      try {
        parsedDocs[partName] = XmlDocument.parse(rawXml);
      } catch (e) {
        debugPrint('DocxTemplateService: XML parse error in $partName: $e');
        issues.add(TemplateValidationIssue(
          severity: TemplateIssueSeverity.error,
          code: 'MALFORMED_XML',
          title: 'El XML interno del documento está dañado',
          detail: 'Error de sintaxis XML dentro de "$partName".',
          suggestion:
              'Abre el archivo en Word, usa "Reparar" si lo solicita y vuelve a guardarlo.',
        ));
        return TemplateValidationResult(isValid: false, issues: issues);
      }
    }

    // 9. Extract structural & visual inspection metadata
    final documentXml = parsedDocs['word/document.xml']!;
    final pageSize = _extractPageSize(documentXml);
    final margins = _extractMargins(documentXml);

    final headerKeys = parsedDocs.keys
        .where((k) => k.startsWith('word/header') && k.endsWith('.xml'))
        .toList()
      ..sort();
    final footerKeys = parsedDocs.keys
        .where((k) => k.startsWith('word/footer') && k.endsWith('.xml'))
        .toList()
      ..sort();

    final headerLines = <String>[];
    for (final hk in headerKeys) {
      for (final line in _extractParagraphLines(parsedDocs[hk]!)) {
        if (line.isNotEmpty && !headerLines.contains(line)) {
          headerLines.add(line);
        }
      }
    }

    final footerLines = <String>[];
    for (final fk in footerKeys) {
      for (final line in _extractParagraphLines(parsedDocs[fk]!)) {
        if (line.isNotEmpty && !footerLines.contains(line)) {
          footerLines.add(line);
        }
      }
    }

    final bodyLines = _extractParagraphLines(documentXml);
    final tableCount = documentXml.findAllElements('w:tbl').length;

    // Combine searchable text across body + headers + footers
    final allTextBuffer = StringBuffer();
    for (final line in [...headerLines, ...bodyLines, ...footerLines]) {
      allTextBuffer.writeln(line);
    }
    final allText = allTextBuffer.toString();

    final detectedPlaceholders = <String>{};
    for (final match in RegExp(r'\{\{[A-Z0-9_]+\}\}').allMatches(allText)) {
      detectedPlaceholders.add(match.group(0)!);
    }

    final detectedLegacyFields = <String>{};
    for (final entry in legacyFieldLabels.entries) {
      if (allText.contains(entry.key) ||
          _normalizedContains(allText, entry.key)) {
        detectedLegacyFields.add(entry.value);
      }
    }

    // Extract image placement mapping via .rels
    final headerImageNames = _resolveMediaTargets(entryMap, 'word/_rels/header');
    final footerImageNames = _resolveMediaTargets(entryMap, 'word/_rels/footer');

    final mediaKeys = entryMap.keys.where((k) {
      if (!k.startsWith('word/media/')) return false;
      final lower = k.toLowerCase();
      return _previewImageExtensions.any(lower.endsWith);
    }).toList()
      ..sort();

    final previewImages = <TemplateImageAsset>[];
    for (final mk in mediaKeys) {
      if (previewImages.length >= TemplateSecurityLimits.maxPreviewImages) {
        break;
      }
      final file = entryMap[mk]!;
      final raw = file.content as List<int>;
      if (raw.isEmpty ||
          raw.length > TemplateSecurityLimits.maxPreviewImageBytes) {
        continue;
      }
      final baseName = mk.split('/').last;
      TemplateImagePlacement placement;
      if (headerImageNames.contains(baseName)) {
        placement = TemplateImagePlacement.header;
      } else if (footerImageNames.contains(baseName)) {
        placement = TemplateImagePlacement.footer;
      } else {
        placement = TemplateImagePlacement.body;
      }
      final dims = _readImageDimensions(raw);
      previewImages.add(TemplateImageAsset(
        name: baseName,
        bytes: Uint8List.fromList(raw),
        placement: placement,
        pixelWidth: dims?.$1,
        pixelHeight: dims?.$2,
      ));
    }

    // 10. Non-blocking informative warnings
    if (bodyLines.isEmpty && tableCount == 0 && headerLines.isEmpty) {
      issues.add(const TemplateValidationIssue(
        severity: TemplateIssueSeverity.warning,
        code: 'EMPTY_BODY',
        title: 'El documento parece estar vacío',
        detail:
            'No se encontró texto ni tablas en el cuerpo de "word/document.xml".',
        suggestion:
            'Agrega la estructura del oficio y los marcadores oficiales antes de usarla en producción.',
      ));
    }

    if (tableCount < 2) {
      issues.add(TemplateValidationIssue(
        severity: TemplateIssueSeverity.warning,
        code: 'FEW_TABLES',
        title: 'Se detectaron menos de 2 tablas ($tableCount)',
        detail:
            'SILM llena automáticamente 2 tablas: la primera (Material sellado / Filamentos) y la segunda (Material en uso / Consumibles).',
        suggestion:
            'Si deseas que el sistema inserte las filas automáticamente, incluye 2 tablas con al menos una fila de encabezado y una de datos.',
      ));
    }

    if (detectedPlaceholders.isEmpty && detectedLegacyFields.isEmpty) {
      issues.add(const TemplateValidationIssue(
        severity: TemplateIssueSeverity.warning,
        code: 'NO_MARKERS_DETECTED',
        title: 'No se detectaron marcadores dinámicos',
        detail:
            'La plantilla es un .docx válido, pero no incluye variables como {{DIRECTOR}}, {{ENCARGADO}}, {{FECHA}} o {{OFICIO_NO}}.',
        suggestion:
            'Puedes usarla igualmente para conservar sus encabezados/logos, o añadir los marcadores de la pestaña "Marcadores" para rellenado automático.',
      ));
    }

    final inspection = TemplateInspection(
      pageSize: pageSize,
      margins: margins,
      headerLines: List.unmodifiable(headerLines),
      footerLines: List.unmodifiable(footerLines),
      bodyLines: List.unmodifiable(bodyLines),
      images: List.unmodifiable(previewImages),
      totalImageCount: mediaKeys.length,
      tableCount: tableCount,
      detectedPlaceholders: Set.unmodifiable(detectedPlaceholders),
      detectedLegacyFields: Set.unmodifiable(detectedLegacyFields),
      compressedBytes: bytes.length,
      uncompressedBytes: totalUncompressed,
      entryCount: archive.files.length,
    );

    return TemplateValidationResult(
      isValid: true,
      issues: List.unmodifiable(issues),
      inspection: inspection,
    );
  }

  /// Validates an Excel `.xlsx` template strictly (ZIP signature, safety,
  /// and required SpreadsheetML entries).
  static TemplateValidationResult validateExcelTemplate(
    Uint8List bytes, {
    String? fileName,
  }) {
    final issues = <TemplateValidationIssue>[];
    if (bytes.isEmpty) {
      issues.add(const TemplateValidationIssue(
        severity: TemplateIssueSeverity.error,
        code: 'EMPTY_FILE',
        title: 'El archivo Excel está vacío',
        detail: 'No contiene datos (0 bytes).',
        suggestion: 'Verifica que el libro .xlsx se haya guardado correctamente.',
      ));
      return TemplateValidationResult(isValid: false, issues: issues);
    }
    if (bytes.length > TemplateSecurityLimits.maxCompressedBytes) {
      issues.add(const TemplateValidationIssue(
        severity: TemplateIssueSeverity.error,
        code: 'FILE_TOO_LARGE',
        title: 'El archivo Excel supera el tamaño máximo',
        detail: 'El límite permitido es 25 MB.',
        suggestion: 'Reduce el peso del archivo antes de subirlo.',
      ));
      return TemplateValidationResult(isValid: false, issues: issues);
    }
    if (!hasZipSignature(bytes)) {
      issues.add(TemplateValidationIssue(
        severity: TemplateIssueSeverity.error,
        code: 'INVALID_XLSX_SIGNATURE',
        title: 'El archivo no es un libro de Excel (.xlsx) válido',
        detail:
            '"${fileName ?? 'archivo'}" no tiene firma binaria ZIP/OpenXML válida.',
        suggestion: 'Guárdalo desde Excel o LibreOffice Calc como "*.xlsx".',
      ));
      return TemplateValidationResult(isValid: false, issues: issues);
    }
    try {
      final archive = ZipDecoder().decodeBytes(bytes, verify: true);
      if (archive.files.length > TemplateSecurityLimits.maxEntryCount) {
        issues.add(const TemplateValidationIssue(
          severity: TemplateIssueSeverity.error,
          code: 'TOO_MANY_ENTRIES',
          title: 'Demasiados elementos internos en el archivo',
          detail: 'El archivo supera el límite seguro de entradas internas.',
          suggestion: 'Usa una plantilla limpia de Excel.',
        ));
        return TemplateValidationResult(isValid: false, issues: issues);
      }
      int total = 0;
      final names = <String>{};
      for (final f in archive.files) {
        if (!isSafeArchiveEntryPath(f.name)) {
          issues.add(const TemplateValidationIssue(
            severity: TemplateIssueSeverity.error,
            code: 'UNSAFE_ENTRY_PATH',
            title: 'El archivo contiene rutas internas no seguras',
            detail: 'Se detectó una ruta inválida en el paquete .xlsx.',
            suggestion: 'Usa únicamente archivos generados por Excel o Calc.',
          ));
          return TemplateValidationResult(isValid: false, issues: issues);
        }
        if (f.isFile) {
          total += f.size;
          if (total > TemplateSecurityLimits.maxUncompressedBytes) {
            issues.add(const TemplateValidationIssue(
              severity: TemplateIssueSeverity.error,
              code: 'ZIP_BOMB_SIZE',
              title: 'El contenido descomprimido supera el límite seguro',
              detail: 'Archivo bloqueado por protección de seguridad.',
              suggestion: 'Usa una copia limpia del archivo .xlsx.',
            ));
            return TemplateValidationResult(isValid: false, issues: issues);
          }
          names.add(f.name);
        }
      }
      if (!names.contains('[Content_Types].xml') ||
          !names.contains('xl/workbook.xml')) {
        issues.add(const TemplateValidationIssue(
          severity: TemplateIssueSeverity.error,
          code: 'MISSING_XLSX_PARTS',
          title: 'No tiene estructura válida de libro Excel (.xlsx)',
          detail: 'Faltan componentes esenciales (xl/workbook.xml).',
          suggestion: 'Verifica que no sea un archivo .docx u otro ZIP renombrado.',
        ));
        return TemplateValidationResult(isValid: false, issues: issues);
      }
    } catch (e) {
      debugPrint('DocxTemplateService: XLSX validation failed: $e');
      issues.add(const TemplateValidationIssue(
        severity: TemplateIssueSeverity.error,
        code: 'CORRUPT_ARCHIVE',
        title: 'El archivo .xlsx está dañado o corrupto',
        detail: 'No fue posible abrir la estructura interna del libro.',
        suggestion: 'Vuelve a guardar el archivo desde Excel o Calc.',
      ));
      return TemplateValidationResult(isValid: false, issues: issues);
    }

    return const TemplateValidationResult(isValid: true, issues: []);
  }

  /// Replaces a literal token inside an XML part even if Microsoft Word split
  /// the token across multiple `<w:t>` elements inside the same paragraph.
  ///
  /// Uses DOM parsing (`package:xml`) so the XML structure is always preserved
  /// and replacement values are safely encoded as XML text nodes (no injection).
  static String replaceTokensInXml({
    required String xmlContent,
    required Map<String, String> replacements,
  }) {
    if (replacements.isEmpty) return xmlContent;

    final doc = XmlDocument.parse(xmlContent);
    var modified = false;

    for (final paragraph in doc.findAllElements('w:p')) {
      final textNodes = paragraph.findAllElements('w:t').toList();
      if (textNodes.isEmpty) continue;

      for (final entry in replacements.entries) {
        final needle = entry.key;
        final replacement = entry.value;
        if (needle.isEmpty) continue;

        while (_replaceSingleOccurrenceAcrossNodes(
          textNodes,
          needle,
          replacement,
        )) {
          modified = true;
        }
      }
    }

    return modified ? doc.toXmlString(pretty: false) : xmlContent;
  }

  /// Replaces one occurrence of [needle] spanning 1 or more `<w:t>` nodes,
  /// preserving the formatting (`<w:rPr>`) of the run where [needle] starts.
  static bool _replaceSingleOccurrenceAcrossNodes(
    List<XmlElement> textNodes,
    String needle,
    String replacement,
  ) {
    final buffer = StringBuffer();
    final starts = <int>[];
    final ends = <int>[];

    for (final node in textNodes) {
      final t = node.innerText;
      starts.add(buffer.length);
      buffer.write(t);
      ends.add(buffer.length);
    }

    final fullText = buffer.toString();
    final matchStart = fullText.indexOf(needle);
    if (matchStart < 0) return false;
    final matchEnd = matchStart + needle.length;

    int firstIdx = -1;
    int lastIdx = -1;
    for (var i = 0; i < textNodes.length; i++) {
      if (ends[i] > matchStart && starts[i] < matchEnd) {
        if (firstIdx == -1) firstIdx = i;
        lastIdx = i;
      }
    }
    if (firstIdx == -1 || lastIdx == -1) return false;

    final firstNode = textNodes[firstIdx];
    final lastNode = textNodes[lastIdx];
    final prefixLen = matchStart - starts[firstIdx];
    final suffixStart = matchEnd - starts[lastIdx];

    final prefix = firstNode.innerText.substring(0, prefixLen);
    final suffix = lastNode.innerText.substring(suffixStart);

    if (firstIdx == lastIdx) {
      _setTextNodeValue(firstNode, '$prefix$replacement$suffix');
    } else {
      _setTextNodeValue(firstNode, '$prefix$replacement');
      for (var i = firstIdx + 1; i < lastIdx; i++) {
        _setTextNodeValue(textNodes[i], '');
      }
      _setTextNodeValue(lastNode, suffix);
    }
    return true;
  }

  static void _setTextNodeValue(XmlElement node, String value) {
    node.children
      ..clear()
      ..add(XmlText(value));
    if (value.startsWith(' ') || value.endsWith(' ')) {
      node.setAttribute('xml:space', 'preserve');
    }
  }

  /// Replaces placeholders in plain preview text using the exact same token
  /// mapping used during real `.docx` generation.
  static String applyPlaceholdersToText(
    String text,
    Map<String, String> placeholders, {
    bool showSampleValues = true,
  }) {
    if (!showSampleValues) return text;
    var result = text;
    for (final entry in placeholders.entries) {
      if (entry.value.isNotEmpty) {
        result = result.replaceAll(entry.key, entry.value);
      }
    }
    return result;
  }

  /// Applies placeholder and legacy replacements across an entire archive's
  /// `word/document.xml`, `word/header*.xml`, and `word/footer*.xml` parts.
  static Map<String, Uint8List> applyReplacementsToArchiveParts({
    required Archive archive,
    required Map<String, String> replacements,
    Map<String, String> extraBodyReplacements = const {},
  }) {
    final updatedParts = <String, Uint8List>{};
    for (final file in archive.files) {
      if (!file.isFile) continue;
      final isDoc = file.name == 'word/document.xml';
      final isHeaderOrFooter =
          (file.name.startsWith('word/header') ||
                  file.name.startsWith('word/footer')) &&
              file.name.endsWith('.xml');
      if (!isDoc && !isHeaderOrFooter) continue;

      final xml = utf8.decode(file.content as List<int>);
      final partMap = <String, String>{
        ...replacements,
        if (isDoc) ...extraBodyReplacements,
      };
      final updated = replaceTokensInXml(
        xmlContent: xml,
        replacements: partMap,
      );
      if (updated != xml) {
        updatedParts[file.name] = Uint8List.fromList(utf8.encode(updated));
      }
    }
    return updatedParts;
  }

  static TemplatePageSize _extractPageSize(XmlDocument doc) {
    final pgSz = doc.findAllElements('w:pgSz').firstOrNull;
    if (pgSz == null) return const TemplatePageSize();
    final w = int.tryParse(pgSz.getAttribute('w:w') ?? '') ?? 12240;
    final h = int.tryParse(pgSz.getAttribute('w:h') ?? '') ?? 15840;
    final orient = (pgSz.getAttribute('w:orient') ?? '').toLowerCase();
    return TemplatePageSize(
      widthTwips: w,
      heightTwips: h,
      isLandscape: orient == 'landscape' || w > h,
    );
  }

  static TemplateMargins _extractMargins(XmlDocument doc) {
    final pgMar = doc.findAllElements('w:pgMar').firstOrNull;
    if (pgMar == null) return const TemplateMargins();
    return TemplateMargins(
      topTwips: int.tryParse(pgMar.getAttribute('w:top') ?? '') ?? 1440,
      rightTwips: int.tryParse(pgMar.getAttribute('w:right') ?? '') ?? 1440,
      bottomTwips: int.tryParse(pgMar.getAttribute('w:bottom') ?? '') ?? 1440,
      leftTwips: int.tryParse(pgMar.getAttribute('w:left') ?? '') ?? 1440,
      headerTwips: int.tryParse(pgMar.getAttribute('w:header') ?? '') ?? 720,
      footerTwips: int.tryParse(pgMar.getAttribute('w:footer') ?? '') ?? 720,
    );
  }

  static List<String> _extractParagraphLines(XmlDocument doc) {
    final lines = <String>[];
    final seenNormalized = <String>{};

    void visit(XmlNode node) {
      if (node is XmlElement) {
        // Skip Word compatibility fallback branches to prevent duplicated
        // header/footer/textbox text.
        if (node.name.local == 'Fallback') return;

        if (node.name.local == 'p') {
          final directText = _collectDirectParagraphText(node);
          final cleaned = directText.replaceAll(RegExp(r'\s+'), ' ').trim();
          if (cleaned.isNotEmpty) {
            final key = cleaned.toLowerCase();
            if (seenNormalized.add(key)) {
              lines.add(cleaned);
            }
          }
          // Still visit nested textboxes inside this paragraph so their inner
          // paragraphs are extracted cleanly as separate lines.
          for (final child in node.children) {
            if (child is XmlElement && child.name.local != 'r') {
              visit(child);
            } else if (child is XmlElement && child.name.local == 'r') {
              for (final rc in child.children) {
                if (rc is XmlElement && rc.name.local != 't') {
                  visit(rc);
                }
              }
            }
          }
          return;
        }
      }
      for (final child in node.children) {
        visit(child);
      }
    }

    visit(doc.rootElement);
    return lines;
  }

  /// Collects `<w:t>` text belonging strictly to [paragraph], stopping before
  /// entering any nested `<w:p>` (such as inside `<w:txbxContent>`).
  static String _collectDirectParagraphText(XmlElement paragraph) {
    final buffer = StringBuffer();

    void walk(XmlNode node) {
      if (node is! XmlElement) return;
      if (node.name.local == 'Fallback') return;
      if (node.name.local == 'p' && !identical(node, paragraph)) return;
      if (node.name.local == 't') {
        buffer.write(node.innerText);
        return;
      }
      for (final child in node.children) {
        walk(child);
      }
    }

    walk(paragraph);
    return buffer.toString();
  }

  /// Lightweight PNG/JPEG header parser to read pixel dimensions without
  /// decoding full bitmaps.
  static (int, int)? _readImageDimensions(List<int> bytes) {
    if (bytes.length < 24) return null;
    // PNG: 8-byte signature + IHDR chunk (width @ 16..20, height @ 20..24)
    if (bytes[0] == 0x89 &&
        bytes[1] == 0x50 &&
        bytes[2] == 0x4E &&
        bytes[3] == 0x47) {
      final w = (bytes[16] << 24) |
          (bytes[17] << 16) |
          (bytes[18] << 8) |
          bytes[19];
      final h = (bytes[20] << 24) |
          (bytes[21] << 16) |
          (bytes[22] << 8) |
          bytes[23];
      if (w > 0 && h > 0) return (w, h);
    }
    // JPEG: scan SOF0/SOF2 markers
    if (bytes[0] == 0xFF && bytes[1] == 0xD8) {
      var i = 2;
      while (i + 9 < bytes.length) {
        if (bytes[i] != 0xFF) {
          i++;
          continue;
        }
        final marker = bytes[i + 1];
        if (marker == 0xC0 || marker == 0xC1 || marker == 0xC2) {
          final h = (bytes[i + 5] << 8) | bytes[i + 6];
          final w = (bytes[i + 7] << 8) | bytes[i + 8];
          if (w > 0 && h > 0) return (w, h);
          return null;
        }
        final segLen = (bytes[i + 2] << 8) | bytes[i + 3];
        if (segLen < 2) return null;
        i += 2 + segLen;
      }
    }
    return null;
  }

  static Set<String> _resolveMediaTargets(
    Map<String, ArchiveFile> entryMap,
    String relsPrefix,
  ) {
    final targets = <String>{};
    for (final entry in entryMap.entries) {
      if (!entry.key.startsWith(relsPrefix) || !entry.key.endsWith('.rels')) {
        continue;
      }
      try {
        final raw = utf8.decode(entry.value.content as List<int>);
        if (containsUnsafeXmlDeclaration(raw)) continue;
        final doc = XmlDocument.parse(raw);
        for (final rel in doc.findAllElements('Relationship')) {
          final target = rel.getAttribute('Target') ?? '';
          if (target.contains('media/')) {
            targets.add(target.split('/').last);
          }
        }
      } catch (e) {
        debugPrint('DocxTemplateService: rels parse skipped for ${entry.key}: $e');
      }
    }
    return targets;
  }

  static bool _normalizedContains(String haystack, String needle) {
    String norm(String s) =>
        s.toLowerCase().replaceAll(RegExp(r'\s+'), ' ').trim();
    return norm(haystack).contains(norm(needle));
  }
}

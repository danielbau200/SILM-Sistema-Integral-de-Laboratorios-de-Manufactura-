import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';
import 'package:archive/archive.dart';

class BambuFilamentUsage {
  final String type;
  final double grams;
  final int? colorValue;
  final String? hexColor;
  final String? brand;

  const BambuFilamentUsage({
    required this.type,
    required this.grams,
    this.colorValue,
    this.hexColor,
    this.brand,
  });
}

class BambuParsedPrint {
  final String fileName;
  final String pieceName;
  final int hours;
  final int minutes;
  final double totalGrams;
  final int pieceCount;
  final String? printerModel;
  final double? layerHeight;
  final double? nozzleDiameter;
  final String? infillDensity;
  final List<BambuFilamentUsage> filaments;
  final Uint8List? thumbnailBytes;
  final bool isSliced;
  final String sourceFormat;

  const BambuParsedPrint({
    required this.fileName,
    required this.pieceName,
    required this.hours,
    required this.minutes,
    required this.totalGrams,
    required this.pieceCount,
    this.printerModel,
    this.layerHeight,
    this.nozzleDiameter,
    this.infillDensity,
    this.filaments = const [],
    this.thumbnailBytes,
    this.isSliced = true,
    this.sourceFormat = 'Bambu Studio',
  });
}

class BambuFileParser {
  static const List<String> supportedExtensions = [
    '3mf',
    'gcode',
    'gx',
    'ufp',
  ];

  static bool isSupportedFileName(String fileName) {
    final lower = fileName.toLowerCase();
    return lower.endsWith('.3mf') ||
        lower.endsWith('.gcode.3mf') ||
        lower.endsWith('.gcode') ||
        lower.endsWith('.gx') ||
        lower.endsWith('.ufp');
  }

  static String cleanPieceName(String fileName) {
    var base = fileName.split('/').last.split('\\').last;
    final lower = base.toLowerCase();
    for (final ext in ['.gcode.3mf', '.3mf', '.gcode', '.gx', '.ufp']) {
      if (lower.endsWith(ext)) {
        base = base.substring(0, base.length - ext.length);
        break;
      }
    }
    return base.trim().isEmpty ? fileName : base.trim();
  }

  static BambuParsedPrint parseBytes(String fileName, Uint8List bytes) {
    final lower = fileName.toLowerCase();
    if (lower.endsWith('.3mf') || lower.endsWith('.ufp')) {
      return _parseArchivePackage(fileName, bytes, isUfp: lower.endsWith('.ufp'));
    }
    if (lower.endsWith('.gx')) {
      return _parseFlashforgeGx(fileName, bytes);
    }
    if (lower.endsWith('.gcode')) {
      return _parseGcode(fileName, bytes);
    }
    throw const FormatException(
      'Formato no compatible. Usa archivos .3mf, .gcode.3mf, .gcode, .gx (Flashforge) o .ufp (Cura).',
    );
  }

  static BambuParsedPrint _parseArchivePackage(
    String fileName,
    Uint8List bytes, {
    bool isUfp = false,
  }) {
    final archive = ZipDecoder().decodeBytes(bytes);

    ArchiveFile? sliceInfoFile;
    ArchiveFile? projectSettingsFile;
    ArchiveFile? plateGcodeFile;
    ArchiveFile? thumbnailFile;
    ArchiveFile? modelFile;

    for (final file in archive.files) {
      if (!file.isFile) continue;
      final norm = file.name.replaceAll('\\', '/').toLowerCase();
      if (norm == 'metadata/slice_info.config') {
        sliceInfoFile = file;
      } else if (norm == 'metadata/project_settings.config') {
        projectSettingsFile = file;
      } else if ((norm.startsWith('metadata/plate_') &&
              norm.endsWith('.gcode')) ||
          norm == '3d/model.gcode' ||
          norm.endsWith('.gcode')) {
        plateGcodeFile ??= file;
      } else if ((norm.startsWith('metadata/plate_') &&
              norm.endsWith('.png') &&
              !norm.contains('no_light') &&
              !norm.contains('top')) ||
          norm == 'metadata/thumbnail.png') {
        thumbnailFile ??= file;
      } else if (norm == '3d/3dmodel.model') {
        modelFile = file;
      }
    }

    int totalSeconds = 0;
    double totalWeight = 0;
    int objectCount = 0;
    String? printerModel;
    double? layerHeight;
    double? nozzleDiameter;
    String? infillDensity;
    final filaments = <BambuFilamentUsage>[];

    // 1. Metadata/project_settings.config (JSON de Bambu Studio / Orca-Flashforge)
    final settingsTypes = <String>[];
    final settingsColors = <String>[];
    if (projectSettingsFile != null) {
      try {
        final raw = utf8.decode(
          projectSettingsFile.content as List<int>,
          allowMalformed: true,
        );
        final jsonMap = jsonDecode(raw);
        if (jsonMap is Map<String, dynamic>) {
          printerModel ??= _firstNonEmptyString([
            jsonMap['printer_model'],
            jsonMap['printer_settings_id'],
          ]);
          layerHeight ??= _parseDoubleFlexible(jsonMap['layer_height']);
          nozzleDiameter ??= _parseDoubleFlexible(jsonMap['nozzle_diameter']);
          infillDensity ??=
              _firstNonEmptyString([jsonMap['sparse_infill_density']]);

          if (jsonMap['filament_type'] is List) {
            for (final item in jsonMap['filament_type'] as List) {
              settingsTypes.add(item.toString());
            }
          }
          if (jsonMap['filament_colour'] is List) {
            for (final item in jsonMap['filament_colour'] as List) {
              settingsColors.add(item.toString());
            }
          }
        }
      } catch (_) {}
    }

    // 2. Metadata/slice_info.config (XML generado al laminar en Bambu / Orca-Flashforge)
    bool hasSliceInfo = false;
    if (sliceInfoFile != null) {
      try {
        final xml = utf8.decode(
          sliceInfoFile.content as List<int>,
          allowMalformed: true,
        );
        hasSliceInfo = xml.contains('<plate') || xml.contains('prediction');

        totalSeconds =
            int.tryParse(_extractXmlMetadata(xml, 'prediction') ?? '') ?? 0;
        totalWeight =
            double.tryParse(_extractXmlMetadata(xml, 'weight') ?? '') ?? 0.0;
        printerModel ??= _extractXmlMetadata(xml, 'printer_model_id') ??
            _extractXmlMetadata(xml, 'printer_model');
        nozzleDiameter ??=
            _parseDoubleFlexible(_extractXmlMetadata(xml, 'nozzle_diameters'));

        final objectMatches = RegExp(r'<object\b([^>]*)>').allMatches(xml);
        for (final m in objectMatches) {
          final attrs = m.group(1) ?? '';
          if (!attrs.contains('skipped="true"')) {
            objectCount++;
          }
        }

        final filamentMatches =
            RegExp(r'<filament\b([^/>]*)/?>').allMatches(xml);
        for (final m in filamentMatches) {
          final attrs = m.group(1) ?? '';
          final usedG =
              double.tryParse(_extractAttr(attrs, 'used_g') ?? '') ?? 0.0;
          if (usedG <= 0) continue;
          final type = _normalizeMaterialType(
            _extractAttr(attrs, 'type') ?? 'PLA',
          );
          final hex = _extractAttr(attrs, 'color');
          filaments.add(
            BambuFilamentUsage(
              type: type,
              grams: double.parse(usedG.toStringAsFixed(2)),
              hexColor: hex,
              colorValue: _parseHexColor(hex),
            ),
          );
        }
      } catch (_) {}
    }

    // 3. Fallback a G-code interno (.3mf / .ufp de Cura / Orca / Bambu)
    BambuParsedPrint? gcodeFallback;
    if (plateGcodeFile != null &&
        (totalSeconds == 0 || totalWeight <= 0 || filaments.isEmpty)) {
      try {
        gcodeFallback = _parseGcode(
          fileName,
          Uint8List.fromList(plateGcodeFile.content as List<int>),
        );
        if (totalSeconds == 0) {
          totalSeconds =
              (gcodeFallback.hours * 3600) + (gcodeFallback.minutes * 60);
        }
        if (totalWeight <= 0) {
          totalWeight = gcodeFallback.totalGrams;
        }
        if (filaments.isEmpty && gcodeFallback.filaments.isNotEmpty) {
          filaments.addAll(gcodeFallback.filaments);
        }
        printerModel ??= gcodeFallback.printerModel;
        layerHeight ??= gcodeFallback.layerHeight;
        nozzleDiameter ??= gcodeFallback.nozzleDiameter;
        infillDensity ??= gcodeFallback.infillDensity;
      } catch (_) {}
    }

    // 4. Si es .3mf sin laminar, contar objetos en 3D/3dmodel.model
    if (objectCount == 0 && modelFile != null) {
      try {
        final modelXml = utf8.decode(
          modelFile.content as List<int>,
          allowMalformed: true,
        );
        objectCount = RegExp(r'<item\b').allMatches(modelXml).length;
      } catch (_) {}
    }

    // 5. Fallback de filamento desde settings
    if (filaments.isEmpty && (totalWeight > 0 || settingsTypes.isNotEmpty)) {
      final firstType = settingsTypes.isNotEmpty
          ? _normalizeMaterialType(settingsTypes.first)
          : 'PLA';
      final firstHex = settingsColors.isNotEmpty ? settingsColors.first : null;
      filaments.add(
        BambuFilamentUsage(
          type: firstType,
          grams: double.parse(totalWeight.toStringAsFixed(2)),
          hexColor: firstHex,
          colorValue: _parseHexColor(firstHex),
        ),
      );
    }

    if (totalWeight <= 0 && filaments.isNotEmpty) {
      totalWeight = filaments.fold<double>(0.0, (s, f) => s + f.grams);
    }

    final roundedMinutes = (totalSeconds / 60.0).round();
    final hours = roundedMinutes ~/ 60;
    final minutes = roundedMinutes % 60;

    Uint8List? thumbBytes;
    if (thumbnailFile != null) {
      thumbBytes = Uint8List.fromList(thumbnailFile.content as List<int>);
    }

    final isSliced = hasSliceInfo || totalSeconds > 0 || totalWeight > 0;
    final lowerModel = (printerModel ?? '').toLowerCase();
    String formatLabel;
    if (isUfp) {
      formatLabel = 'Cura .ufp';
    } else if (lowerModel.contains('flashforge') ||
        lowerModel.contains('adventurer') ||
        lowerModel.contains('creator')) {
      formatLabel = 'Flashforge .3mf';
    } else if (gcodeFallback != null &&
        gcodeFallback.sourceFormat.startsWith('Cura')) {
      formatLabel = 'Cura .3mf';
    } else {
      formatLabel = fileName.toLowerCase().endsWith('.gcode.3mf')
          ? 'Bambu .gcode.3mf'
          : 'Bambu .3mf';
    }

    return BambuParsedPrint(
      fileName: fileName,
      pieceName: cleanPieceName(fileName),
      hours: hours,
      minutes: minutes,
      totalGrams: double.parse(totalWeight.toStringAsFixed(2)),
      pieceCount: math.max(1, objectCount),
      printerModel: _cleanPrinterModel(printerModel),
      layerHeight: layerHeight,
      nozzleDiameter: nozzleDiameter,
      infillDensity: infillDensity,
      filaments: filaments,
      thumbnailBytes: thumbBytes,
      isSliced: isSliced,
      sourceFormat: formatLabel,
    );
  }

  /// Parser para archivos binarios .gx de FlashPrint 5 (Flashforge)
  static BambuParsedPrint _parseFlashforgeGx(String fileName, Uint8List bytes) {
    int headerSeconds = 0;
    double headerGrams = 0;
    double? headerLayerHeight;
    String? headerInfill;
    int gcodeOffset = 0;

    // Cabecera estándar "xgcode 1.0" de FlashPrint
    if (bytes.length >= 58) {
      final magic = ascii.decode(bytes.sublist(0, 6), allowInvalid: true);
      if (magic == 'xgcode') {
        final bd = ByteData.sublistView(bytes);
        // Offsets estándar de cabecera FlashPrint .gx (little-endian int32)
        final rawGcodeOffset = bd.getInt32(20, Endian.little);
        final rawPrintTime = bd.getInt32(24, Endian.little);
        final rawFilamentMm1 = bd.getInt32(28, Endian.little);
        final rawFilamentMm2 = bd.getInt32(32, Endian.little);
        final rawLayerMicrons = bd.getInt16(40, Endian.little);
        final rawInfill = bd.getInt16(42, Endian.little);

        if (rawGcodeOffset > 58 && rawGcodeOffset < bytes.length) {
          gcodeOffset = rawGcodeOffset;
        }
        if (rawPrintTime > 0 && rawPrintTime < 3600 * 500) {
          headerSeconds = rawPrintTime;
        }
        final totalMm =
            (rawFilamentMm1 > 0 ? rawFilamentMm1 : 0) +
            (rawFilamentMm2 > 0 ? rawFilamentMm2 : 0);
        if (totalMm > 0) {
          headerGrams = _mmToGrams(totalMm.toDouble(), 'PLA');
        }
        if (rawLayerMicrons > 0 && rawLayerMicrons < 2000) {
          headerLayerHeight = rawLayerMicrons / 1000.0;
        }
        if (rawInfill >= 0 && rawInfill <= 100) {
          headerInfill = '$rawInfill%';
        }
      }
    }

    // Buscar inicio de texto G-code si no se obtuvo offset exacto
    if (gcodeOffset == 0) {
      final probeLen = math.min(bytes.length, 64 * 1024);
      final probe = latin1.decode(bytes.sublist(0, probeLen));
      final idx = probe.indexOf(';');
      gcodeOffset = idx > 0 ? idx : 0;
    }

    final gcodeSlice =
        gcodeOffset < bytes.length ? bytes.sublist(gcodeOffset) : bytes;
    final parsed = _parseGcode(fileName, gcodeSlice);

    final totalMinutes = parsed.hours * 60 + parsed.minutes > 0
        ? parsed.hours * 60 + parsed.minutes
        : (headerSeconds / 60.0).round();
    final totalWeight =
        parsed.totalGrams > 0 ? parsed.totalGrams : headerGrams;
    final filaments = parsed.filaments.isNotEmpty
        ? parsed.filaments
        : (totalWeight > 0
            ? [
                BambuFilamentUsage(
                  type: 'PLA',
                  grams: double.parse(totalWeight.toStringAsFixed(2)),
                ),
              ]
            : const <BambuFilamentUsage>[]);

    return BambuParsedPrint(
      fileName: fileName,
      pieceName: cleanPieceName(fileName),
      hours: totalMinutes ~/ 60,
      minutes: totalMinutes % 60,
      totalGrams: double.parse(totalWeight.toStringAsFixed(2)),
      pieceCount: parsed.pieceCount,
      printerModel: parsed.printerModel ?? 'Flashforge',
      layerHeight: parsed.layerHeight ?? headerLayerHeight,
      nozzleDiameter: parsed.nozzleDiameter,
      infillDensity: parsed.infillDensity ?? headerInfill,
      filaments: filaments,
      isSliced: totalMinutes > 0 || totalWeight > 0,
      sourceFormat: 'Flashforge .gx',
    );
  }

  /// Parser unificado para .gcode de Bambu Studio, Flashforge 5 (FlashPrint / Orca) y Cura Slicer
  static BambuParsedPrint _parseGcode(String fileName, Uint8List bytes) {
    final headLen = math.min(bytes.length, 96 * 1024);
    final tailStart = math.max(0, bytes.length - 96 * 1024);
    final headText =
        utf8.decode(bytes.sublist(0, headLen), allowMalformed: true);
    final tailText = tailStart > headLen
        ? utf8.decode(bytes.sublist(tailStart), allowMalformed: true)
        : '';
    final combined = '$headText\n$tailText';

    int totalMinutes = 0;
    double totalWeight = 0;
    double filamentMetersFromCura = 0;
    final curaMetersList = <double>[];
    String? printerModel;
    double? layerHeight;
    double? nozzleDiameter;
    String? infillDensity;
    bool isCura = false;
    bool isFlashforge = false;
    final types = <String>[];
    final colors = <String>[];
    final weights = <double>[];

    for (final rawLine in combined.split('\n')) {
      final line = rawLine.trim();
      if (!line.startsWith(';')) continue;
      final content = line.substring(1).trim();
      final lower = content.toLowerCase();

      // Detección de slicer
      if (lower.contains('cura_steamengine') || lower.startsWith('flavor:marlin')) {
        if (lower.contains('cura')) isCura = true;
      }
      if (lower.contains('flashprint') ||
          lower.contains('flashforge') ||
          lower.contains('adventurer 5')) {
        isFlashforge = true;
      }

      // 1. Tiempo estimado (Bambu/Orca, Cura `;TIME:1234`, FlashPrint)
      if (lower.startsWith('total estimated time:') ||
          lower.startsWith('model printing time:') ||
          lower.startsWith('estimated printing time')) {
        final parsed = _parseDurationText(content);
        if (parsed > 0 &&
            (lower.startsWith('total estimated time:') || totalMinutes == 0)) {
          totalMinutes = parsed;
        }
      } else if (lower.startsWith('time:')) {
        final secs = int.tryParse(_valueAfterSeparator(content)) ?? 0;
        if (secs > 0) {
          isCura = true;
          totalMinutes = (secs / 60.0).round();
        }
      } else if (lower.startsWith('estimated_time') ||
          lower.startsWith('print_time')) {
        final rawVal = _valueAfterSeparator(content);
        final asSecs = int.tryParse(rawVal);
        if (asSecs != null && asSecs > 0) {
          totalMinutes = (asSecs / 60.0).round();
        } else {
          final parsed = _parseDurationText(rawVal);
          if (parsed > 0) totalMinutes = parsed;
        }
      }
      // 2. Peso / Filamento (Bambu/Orca `[g]`, Cura `Filament used: 12.3m`, FlashPrint)
      else if (lower.startsWith('total filament weight [g]') ||
          lower.startsWith('filament weight')) {
        final val = _valueAfterSeparator(content);
        final nums = val
            .split(RegExp(r'[,;\s]+'))
            .map((e) => double.tryParse(e.replaceAll(RegExp(r'[^0-9.]'), '')))
            .whereType<double>()
            .toList();
        if (nums.isNotEmpty) {
          totalWeight = nums.fold(0.0, (a, b) => a + b);
          weights
            ..clear()
            ..addAll(nums);
        }
      } else if (lower.startsWith('filament used [g]')) {
        final val = _valueAfterSeparator(content);
        final nums = val
            .split(RegExp(r'[,;\s]+'))
            .map((e) => double.tryParse(e.trim()))
            .whereType<double>()
            .toList();
        if (nums.isNotEmpty && totalWeight <= 0) {
          totalWeight = nums.fold(0.0, (a, b) => a + b);
          weights
            ..clear()
            ..addAll(nums);
        }
      } else if (lower.startsWith('filament used:')) {
        // Cura: ";Filament used: 12.345m" o ";Filament used: 10.2m, 2.5m"
        isCura = true;
        final val = _valueAfterSeparator(content);
        for (final part in val.split(',')) {
          final p = part.trim().toLowerCase();
          final numVal =
              double.tryParse(p.replaceAll(RegExp(r'[^0-9.]'), '')) ?? 0.0;
          if (numVal <= 0) continue;
          if (p.endsWith('g')) {
            weights.add(numVal);
            totalWeight += numVal;
          } else if (p.endsWith('mm')) {
            final g = _mmToGrams(numVal, types.isNotEmpty ? types.first : 'PLA');
            curaMetersList.add(numVal / 1000.0);
            filamentMetersFromCura += numVal / 1000.0;
            if (totalWeight <= 0) weights.add(g);
          } else {
            // Por defecto Cura reporta en metros ("m")
            curaMetersList.add(numVal);
            filamentMetersFromCura += numVal;
          }
        }
      }
      // 3. Tipo de material y color
      else if (lower.startsWith('filament_type') ||
          lower.startsWith('material_type') ||
          lower.startsWith('right_extruder_material') ||
          lower.startsWith('left_extruder_material')) {
        final val = _valueAfterSeparator(content);
        final parsedTypes = val
            .split(RegExp(r'[;,]'))
            .map((e) => e.trim())
            .where((e) => e.isNotEmpty)
            .toList();
        if (parsedTypes.isNotEmpty) {
          if (lower.startsWith('filament_type')) {
            types
              ..clear()
              ..addAll(parsedTypes);
          } else {
            types.addAll(parsedTypes);
          }
        }
      } else if (lower.startsWith('filament_colour')) {
        final val = _valueAfterSeparator(content);
        colors
          ..clear()
          ..addAll(
            val
                .split(RegExp(r'[;,]'))
                .map((e) => e.trim())
                .where((e) => e.isNotEmpty),
          );
      }
      // 4. Modelo de impresora
      else if (lower.startsWith('printer_model') ||
          lower.startsWith('machine_type') ||
          lower.startsWith('target_machine.name')) {
        printerModel ??= _valueAfterSeparator(content);
      } else if (lower.startsWith('printer_settings_id')) {
        printerModel ??= _valueAfterSeparator(content);
      }
      // 5. Capa, boquilla, relleno
      else if (lower.startsWith('layer_height') ||
          lower.startsWith('layer height')) {
        layerHeight ??= _parseDoubleFlexible(_valueAfterSeparator(content));
      } else if (lower.startsWith('nozzle_diameter')) {
        nozzleDiameter ??= _parseDoubleFlexible(_valueAfterSeparator(content));
      } else if (lower.startsWith('sparse_infill_density') ||
          lower.startsWith('infill_sparse_density')) {
        infillDensity ??= _valueAfterSeparator(content);
      }
    }

    // Convertir metros de Cura a gramos si no venía el peso directo
    if (totalWeight <= 0 && curaMetersList.isNotEmpty) {
      weights.clear();
      for (int i = 0; i < curaMetersList.length; i++) {
        final t = i < types.length
            ? _normalizeMaterialType(types[i])
            : (types.isNotEmpty ? _normalizeMaterialType(types.first) : 'PLA');
        final g = _mmToGrams(curaMetersList[i] * 1000.0, t);
        weights.add(double.parse(g.toStringAsFixed(2)));
        totalWeight += g;
      }
    } else if (totalWeight <= 0 && filamentMetersFromCura > 0) {
      final t = types.isNotEmpty ? _normalizeMaterialType(types.first) : 'PLA';
      totalWeight = _mmToGrams(filamentMetersFromCura * 1000.0, t);
    }

    final filaments = <BambuFilamentUsage>[];
    if (weights.isNotEmpty) {
      for (int i = 0; i < weights.length; i++) {
        if (weights[i] <= 0) continue;
        final type = i < types.length
            ? _normalizeMaterialType(types[i])
            : (types.isNotEmpty ? _normalizeMaterialType(types.first) : 'PLA');
        final hex = i < colors.length ? colors[i] : null;
        filaments.add(
          BambuFilamentUsage(
            type: type,
            grams: double.parse(weights[i].toStringAsFixed(2)),
            hexColor: hex,
            colorValue: _parseHexColor(hex),
          ),
        );
      }
    } else if (totalWeight > 0) {
      final type =
          types.isNotEmpty ? _normalizeMaterialType(types.first) : 'PLA';
      final hex = colors.isNotEmpty ? colors.first : null;
      filaments.add(
        BambuFilamentUsage(
          type: type,
          grams: double.parse(totalWeight.toStringAsFixed(2)),
          hexColor: hex,
          colorValue: _parseHexColor(hex),
        ),
      );
    }

    final String sourceLabel;
    if (isCura) {
      sourceLabel = 'Cura .gcode';
    } else if (isFlashforge) {
      sourceLabel = 'Flashforge .gcode';
    } else {
      sourceLabel = 'Bambu .gcode';
    }

    return BambuParsedPrint(
      fileName: fileName,
      pieceName: cleanPieceName(fileName),
      hours: totalMinutes ~/ 60,
      minutes: totalMinutes % 60,
      totalGrams: double.parse(totalWeight.toStringAsFixed(2)),
      pieceCount: 1,
      printerModel: _cleanPrinterModel(printerModel),
      layerHeight: layerHeight,
      nozzleDiameter: nozzleDiameter,
      infillDensity: infillDensity,
      filaments: filaments,
      isSliced: totalMinutes > 0 || totalWeight > 0,
      sourceFormat: sourceLabel,
    );
  }

  /// Convierte milímetros de filamento de 1.75 mm a gramos según densidad del polímero
  static double _mmToGrams(double mm, String materialType) {
    const densities = {
      'PLA': 1.24,
      'PETG': 1.27,
      'ABS': 1.04,
      'TPU': 1.21,
      'ASA': 1.07,
      'Nylon': 1.14,
      'Carbon Fiber': 1.30,
    };
    final density = densities[materialType] ?? 1.24;
    // Volumen cilindro: pi * r^2 * h (en cm^3, r = 0.0875 cm, h = mm / 10)
    const radiusCm = 0.0875;
    final volumeCm3 = math.pi * radiusCm * radiusCm * (mm / 10.0);
    return volumeCm3 * density;
  }

  static String? _extractXmlMetadata(String xml, String key) {
    final m = RegExp(
      'key=["\']$key["\']\\s+value=["\']([^"\']*)["\']',
    ).firstMatch(xml);
    return m?.group(1);
  }

  static String? _extractAttr(String attrs, String name) {
    final m = RegExp('$name=["\']([^"\']*)["\']').firstMatch(attrs);
    return m?.group(1);
  }

  static String _valueAfterSeparator(String line) {
    final idx = line.indexOf('=');
    final colonIdx = line.indexOf(':');
    int sep = -1;
    if (idx != -1 && colonIdx != -1) {
      sep = math.min(idx, colonIdx);
    } else {
      sep = math.max(idx, colonIdx);
    }
    if (sep == -1) return '';
    return line.substring(sep + 1).trim();
  }

  static int _parseDurationText(String text) {
    int days = 0, hours = 0, minutes = 0, seconds = 0;
    final dMatch = RegExp(r'(\d+)\s*d').firstMatch(text);
    final hMatch = RegExp(r'(\d+)\s*h').firstMatch(text);
    final mMatch = RegExp(r'(\d+)\s*m(?!s)').firstMatch(text);
    final sMatch = RegExp(r'(\d+)\s*s').firstMatch(text);
    if (dMatch != null) days = int.tryParse(dMatch.group(1) ?? '0') ?? 0;
    if (hMatch != null) hours = int.tryParse(hMatch.group(1) ?? '0') ?? 0;
    if (mMatch != null) minutes = int.tryParse(mMatch.group(1) ?? '0') ?? 0;
    if (sMatch != null) seconds = int.tryParse(sMatch.group(1) ?? '0') ?? 0;
    return (days * 24 * 60) + (hours * 60) + minutes + (seconds >= 30 ? 1 : 0);
  }

  static double? _parseDoubleFlexible(dynamic value) {
    if (value == null) return null;
    if (value is num) return value.toDouble();
    if (value is List && value.isNotEmpty) {
      return _parseDoubleFlexible(value.first);
    }
    final cleaned = value.toString().replaceAll(RegExp(r'[^0-9.\-]'), '');
    return double.tryParse(cleaned);
  }

  static String? _firstNonEmptyString(List<dynamic> candidates) {
    for (final c in candidates) {
      if (c == null) continue;
      if (c is List && c.isNotEmpty) {
        final s = c.first.toString().trim();
        if (s.isNotEmpty) return s;
      } else {
        final s = c.toString().trim();
        if (s.isNotEmpty) return s;
      }
    }
    return null;
  }

  static String _normalizeMaterialType(String raw) {
    final upper = raw.trim().toUpperCase();
    if (upper.contains('CF') || upper.contains('CARBON')) return 'Carbon Fiber';
    if (upper.contains('PLA')) return 'PLA';
    if (upper.contains('PETG')) return 'PETG';
    if (upper.contains('ABS')) return 'ABS';
    if (upper.contains('TPU')) return 'TPU';
    if (upper.contains('ASA')) return 'ASA';
    if (upper.contains('PA') || upper.contains('NYLON')) return 'Nylon';
    return raw.trim().isEmpty ? 'PLA' : raw.trim();
  }

  static int? _parseHexColor(String? hex) {
    if (hex == null || hex.trim().isEmpty) return null;
    var clean = hex.trim().replaceAll('#', '');
    if (clean.length == 6) {
      clean = 'FF$clean';
    }
    if (clean.length != 8) return null;
    return int.tryParse(clean, radix: 16);
  }

  static String? _cleanPrinterModel(String? raw) {
    if (raw == null || raw.trim().isEmpty) return null;
    var s = raw.trim();
    s = s.replaceAll(
        RegExp(r'\s+\d+(\.\d+)?\s*nozzle.*$', caseSensitive: false), '');
    const modelMap = {
      'N1': 'Bambu Lab A1 mini',
      'N2S': 'Bambu Lab A1',
      'C11': 'Bambu Lab P1P',
      'C12': 'Bambu Lab P1S',
      'BL-P001': 'Bambu Lab X1 Carbon',
      'C13': 'Bambu Lab X1E',
      'O1D': 'Bambu Lab H2D',
      'O1C': 'Bambu Lab H2C',
    };
    return modelMap[s.toUpperCase()] ?? s;
  }
}

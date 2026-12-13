import 'dart:typed_data';

/// Centralized security limits for validating and parsing OOXML/ZIP templates.
class TemplateSecurityLimits {
  const TemplateSecurityLimits._();

  static const int maxCompressedBytes = 25 * 1024 * 1024; // 25 MB
  static const int maxUncompressedBytes = 80 * 1024 * 1024; // 80 MB
  static const int maxSingleEntryBytes = 30 * 1024 * 1024; // 30 MB
  static const int maxEntryCount = 1000;
  static const double maxCompressionRatio = 100.0;
  static const int maxPreviewImages = 8;
  static const int maxPreviewImageBytes = 2 * 1024 * 1024; // 2 MB
}

/// Official placeholder specification documented to laboratory staff.
class TemplatePlaceholderSpec {
  final String token;
  final String label;
  final String category;
  final String description;
  final String example;
  final bool recommended;

  const TemplatePlaceholderSpec({
    required this.token,
    required this.label,
    required this.category,
    required this.description,
    required this.example,
    this.recommended = false,
  });
}

/// Shared constants for the official SILM template module.
class TemplateConstants {
  const TemplateConstants._();

  static const String defaultWordAssetPrimary =
      'assets/INVENTARIO_LABORATORIO_3D_oct_dic1_reparado.docx';
  static const String defaultWordAssetFallback =
      'assets/inventario_template.docx';
  static const String defaultExcelAsset = 'assets/cmi_template.xlsx';

  static const String defaultDirectorName = 'JUAN DIONISIO CRUZ GUERRERO';
  static const String defaultDirectorRole =
      'Director del Instituto Tecnológico de Ciudad Madero';
  static const String defaultRemitenteName = 'Néstor Hilario Torres Campa';
  static const String defaultRemitenteRole = 'Auxiliar administrativo';
  static const String defaultEncargadoName = 'CÉSAR DAVID RIVERA TOSCANO';
  static const String defaultEncargadoRole =
      'ENCARGADO DEL DEPTO. DE ING. INDUSTRIAL';
  static const String defaultDepartment =
      'Departamento de Ingeniería Industrial';
  static const String defaultLema = '2026, Año de la Educación Tecnológica';
  static const String defaultCcp1 = 'ccp. Archivo';
  static const String defaultCcp2 = 'ccp. Subdirección Académica';
  static const String defaultOrderAsunto =
      'Solicitud de Materiales e Insumos para Laboratorio 3D';
  static const String defaultExcelLabName = 'Centro de Manufactura Integral';
  static const String defaultExcelSheetTitle = 'Agosto- Diciembre 2026';

  static const List<TemplatePlaceholderSpec> supportedPlaceholders = [
    TemplatePlaceholderSpec(
      token: '{{FECHA}}',
      label: 'Fecha oficial',
      category: 'Cabecera',
      description: 'Lugar y fecha completos en español.',
      example: 'Ciudad Madero, Tamaulipas, 12/diciembre/2026',
      recommended: true,
    ),
    TemplatePlaceholderSpec(
      token: '{{OFICIO_NO}}',
      label: 'Número de oficio',
      category: 'Cabecera',
      description: 'Folio o identificador consecutivo del oficio.',
      example: 'OFICIO No.: P. 0042/2026',
      recommended: true,
    ),
    TemplatePlaceholderSpec(
      token: '{{ASUNTO}}',
      label: 'Asunto',
      category: 'Cabecera',
      description: 'Motivo oficial del documento.',
      example: 'Solicitud de Materiales e Insumos para Laboratorio 3D',
    ),
    TemplatePlaceholderSpec(
      token: '{{DEPARTAMENTO}}',
      label: 'Departamento',
      category: 'Cabecera',
      description: 'Nombre del departamento o laboratorio emisor.',
      example: defaultDepartment,
    ),
    TemplatePlaceholderSpec(
      token: '{{LEMA}}',
      label: 'Lema institucional',
      category: 'Cabecera',
      description: 'Frase o lema oficial del año en curso.',
      example: defaultLema,
    ),
    TemplatePlaceholderSpec(
      token: '{{DIRECTOR}}',
      label: 'Nombre del destinatario / director',
      category: 'Autoridades',
      description: 'Autoridad a quien se dirige el oficio.',
      example: defaultDirectorName,
      recommended: true,
    ),
    TemplatePlaceholderSpec(
      token: '{{DIRECTOR_CARGO}}',
      label: 'Cargo del destinatario / director',
      category: 'Autoridades',
      description: 'Puesto oficial de la autoridad destinataria.',
      example: defaultDirectorRole,
    ),
    TemplatePlaceholderSpec(
      token: '{{ENCARGADO}}',
      label: 'Nombre del jefe o encargado',
      category: 'Autoridades',
      description: 'Responsable que firma el oficio.',
      example: defaultEncargadoName,
      recommended: true,
    ),
    TemplatePlaceholderSpec(
      token: '{{ENCARGADO_CARGO}}',
      label: 'Cargo del jefe o encargado',
      category: 'Autoridades',
      description: 'Puesto oficial del firmante.',
      example: defaultEncargadoRole,
    ),
    TemplatePlaceholderSpec(
      token: '{{REMITENTE}}',
      label: 'Quien elabora / auxiliar',
      category: 'Autoridades',
      description: 'Persona que prepara el reporte o solicitud.',
      example: defaultRemitenteName,
    ),
    TemplatePlaceholderSpec(
      token: '{{REMITENTE_CARGO}}',
      label: 'Cargo de quien elabora',
      category: 'Autoridades',
      description: 'Función de quien prepara el documento.',
      example: defaultRemitenteRole,
    ),
    TemplatePlaceholderSpec(
      token: '{{CCP1}}',
      label: 'Copia 1 (CCP)',
      category: 'Pie de oficio',
      description: 'Primera línea de con copia para.',
      example: defaultCcp1,
    ),
    TemplatePlaceholderSpec(
      token: '{{CCP2}}',
      label: 'Copia 2 (CCP)',
      category: 'Pie de oficio',
      description: 'Segunda línea de con copia para.',
      example: defaultCcp2,
    ),
  ];

  static final Set<String> knownPlaceholderTokens =
      supportedPlaceholders.map((p) => p.token).toSet();
}

/// Immutable institutional configuration applied to official documents.
class InstitutionalConfig {
  final String directorName;
  final String directorRole;
  final String remitenteName;
  final String remitenteRole;
  final String encargadoName;
  final String encargadoRole;
  final String department;
  final String lema;
  final String ccp1;
  final String ccp2;

  const InstitutionalConfig({
    this.directorName = TemplateConstants.defaultDirectorName,
    this.directorRole = TemplateConstants.defaultDirectorRole,
    this.remitenteName = TemplateConstants.defaultRemitenteName,
    this.remitenteRole = TemplateConstants.defaultRemitenteRole,
    this.encargadoName = TemplateConstants.defaultEncargadoName,
    this.encargadoRole = TemplateConstants.defaultEncargadoRole,
    this.department = TemplateConstants.defaultDepartment,
    this.lema = TemplateConstants.defaultLema,
    this.ccp1 = TemplateConstants.defaultCcp1,
    this.ccp2 = TemplateConstants.defaultCcp2,
  });

  InstitutionalConfig copyWith({
    String? directorName,
    String? directorRole,
    String? remitenteName,
    String? remitenteRole,
    String? encargadoName,
    String? encargadoRole,
    String? department,
    String? lema,
    String? ccp1,
    String? ccp2,
  }) {
    return InstitutionalConfig(
      directorName: (directorName ?? this.directorName).trim(),
      directorRole: (directorRole ?? this.directorRole).trim(),
      remitenteName: (remitenteName ?? this.remitenteName).trim(),
      remitenteRole: (remitenteRole ?? this.remitenteRole).trim(),
      encargadoName: (encargadoName ?? this.encargadoName).trim(),
      encargadoRole: (encargadoRole ?? this.encargadoRole).trim(),
      department: (department ?? this.department).trim(),
      lema: (lema ?? this.lema).trim(),
      ccp1: (ccp1 ?? this.ccp1).trim(),
      ccp2: (ccp2 ?? this.ccp2).trim(),
    );
  }

  Map<String, String> toPlaceholderMap({
    String fecha = 'Ciudad Madero, Tamaulipas, 12/diciembre/2026',
    String oficioNo = 'OFICIO No.: P. XXXX/2026',
    String asunto = 'El que se indica',
  }) {
    return {
      '{{FECHA}}': fecha,
      '{{OFICIO_NO}}': oficioNo,
      '{{ASUNTO}}': asunto,
      '{{DIRECTOR}}': directorName,
      '{{DIRECTOR_CARGO}}': directorRole,
      '{{REMITENTE}}': remitenteName,
      '{{REMITENTE_CARGO}}': remitenteRole,
      '{{ENCARGADO}}': encargadoName,
      '{{ENCARGADO_CARGO}}': encargadoRole,
      '{{DEPARTAMENTO}}': department,
      '{{LEMA}}': lema,
      '{{CCP1}}': ccp1,
      '{{CCP2}}': ccp2,
    };
  }
}

enum TemplateIssueSeverity { error, warning }

/// Detailed validation message distinguishing blocking errors from warnings.
class TemplateValidationIssue {
  final TemplateIssueSeverity severity;
  final String code;
  final String title;
  final String detail;
  final String suggestion;

  const TemplateValidationIssue({
    required this.severity,
    required this.code,
    required this.title,
    required this.detail,
    required this.suggestion,
  });

  bool get isError => severity == TemplateIssueSeverity.error;
}

/// Page dimensions extracted from `<w:pgSz>` in twips (1 inch = 1440 twips).
class TemplatePageSize {
  final int widthTwips;
  final int heightTwips;
  final bool isLandscape;

  const TemplatePageSize({
    this.widthTwips = 12240,
    this.heightTwips = 15840,
    this.isLandscape = false,
  });

  double get widthCm => widthTwips / 1440.0 * 2.54;
  double get heightCm => heightTwips / 1440.0 * 2.54;
  double get aspectRatio =>
      heightTwips > 0 ? widthTwips / heightTwips : (8.5 / 11.0);

  String get formatLabel {
    final w = widthCm;
    final h = heightCm;
    final isLetter = (w - 21.59).abs() < 0.6 && (h - 27.94).abs() < 0.6;
    final isLetterLand = (h - 21.59).abs() < 0.6 && (w - 27.94).abs() < 0.6;
    final isA4 = (w - 21.0).abs() < 0.6 && (h - 29.7).abs() < 0.6;
    final isA4Land = (h - 21.0).abs() < 0.6 && (w - 29.7).abs() < 0.6;
    if (isLetter || isLetterLand) {
      return isLandscape ? 'Carta (horizontal)' : 'Carta (vertical)';
    }
    if (isA4 || isA4Land) {
      return isLandscape ? 'A4 (horizontal)' : 'A4 (vertical)';
    }
    return '${w.toStringAsFixed(1)} × ${h.toStringAsFixed(1)} cm';
  }
}

/// Page margins extracted from `<w:pgMar>` in twips.
class TemplateMargins {
  final int topTwips;
  final int rightTwips;
  final int bottomTwips;
  final int leftTwips;
  final int headerTwips;
  final int footerTwips;

  const TemplateMargins({
    this.topTwips = 1440,
    this.rightTwips = 1440,
    this.bottomTwips = 1440,
    this.leftTwips = 1440,
    this.headerTwips = 720,
    this.footerTwips = 720,
  });

  double get topCm => topTwips / 1440.0 * 2.54;
  double get rightCm => rightTwips / 1440.0 * 2.54;
  double get bottomCm => bottomTwips / 1440.0 * 2.54;
  double get leftCm => leftTwips / 1440.0 * 2.54;

  double leftFraction(TemplatePageSize size) =>
      (leftTwips / (size.widthTwips > 0 ? size.widthTwips : 12240))
          .clamp(0.03, 0.28);
  double rightFraction(TemplatePageSize size) =>
      (rightTwips / (size.widthTwips > 0 ? size.widthTwips : 12240))
          .clamp(0.03, 0.28);
  double topFraction(TemplatePageSize size) =>
      (topTwips / (size.heightTwips > 0 ? size.heightTwips : 15840))
          .clamp(0.02, 0.25);
  double bottomFraction(TemplatePageSize size) =>
      (bottomTwips / (size.heightTwips > 0 ? size.heightTwips : 15840))
          .clamp(0.03, 0.25);
}

enum TemplateImagePlacement { header, footer, body }

/// Image asset extracted from `word/media/*` for realistic preview rendering.
class TemplateImageAsset {
  final String name;
  final Uint8List bytes;
  final TemplateImagePlacement placement;
  final int? pixelWidth;
  final int? pixelHeight;

  const TemplateImageAsset({
    required this.name,
    required this.bytes,
    required this.placement,
    this.pixelWidth,
    this.pixelHeight,
  });

  double? get aspectRatio {
    if (pixelWidth == null || pixelHeight == null || pixelHeight == 0) {
      return null;
    }
    return pixelWidth! / pixelHeight!;
  }

  /// True for full-page portrait letterhead/watermark images (e.g. ~8.5x11).
  bool get isFullPageLetterhead {
    final w = pixelWidth;
    final h = pixelHeight;
    if (w == null || h == null || w < 800 || h < 1000) return false;
    final r = w / h;
    return r >= 0.65 && r <= 0.85;
  }
}

/// Extracted structural and visual metadata from a validated `.docx` template.
class TemplateInspection {
  final TemplatePageSize pageSize;
  final TemplateMargins margins;
  final List<String> headerLines;
  final List<String> footerLines;
  final List<String> bodyLines;
  final List<TemplateImageAsset> images;
  final int totalImageCount;
  final int tableCount;
  final Set<String> detectedPlaceholders;
  final Set<String> detectedLegacyFields;
  final int compressedBytes;
  final int uncompressedBytes;
  final int entryCount;

  const TemplateInspection({
    required this.pageSize,
    required this.margins,
    required this.headerLines,
    required this.footerLines,
    required this.bodyLines,
    required this.images,
    required this.totalImageCount,
    required this.tableCount,
    required this.detectedPlaceholders,
    required this.detectedLegacyFields,
    required this.compressedBytes,
    required this.uncompressedBytes,
    required this.entryCount,
  });

  List<TemplateImageAsset> get headerImages => images
      .where((i) => i.placement == TemplateImagePlacement.header)
      .toList();

  List<TemplateImageAsset> get footerImages => images
      .where((i) => i.placement == TemplateImagePlacement.footer)
      .toList();

  bool get hasDynamicMarkers =>
      detectedPlaceholders.isNotEmpty || detectedLegacyFields.isNotEmpty;
}

/// Complete result of validating a candidate template file.
class TemplateValidationResult {
  final bool isValid;
  final List<TemplateValidationIssue> issues;
  final TemplateInspection? inspection;

  const TemplateValidationResult({
    required this.isValid,
    required this.issues,
    this.inspection,
  });

  List<TemplateValidationIssue> get errors =>
      issues.where((i) => i.isError).toList();

  List<TemplateValidationIssue> get warnings =>
      issues.where((i) => !i.isError).toList();

  String get summary {
    if (!isValid) {
      return errors.isNotEmpty
          ? errors.first.title
          : 'La plantilla no cumple con el formato requerido.';
    }
    if (warnings.isNotEmpty) {
      return 'Plantilla válida con ${warnings.length} advertencia${warnings.length == 1 ? '' : 's'}.';
    }
    return 'Plantilla válida y lista para generar oficios.';
  }
}

/// Metadata describing the currently active template in storage.
class TemplateMetadata {
  final String displayName;
  final bool isCustom;
  final DateTime? uploadedAt;
  final int sizeBytes;
  final bool isMissingFromDisk;
  final String? missingFileName;
  final TemplateValidationResult? validation;

  const TemplateMetadata({
    required this.displayName,
    required this.isCustom,
    this.uploadedAt,
    required this.sizeBytes,
    this.isMissingFromDisk = false,
    this.missingFileName,
    this.validation,
  });
}

/// Typed exception surfaced to the UI with user-friendly messages.
class TemplateOperationException implements Exception {
  final String userMessage;
  final String? technicalDetail;
  final List<TemplateValidationIssue> issues;

  const TemplateOperationException(
    this.userMessage, {
    this.technicalDetail,
    this.issues = const [],
  });

  @override
  String toString() => userMessage;
}

import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'postgres_sync_service.dart';
import 'templates/docx_template_service.dart';
import 'templates/template_models.dart';
import 'templates/template_storage_service.dart';

class InstitutionalSettings {
  static const String inventoryWordTemplateAsset =
      TemplateConstants.defaultWordAssetPrimary;

  // Valores por defecto institucionales (fuente única en TemplateConstants)
  static const String defaultDirectorName =
      TemplateConstants.defaultDirectorName;
  static const String defaultDirectorRole =
      TemplateConstants.defaultDirectorRole;
  static const String defaultRemitenteName =
      TemplateConstants.defaultRemitenteName;
  static const String defaultRemitenteRole =
      TemplateConstants.defaultRemitenteRole;
  static const String defaultEncargadoName =
      TemplateConstants.defaultEncargadoName;
  static const String defaultEncargadoRole =
      TemplateConstants.defaultEncargadoRole;
  static const String defaultDepartment = TemplateConstants.defaultDepartment;
  static const String defaultLema = TemplateConstants.defaultLema;
  static const String defaultCcp1 = TemplateConstants.defaultCcp1;
  static const String defaultCcp2 = TemplateConstants.defaultCcp2;
  static const String defaultOrderAsunto = TemplateConstants.defaultOrderAsunto;
  static const String defaultExcelLabName =
      TemplateConstants.defaultExcelLabName;
  static const String defaultExcelSheetTitle =
      TemplateConstants.defaultExcelSheetTitle;

  String directorName = defaultDirectorName;
  String directorRole = defaultDirectorRole;
  String remitenteName = defaultRemitenteName;
  String remitenteRole = defaultRemitenteRole;
  String encargadoName = defaultEncargadoName;
  String encargadoRole = defaultEncargadoRole;
  String department = defaultDepartment;
  String lema = defaultLema;
  String ccp1 = defaultCcp1;
  String ccp2 = defaultCcp2;
  String orderDefaultAsunto = defaultOrderAsunto;
  String excelLabName = defaultExcelLabName;
  String excelSheetTitle = defaultExcelSheetTitle;

  String? customWordPath;
  String? customWordName;
  DateTime? customWordUploadedAt;
  int? customWordSizeBytes;
  bool isWordTemplateMissing = false;
  String? missingWordTemplateName;

  String? customOrderWordPath;
  String? customOrderWordName;
  DateTime? customOrderWordUploadedAt;
  int? customOrderWordSizeBytes;
  bool isOrderWordTemplateMissing = false;
  String? missingOrderWordTemplateName;

  String? customExcelPath;
  String? customExcelName;
  DateTime? customExcelUploadedAt;
  int? customExcelSizeBytes;
  bool isExcelTemplateMissing = false;
  String? missingExcelTemplateName;

  TemplateStorageService _storage = const TemplateStorageService();

  static final InstitutionalSettings instance =
      InstitutionalSettings._internal();

  InstitutionalSettings._internal();

  /// Allows injecting a custom storage service in tests.
  void configureStorageForTesting(TemplateStorageService storage) {
    _storage = storage;
  }

  InstitutionalConfig toConfig() {
    return InstitutionalConfig(
      directorName: directorName,
      directorRole: directorRole,
      remitenteName: remitenteName,
      remitenteRole: remitenteRole,
      encargadoName: encargadoName,
      encargadoRole: encargadoRole,
      department: department,
      lema: lema,
      ccp1: ccp1,
      ccp2: ccp2,
    );
  }

  bool get hasValidCustomWordTemplate =>
      customWordPath != null &&
      !isWordTemplateMissing &&
      File(customWordPath!).existsSync();

  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    directorName = prefs.getString(TemplateStorageService.keyDirectorName) ??
        defaultDirectorName;
    directorRole = prefs.getString(TemplateStorageService.keyDirectorRole) ??
        defaultDirectorRole;
    remitenteName = prefs.getString(TemplateStorageService.keyRemitenteName) ??
        defaultRemitenteName;
    remitenteRole = prefs.getString(TemplateStorageService.keyRemitenteRole) ??
        defaultRemitenteRole;
    encargadoName = prefs.getString(TemplateStorageService.keyEncargadoName) ??
        defaultEncargadoName;
    encargadoRole = prefs.getString(TemplateStorageService.keyEncargadoRole) ??
        defaultEncargadoRole;
    department = prefs.getString(TemplateStorageService.keyDepartment) ??
        defaultDepartment;
    lema = prefs.getString(TemplateStorageService.keyLema) ?? defaultLema;
    ccp1 = prefs.getString(TemplateStorageService.keyCcp1) ?? defaultCcp1;
    ccp2 = prefs.getString(TemplateStorageService.keyCcp2) ?? defaultCcp2;
    orderDefaultAsunto =
        prefs.getString(TemplateStorageService.keyOrderAsunto) ??
            defaultOrderAsunto;
    excelLabName = prefs.getString(TemplateStorageService.keyExcelLabName) ??
        defaultExcelLabName;
    excelSheetTitle =
        prefs.getString(TemplateStorageService.keyExcelSheetTitle) ??
            defaultExcelSheetTitle;

    customWordPath = prefs.getString(TemplateStorageService.keyCustomWordPath);
    customWordName = prefs.getString(TemplateStorageService.keyCustomWordName);
    final wordDateRaw =
        prefs.getString(TemplateStorageService.keyCustomWordUploadedAt);
    customWordUploadedAt =
        wordDateRaw != null ? DateTime.tryParse(wordDateRaw) : null;
    customWordSizeBytes =
        prefs.getInt(TemplateStorageService.keyCustomWordSizeBytes);

    customOrderWordPath =
        prefs.getString(TemplateStorageService.keyCustomOrderWordPath);
    customOrderWordName =
        prefs.getString(TemplateStorageService.keyCustomOrderWordName);
    final orderWordDateRaw =
        prefs.getString(TemplateStorageService.keyCustomOrderWordUploadedAt);
    customOrderWordUploadedAt =
        orderWordDateRaw != null ? DateTime.tryParse(orderWordDateRaw) : null;
    customOrderWordSizeBytes =
        prefs.getInt(TemplateStorageService.keyCustomOrderWordSizeBytes);

    customExcelPath =
        prefs.getString(TemplateStorageService.keyCustomExcelPath);
    customExcelName =
        prefs.getString(TemplateStorageService.keyCustomExcelName);
    final excelDateRaw =
        prefs.getString(TemplateStorageService.keyCustomExcelUploadedAt);
    customExcelUploadedAt =
        excelDateRaw != null ? DateTime.tryParse(excelDateRaw) : null;
    customExcelSizeBytes =
        prefs.getInt(TemplateStorageService.keyCustomExcelSizeBytes);

    // Detección segura de archivos movidos o eliminados externamente (sin crashear
    // ni ocultar el problema al usuario).
    if (customWordPath != null && !File(customWordPath!).existsSync()) {
      isWordTemplateMissing = true;
      missingWordTemplateName = customWordName ?? 'Plantilla personalizada';
      debugPrint(
          'InstitutionalSettings: custom Word template missing at $customWordPath');
    } else {
      isWordTemplateMissing = false;
      missingWordTemplateName = null;
    }

    if (customOrderWordPath != null &&
        !File(customOrderWordPath!).existsSync()) {
      isOrderWordTemplateMissing = true;
      missingOrderWordTemplateName =
          customOrderWordName ?? 'Plantilla de pedido';
      debugPrint(
          'InstitutionalSettings: custom Order Word template missing at $customOrderWordPath');
    } else {
      isOrderWordTemplateMissing = false;
      missingOrderWordTemplateName = null;
    }

    if (customExcelPath != null && !File(customExcelPath!).existsSync()) {
      isExcelTemplateMissing = true;
      missingExcelTemplateName = customExcelName ?? 'Plantilla Excel';
      debugPrint(
          'InstitutionalSettings: custom Excel template missing at $customExcelPath');
    } else {
      isExcelTemplateMissing = false;
      missingExcelTemplateName = null;
    }
  }

  Future<void> save({
    required String directorName,
    required String directorRole,
    required String remitenteName,
    required String remitenteRole,
    required String encargadoName,
    required String encargadoRole,
    required String department,
    required String lema,
    required String ccp1,
    required String ccp2,
  }) async {
    final config = InstitutionalConfig(
      directorName: directorName.trim(),
      directorRole: directorRole.trim(),
      remitenteName: remitenteName.trim(),
      remitenteRole: remitenteRole.trim(),
      encargadoName: encargadoName.trim(),
      encargadoRole: encargadoRole.trim(),
      department: department.trim(),
      lema: lema.trim(),
      ccp1: ccp1.trim(),
      ccp2: ccp2.trim(),
    );
    await saveConfig(config);
  }

  Future<void> saveConfig(InstitutionalConfig config) async {
    directorName = config.directorName;
    directorRole = config.directorRole;
    remitenteName = config.remitenteName;
    remitenteRole = config.remitenteRole;
    encargadoName = config.encargadoName;
    encargadoRole = config.encargadoRole;
    department = config.department;
    lema = config.lema;
    ccp1 = config.ccp1;
    ccp2 = config.ccp2;

    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(TemplateStorageService.keyDirectorName, directorName);
    await prefs.setString(TemplateStorageService.keyDirectorRole, directorRole);
    await prefs.setString(
        TemplateStorageService.keyRemitenteName, remitenteName);
    await prefs.setString(
        TemplateStorageService.keyRemitenteRole, remitenteRole);
    await prefs.setString(
        TemplateStorageService.keyEncargadoName, encargadoName);
    await prefs.setString(
        TemplateStorageService.keyEncargadoRole, encargadoRole);
    await prefs.setString(TemplateStorageService.keyDepartment, department);
    await prefs.setString(TemplateStorageService.keyLema, lema);
    await prefs.setString(TemplateStorageService.keyCcp1, ccp1);
    await prefs.setString(TemplateStorageService.keyCcp2, ccp2);
    await prefs.setString(
        TemplateStorageService.keyOrderAsunto, orderDefaultAsunto);
    await prefs.setString(TemplateStorageService.keyExcelLabName, excelLabName);
    await prefs.setString(
        TemplateStorageService.keyExcelSheetTitle, excelSheetTitle);
    await PostgresSyncService.instance.saveInstitutionalConfig(
      config,
      orderDefaultAsunto: orderDefaultAsunto,
      excelLabName: excelLabName,
      excelSheetTitle: excelSheetTitle,
    );
  }

  /// Saves editable metadata specifically for the Excel control sheet.
  Future<void> saveExcelSettings({
    required String department,
    required String labName,
    required String sheetTitle,
  }) async {
    this.department = department.trim();
    excelLabName = labName.trim();
    excelSheetTitle = sheetTitle.trim();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(TemplateStorageService.keyDepartment, this.department);
    await prefs.setString(TemplateStorageService.keyExcelLabName, excelLabName);
    await prefs.setString(
        TemplateStorageService.keyExcelSheetTitle, excelSheetTitle);
    await PostgresSyncService.instance.saveInstitutionalConfig(
      toConfig(),
      excelLabName: excelLabName,
      excelSheetTitle: excelSheetTitle,
    );
  }

  /// Saves the default subject (`asunto`) used by Pedido de Materiales.
  Future<void> saveOrderDefaultAsunto(String asunto) async {
    orderDefaultAsunto = asunto.trim().isEmpty
        ? defaultOrderAsunto
        : asunto.trim();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
        TemplateStorageService.keyOrderAsunto, orderDefaultAsunto);
    await PostgresSyncService.instance.saveInstitutionalConfig(
      toConfig(),
      orderDefaultAsunto: orderDefaultAsunto,
    );
  }

  /// Validates and atomically replaces the active custom Word template.
  /// Throws [TemplateOperationException] if invalid; keeps prior template intact.
  Future<TemplateMetadata> setCustomWordTemplate(
    Uint8List bytes,
    String fileName,
  ) async {
    final metadata = await _storage.saveCustomWordTemplate(
      bytes: bytes,
      fileName: fileName,
    );
    final prefs = await SharedPreferences.getInstance();
    customWordPath = prefs.getString(TemplateStorageService.keyCustomWordPath);
    customWordName = metadata.displayName;
    customWordUploadedAt = metadata.uploadedAt;
    customWordSizeBytes = metadata.sizeBytes;
    isWordTemplateMissing = false;
    missingWordTemplateName = null;
    return metadata;
  }

  Future<void> resetWordTemplate() async {
    await _storage.safeDeleteFile(customWordPath);
    customWordPath = null;
    customWordName = null;
    customWordUploadedAt = null;
    customWordSizeBytes = null;
    isWordTemplateMissing = false;
    missingWordTemplateName = null;
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(TemplateStorageService.keyCustomWordPath);
    await prefs.remove(TemplateStorageService.keyCustomWordName);
    await prefs.remove(TemplateStorageService.keyCustomWordUploadedAt);
    await prefs.remove(TemplateStorageService.keyCustomWordSizeBytes);
  }

  /// Validates and atomically replaces the active custom Order Word template.
  Future<TemplateMetadata> setCustomOrderWordTemplate(
    Uint8List bytes,
    String fileName,
  ) async {
    final metadata = await _storage.saveCustomOrderWordTemplate(
      bytes: bytes,
      fileName: fileName,
    );
    final prefs = await SharedPreferences.getInstance();
    customOrderWordPath =
        prefs.getString(TemplateStorageService.keyCustomOrderWordPath);
    customOrderWordName = metadata.displayName;
    customOrderWordUploadedAt = metadata.uploadedAt;
    customOrderWordSizeBytes = metadata.sizeBytes;
    isOrderWordTemplateMissing = false;
    missingOrderWordTemplateName = null;
    return metadata;
  }

  Future<void> resetOrderWordTemplate() async {
    await _storage.safeDeleteFile(customOrderWordPath);
    customOrderWordPath = null;
    customOrderWordName = null;
    customOrderWordUploadedAt = null;
    customOrderWordSizeBytes = null;
    isOrderWordTemplateMissing = false;
    missingOrderWordTemplateName = null;
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(TemplateStorageService.keyCustomOrderWordPath);
    await prefs.remove(TemplateStorageService.keyCustomOrderWordName);
    await prefs.remove(TemplateStorageService.keyCustomOrderWordUploadedAt);
    await prefs.remove(TemplateStorageService.keyCustomOrderWordSizeBytes);
  }

  /// Returns active Word template bytes for Material Order requests.
  Future<Uint8List> getOrderWordTemplateBytes() async {
    if (customOrderWordPath != null && !isOrderWordTemplateMissing) {
      final f = File(customOrderWordPath!);
      if (await f.exists()) {
        try {
          final bytes = await f.readAsBytes();
          final check = DocxTemplateService.validateAndInspectDocx(
            bytes,
            fileName: customOrderWordName,
          );
          if (check.isValid) {
            return bytes;
          }
          debugPrint(
              'InstitutionalSettings: custom Order Word template invalid (${check.summary}); using default fallback.');
        } catch (e) {
          debugPrint(
              'InstitutionalSettings: error reading custom Order Word template ($e); using default fallback.');
        }
      } else {
        isOrderWordTemplateMissing = true;
        missingOrderWordTemplateName =
            customOrderWordName ?? 'Plantilla de pedido';
      }
    }
    return _storage.loadDefaultWordTemplateBytes();
  }

  /// Validates and atomically replaces the active custom Excel template.
  Future<TemplateMetadata> setCustomExcelTemplate(
    Uint8List bytes,
    String fileName,
  ) async {
    final metadata = await _storage.saveCustomExcelTemplate(
      bytes: bytes,
      fileName: fileName,
    );
    final prefs = await SharedPreferences.getInstance();
    customExcelPath =
        prefs.getString(TemplateStorageService.keyCustomExcelPath);
    customExcelName = metadata.displayName;
    customExcelUploadedAt = metadata.uploadedAt;
    customExcelSizeBytes = metadata.sizeBytes;
    isExcelTemplateMissing = false;
    missingExcelTemplateName = null;
    return metadata;
  }

  Future<void> resetExcelTemplate() async {
    await _storage.safeDeleteFile(customExcelPath);
    customExcelPath = null;
    customExcelName = null;
    customExcelUploadedAt = null;
    customExcelSizeBytes = null;
    isExcelTemplateMissing = false;
    missingExcelTemplateName = null;
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(TemplateStorageService.keyCustomExcelPath);
    await prefs.remove(TemplateStorageService.keyCustomExcelName);
    await prefs.remove(TemplateStorageService.keyCustomExcelUploadedAt);
    await prefs.remove(TemplateStorageService.keyCustomExcelSizeBytes);
  }

  /// Returns active Word template bytes.
  ///
  /// If a custom template is registered, validates its integrity before using
  /// it. If missing or corrupted on disk, falls back gracefully to the bundled
  /// default template and logs the diagnostic reason.
  Future<Uint8List> getWordTemplateBytes() async {
    if (customWordPath != null && !isWordTemplateMissing) {
      final f = File(customWordPath!);
      if (await f.exists()) {
        try {
          final bytes = await f.readAsBytes();
          final check = DocxTemplateService.validateAndInspectDocx(
            bytes,
            fileName: customWordName,
          );
          if (check.isValid) {
            return bytes;
          }
          debugPrint(
              'InstitutionalSettings: custom Word template invalid at runtime (${check.summary}); using default fallback.');
        } catch (e) {
          debugPrint(
              'InstitutionalSettings: error reading custom Word template ($e); using default fallback.');
        }
      } else {
        isWordTemplateMissing = true;
        missingWordTemplateName = customWordName ?? 'Plantilla personalizada';
      }
    }
    return _storage.loadDefaultWordTemplateBytes();
  }

  Future<Uint8List> getExcelTemplateBytes() async {
    if (customExcelPath != null && !isExcelTemplateMissing) {
      final f = File(customExcelPath!);
      if (await f.exists()) {
        try {
          final bytes = await f.readAsBytes();
          final check = DocxTemplateService.validateExcelTemplate(
            bytes,
            fileName: customExcelName,
          );
          if (check.isValid) {
            return bytes;
          }
          debugPrint(
              'InstitutionalSettings: custom Excel template invalid (${check.summary}); using default fallback.');
        } catch (e) {
          debugPrint(
              'InstitutionalSettings: error reading custom Excel template ($e); using default fallback.');
        }
      } else {
        isExcelTemplateMissing = true;
        missingExcelTemplateName = customExcelName ?? 'Plantilla Excel';
      }
    }
    return _storage.loadDefaultExcelTemplateBytes();
  }
}

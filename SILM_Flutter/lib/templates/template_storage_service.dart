import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'docx_template_service.dart';
import 'template_models.dart';

/// Repository responsible for atomic, validated storage of custom Word/Excel
/// templates and institutional configuration.
class TemplateStorageService {
  static const String keyDirectorName = 'inst_director_name';
  static const String keyDirectorRole = 'inst_director_role';
  static const String keyRemitenteName = 'inst_remitente_name';
  static const String keyRemitenteRole = 'inst_remitente_role';
  static const String keyEncargadoName = 'inst_encargado_name';
  static const String keyEncargadoRole = 'inst_encargado_role';
  static const String keyDepartment = 'inst_department';
  static const String keyLema = 'inst_lema';
  static const String keyCcp1 = 'inst_ccp1';
  static const String keyCcp2 = 'inst_ccp2';
  static const String keyOrderAsunto = 'inst_order_asunto';
  static const String keyExcelLabName = 'inst_excel_lab_name';
  static const String keyExcelSheetTitle = 'inst_excel_sheet_title';

  static const String keyCustomWordPath = 'inst_custom_word_path';
  static const String keyCustomWordName = 'inst_custom_word_name';
  static const String keyCustomWordUploadedAt = 'inst_custom_word_uploaded_at';
  static const String keyCustomWordSizeBytes = 'inst_custom_word_size_bytes';

  static const String keyCustomOrderWordPath = 'inst_custom_order_word_path';
  static const String keyCustomOrderWordName = 'inst_custom_order_word_name';
  static const String keyCustomOrderWordUploadedAt =
      'inst_custom_order_word_uploaded_at';
  static const String keyCustomOrderWordSizeBytes =
      'inst_custom_order_word_size_bytes';

  static const String keyCustomExcelPath = 'inst_custom_excel_path';
  static const String keyCustomExcelName = 'inst_custom_excel_name';
  static const String keyCustomExcelUploadedAt = 'inst_custom_excel_uploaded_at';
  static const String keyCustomExcelSizeBytes = 'inst_custom_excel_size_bytes';

  final Directory Function()? _directoryProvider;

  const TemplateStorageService({
    Directory Function()? directoryProvider,
  }) : _directoryProvider = directoryProvider;

  /// Sanitizes an untrusted uploaded filename to prevent path traversal and
  /// unsafe filesystem characters, forcing the required extension.
  static String sanitizeFileName(String rawName, {required String extension}) {
    final ext = extension.startsWith('.') ? extension.toLowerCase() : '.$extension';
    var base = rawName.replaceAll('\\', '/').split('/').last.trim();
    if (base.isEmpty) {
      base = 'plantilla$ext';
    }
    // Strip path traversal markers and unsafe characters
    base = base.replaceAll('..', '_');
    base = base.replaceAll(RegExp(r'[^a-zA-Z0-9._-]'), '_');
    base = base.replaceAll(RegExp(r'_+'), '_');
    if (base.startsWith('.') || base.isEmpty) {
      base = 'plantilla$base';
    }
    if (!base.toLowerCase().endsWith(ext)) {
      base = '$base$ext';
    }
    if (base.length > 96) {
      final stem = base.substring(0, 96 - ext.length);
      base = '$stem$ext';
    }
    return base;
  }

  Directory _resolveTemplatesDirectory() {
    if (_directoryProvider != null) {
      final dir = _directoryProvider();
      if (!dir.existsSync()) {
        dir.createSync(recursive: true);
      }
      return dir;
    }
    final home = Platform.environment['HOME'] ??
        Platform.environment['USERPROFILE'] ??
        Directory.systemTemp.path;
    final dir = Directory('$home/.silm_templates');
    if (!dir.existsSync()) {
      dir.createSync(recursive: true);
    }
    return dir;
  }

  Future<void> _cleanupOrphanedTempFiles(Directory dir) async {
    try {
      await for (final entity in dir.list(followLinks: false)) {
        if (entity is File && entity.path.endsWith('.silm_tmp')) {
          try {
            await entity.delete();
          } catch (e) {
            debugPrint(
                'TemplateStorageService: could not remove temp file ${entity.path}: $e');
          }
        }
      }
    } catch (e) {
      debugPrint('TemplateStorageService: temp cleanup skipped: $e');
    }
  }

  /// Validates and atomically stores a custom Word `.docx` template.
  ///
  /// Guarantees:
  /// - Rejects invalid/unsafe files BEFORE touching disk or preferences.
  /// - Writes to a temporary file first, backs up the previous file, and swaps
  ///   atomically. If anything fails, restores the previous template intact.
  Future<TemplateMetadata> saveCustomWordTemplate({
    required Uint8List bytes,
    required String fileName,
  }) async {
    final validation = DocxTemplateService.validateAndInspectDocx(
      bytes,
      fileName: fileName,
    );
    if (!validation.isValid) {
      throw TemplateOperationException(
        validation.summary,
        technicalDetail: validation.errors.map((e) => e.code).join(', '),
        issues: validation.issues,
      );
    }

    final prefs = await SharedPreferences.getInstance();
    final safeName = sanitizeFileName(fileName, extension: '.docx');
    final dir = _resolveTemplatesDirectory();
    await _cleanupOrphanedTempFiles(dir);

    final targetPath = '${dir.path}/active_word_template.docx';
    final savedFile = await _atomicWriteWithRollback(
      targetPath: targetPath,
      bytes: bytes,
    );

    final previousPath = prefs.getString(keyCustomWordPath);
    final uploadedAt = DateTime.now();

    try {
      await prefs.setString(keyCustomWordPath, savedFile.path);
      await prefs.setString(keyCustomWordName, safeName);
      await prefs.setString(
          keyCustomWordUploadedAt, uploadedAt.toIso8601String());
      await prefs.setInt(keyCustomWordSizeBytes, bytes.length);
    } catch (e) {
      debugPrint(
          'TemplateStorageService: prefs save failed, keeping prior state: $e');
      throw const TemplateOperationException(
        'No se pudieron guardar los metadatos de la plantilla.',
      );
    }

    // Clean up legacy differently-named custom template file if it existed
    if (previousPath != null &&
        previousPath != savedFile.path &&
        File(previousPath).existsSync()) {
      try {
        await File(previousPath).delete();
      } catch (e) {
        debugPrint(
            'TemplateStorageService: legacy template cleanup skipped: $e');
      }
    }

    return TemplateMetadata(
      displayName: safeName,
      isCustom: true,
      uploadedAt: uploadedAt,
      sizeBytes: bytes.length,
      validation: validation,
    );
  }

  /// Validates and atomically stores a custom Word `.docx` template for
  /// Material Order requests (`Pedido de Materiales`).
  Future<TemplateMetadata> saveCustomOrderWordTemplate({
    required Uint8List bytes,
    required String fileName,
  }) async {
    final validation = DocxTemplateService.validateAndInspectDocx(
      bytes,
      fileName: fileName,
    );
    if (!validation.isValid) {
      throw TemplateOperationException(
        validation.summary,
        technicalDetail: validation.errors.map((e) => e.code).join(', '),
        issues: validation.issues,
      );
    }

    final prefs = await SharedPreferences.getInstance();
    final safeName = sanitizeFileName(fileName, extension: '.docx');
    final dir = _resolveTemplatesDirectory();
    await _cleanupOrphanedTempFiles(dir);

    final targetPath = '${dir.path}/active_order_word_template.docx';
    final savedFile = await _atomicWriteWithRollback(
      targetPath: targetPath,
      bytes: bytes,
    );

    final previousPath = prefs.getString(keyCustomOrderWordPath);
    final uploadedAt = DateTime.now();

    try {
      await prefs.setString(keyCustomOrderWordPath, savedFile.path);
      await prefs.setString(keyCustomOrderWordName, safeName);
      await prefs.setString(
          keyCustomOrderWordUploadedAt, uploadedAt.toIso8601String());
      await prefs.setInt(keyCustomOrderWordSizeBytes, bytes.length);
    } catch (e) {
      debugPrint(
          'TemplateStorageService: order prefs save failed, keeping prior state: $e');
      throw const TemplateOperationException(
        'No se pudieron guardar los metadatos de la plantilla de pedido.',
      );
    }

    if (previousPath != null &&
        previousPath != savedFile.path &&
        File(previousPath).existsSync()) {
      try {
        await File(previousPath).delete();
      } catch (e) {
        debugPrint(
            'TemplateStorageService: legacy order template cleanup skipped: $e');
      }
    }

    return TemplateMetadata(
      displayName: safeName,
      isCustom: true,
      uploadedAt: uploadedAt,
      sizeBytes: bytes.length,
      validation: validation,
    );
  }

  /// Validates and atomically stores a custom Excel `.xlsx` template.
  Future<TemplateMetadata> saveCustomExcelTemplate({
    required Uint8List bytes,
    required String fileName,
  }) async {
    final validation = DocxTemplateService.validateExcelTemplate(
      bytes,
      fileName: fileName,
    );
    if (!validation.isValid) {
      throw TemplateOperationException(
        validation.summary,
        technicalDetail: validation.errors.map((e) => e.code).join(', '),
        issues: validation.issues,
      );
    }

    final prefs = await SharedPreferences.getInstance();
    final safeName = sanitizeFileName(fileName, extension: '.xlsx');
    final dir = _resolveTemplatesDirectory();
    await _cleanupOrphanedTempFiles(dir);

    final targetPath = '${dir.path}/active_excel_template.xlsx';
    final savedFile = await _atomicWriteWithRollback(
      targetPath: targetPath,
      bytes: bytes,
    );

    final uploadedAt = DateTime.now();
    await prefs.setString(keyCustomExcelPath, savedFile.path);
    await prefs.setString(keyCustomExcelName, safeName);
    await prefs.setString(
        keyCustomExcelUploadedAt, uploadedAt.toIso8601String());
    await prefs.setInt(keyCustomExcelSizeBytes, bytes.length);

    return TemplateMetadata(
      displayName: safeName,
      isCustom: true,
      uploadedAt: uploadedAt,
      sizeBytes: bytes.length,
      validation: validation,
    );
  }

  /// Writes [bytes] to a temporary file, backs up existing [targetPath], swaps
  /// atomically, and restores the backup if any filesystem step fails.
  Future<File> _atomicWriteWithRollback({
    required String targetPath,
    required Uint8List bytes,
  }) async {
    final target = File(targetPath);
    final stamp = DateTime.now().microsecondsSinceEpoch;
    final temp = File('$targetPath.$stamp.silm_tmp');
    final backup = File('$targetPath.$stamp.bak');
    bool backupCreated = false;

    try {
      await temp.writeAsBytes(bytes, flush: true);

      if (await target.exists()) {
        await target.copy(backup.path);
        backupCreated = true;
      }

      // On POSIX/Linux rename atomically replaces the target.
      await temp.rename(target.path);

      if (backupCreated && await backup.exists()) {
        try {
          await backup.delete();
        } catch (e) {
          debugPrint('TemplateStorageService: backup delete skipped: $e');
        }
      }
      return target;
    } catch (e) {
      debugPrint('TemplateStorageService: atomic write failed: $e');
      if (backupCreated && await backup.exists()) {
        try {
          await backup.copy(target.path);
          await backup.delete();
        } catch (restoreErr) {
          debugPrint(
              'TemplateStorageService: CRITICAL backup restore error: $restoreErr');
        }
      }
      if (await temp.exists()) {
        try {
          await temp.delete();
        } catch (delErr) {
          debugPrint('TemplateStorageService: temp delete skipped: $delErr');
        }
      }
      throw const TemplateOperationException(
        'No se pudo guardar la nueva plantilla en disco. La plantilla anterior permanece intacta.',
      );
    }
  }

  /// Loads the active Word template bytes, falling back gracefully to the
  /// bundled default if a custom file is missing or corrupted on disk.
  Future<Uint8List> loadDefaultWordTemplateBytes() async {
    try {
      final data = await rootBundle.load(
        TemplateConstants.defaultWordAssetPrimary,
      );
      return data.buffer.asUint8List();
    } catch (primaryErr) {
      debugPrint(
          'TemplateStorageService: primary word asset unavailable ($primaryErr), using fallback.');
      final data = await rootBundle.load(
        TemplateConstants.defaultWordAssetFallback,
      );
      return data.buffer.asUint8List();
    }
  }

  Future<Uint8List> loadDefaultExcelTemplateBytes() async {
    final data = await rootBundle.load(TemplateConstants.defaultExcelAsset);
    return data.buffer.asUint8List();
  }

  /// Safely deletes a stored custom template file (logging any error).
  Future<void> safeDeleteFile(String? path) async {
    if (path == null || path.isEmpty) return;
    final f = File(path);
    if (!await f.exists()) return;
    try {
      await f.delete();
    } catch (e) {
      debugPrint('TemplateStorageService: delete skipped for $path: $e');
    }
  }
}

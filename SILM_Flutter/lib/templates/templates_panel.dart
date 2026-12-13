import 'dart:io';

import 'package:excel/excel.dart' as excel_pkg;
import 'package:file_selector/file_selector.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../institutional_settings.dart';
import '../theme.dart';
import 'docx_template_service.dart';
import 'template_models.dart';

/// Identifies which official SILM template is currently selected in the panel.
enum OfficialTemplateKind {
  inventoryWord,
  orderWord,
  controlExcel,
}

class _ExcelPreviewData {
  final String sheetName;
  final List<List<String>> rows;

  const _ExcelPreviewData({required this.sheetName, required this.rows});
}

class _ExcelColumnSpec {
  final String col;
  final String header;
  final String description;

  const _ExcelColumnSpec(this.col, this.header, this.description);
}

const List<_ExcelColumnSpec> _excelColumns = [
  _ExcelColumnSpec('B', 'Folio', 'Identificador consecutivo CMI-XXX.'),
  _ExcelColumnSpec('C', 'Fecha', 'Fecha de registro de la impresión.'),
  _ExcelColumnSpec('D', 'Solicitante', 'Tipo de usuario (Docente / Estudiante).'),
  _ExcelColumnSpec('E', 'Nombre', 'Nombre completo de quien solicita.'),
  _ExcelColumnSpec('F', 'No. Control / Empleado', 'Matrícula o número de empleado.'),
  _ExcelColumnSpec('G', 'Proyecto', 'Nombre de la pieza o proyecto.'),
  _ExcelColumnSpec('H', 'Archivo', 'Nombre del archivo .gcode / .3mf.'),
  _ExcelColumnSpec('I', 'Impresora Utilizada', 'Equipo asignado en el taller.'),
  _ExcelColumnSpec('J', 'Tiempo de Impresión', 'Duración total estimada/real.'),
  _ExcelColumnSpec('K', 'Consumo de Material (g)', 'Gramos consumidos en la tanda.'),
  _ExcelColumnSpec('L', 'Comentarios', 'Notas técnicas o incidencias.'),
];

/// Dedicated, macOS-style panel for managing, validating, editing, and
/// previewing ALL three official SILM templates in one unified workspace:
///   1. Oficio de Inventario (.docx)
///   2. Solicitud de Pedido de Materiales (.docx)
///   3. Control de Impresiones CMI (.xlsx)
class TemplatesPanel extends StatefulWidget {
  final VoidCallback? onToggleMenu;
  final VoidCallback? onHoverMenu;
  final bool isPinned;
  final OfficialTemplateKind initialKind;

  const TemplatesPanel({
    super.key,
    this.onToggleMenu,
    this.onHoverMenu,
    this.isPinned = false,
    this.initialKind = OfficialTemplateKind.inventoryWord,
  });

  @override
  State<TemplatesPanel> createState() => _TemplatesPanelState();
}

class _TemplatesPanelState extends State<TemplatesPanel> {
  late OfficialTemplateKind _selectedKind;

  // Context-aware tab index inside the selected template:
  //   Word templates: 0=Plantilla, 1=Autoridades, 2=Marcadores
  //   Excel template: 0=Plantilla, 1=Datos del libro, 2=Columnas
  int _activeTab = 0;

  double _previewZoom = 1.0;
  bool _showMargins = true;
  bool _showSampleValues = true;

  bool _loading = true;
  bool _busyUploading = false;
  bool _savingConfig = false;
  bool _isDirty = false;

  // Shared Word institutional controllers
  final _directorCtrl = TextEditingController();
  final _directorRoleCtrl = TextEditingController();
  final _encargadoCtrl = TextEditingController();
  final _encargadoRoleCtrl = TextEditingController();
  final _remitenteCtrl = TextEditingController();
  final _remitenteRoleCtrl = TextEditingController();
  final _departmentCtrl = TextEditingController();
  final _lemaCtrl = TextEditingController();
  final _ccp1Ctrl = TextEditingController();
  final _ccp2Ctrl = TextEditingController();

  // Order Word specific controller
  final _orderAsuntoCtrl = TextEditingController();

  // Excel specific controllers
  final _excelLabCtrl = TextEditingController();
  final _excelSheetTitleCtrl = TextEditingController();

  // State: Inventory Word (.docx)
  TemplateValidationResult? _invWordValidation;
  String? _customInvWordName;
  DateTime? _customInvWordUploadedAt;
  int _invWordSizeBytes = 0;
  bool _isInvWordMissing = false;
  String? _missingInvWordName;

  // State: Order Word (.docx)
  TemplateValidationResult? _orderWordValidation;
  String? _customOrderWordName;
  DateTime? _customOrderWordUploadedAt;
  int _orderWordSizeBytes = 0;
  bool _isOrderWordMissing = false;
  String? _missingOrderWordName;

  // State: Control Excel (.xlsx)
  String? _customExcelName;
  DateTime? _customExcelUploadedAt;
  int _excelSizeBytes = 0;
  bool _isExcelMissing = false;
  String? _missingExcelName;
  Future<_ExcelPreviewData>? _excelPreviewFuture;

  // Last upload feedback per template kind
  final Map<OfficialTemplateKind, (String, List<TemplateValidationIssue>, bool)>
      _feedbackByKind = {};

  @override
  void initState() {
    super.initState();
    _selectedKind = widget.initialKind;
    _loadAll();
  }

  @override
  void dispose() {
    _directorCtrl.dispose();
    _directorRoleCtrl.dispose();
    _encargadoCtrl.dispose();
    _encargadoRoleCtrl.dispose();
    _remitenteCtrl.dispose();
    _remitenteRoleCtrl.dispose();
    _departmentCtrl.dispose();
    _lemaCtrl.dispose();
    _ccp1Ctrl.dispose();
    _ccp2Ctrl.dispose();
    _orderAsuntoCtrl.dispose();
    _excelLabCtrl.dispose();
    _excelSheetTitleCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadAll() async {
    final inst = InstitutionalSettings.instance;
    await inst.load();

    final invBytes = await inst.getWordTemplateBytes();
    final invValidation = DocxTemplateService.validateAndInspectDocx(
      invBytes,
      fileName: inst.customWordName ?? 'plantilla_inventario.docx',
    );

    final orderBytes = await inst.getOrderWordTemplateBytes();
    final orderValidation = DocxTemplateService.validateAndInspectDocx(
      orderBytes,
      fileName: inst.customOrderWordName ?? 'plantilla_pedido_materiales.docx',
    );

    if (!mounted) return;
    setState(() {
      _syncControllersFrom(inst);

      _customInvWordName = inst.customWordName;
      _customInvWordUploadedAt = inst.customWordUploadedAt;
      _invWordSizeBytes = inst.customWordSizeBytes ?? invBytes.length;
      _isInvWordMissing = inst.isWordTemplateMissing;
      _missingInvWordName = inst.missingWordTemplateName;
      _invWordValidation = invValidation;

      _customOrderWordName = inst.customOrderWordName;
      _customOrderWordUploadedAt = inst.customOrderWordUploadedAt;
      _orderWordSizeBytes = inst.customOrderWordSizeBytes ?? orderBytes.length;
      _isOrderWordMissing = inst.isOrderWordTemplateMissing;
      _missingOrderWordName = inst.missingOrderWordTemplateName;
      _orderWordValidation = orderValidation;

      _customExcelName = inst.customExcelName;
      _customExcelUploadedAt = inst.customExcelUploadedAt;
      _excelSizeBytes = inst.customExcelSizeBytes ?? 0;
      _isExcelMissing = inst.isExcelTemplateMissing;
      _missingExcelName = inst.missingExcelTemplateName;
      _excelPreviewFuture = _loadExcelPreview();

      _isDirty = false;
      _loading = false;
    });
  }

  void _syncControllersFrom(InstitutionalSettings inst) {
    _directorCtrl.text = inst.directorName;
    _directorRoleCtrl.text = inst.directorRole;
    _encargadoCtrl.text = inst.encargadoName;
    _encargadoRoleCtrl.text = inst.encargadoRole;
    _remitenteCtrl.text = inst.remitenteName;
    _remitenteRoleCtrl.text = inst.remitenteRole;
    _departmentCtrl.text = inst.department;
    _lemaCtrl.text = inst.lema;
    _ccp1Ctrl.text = inst.ccp1;
    _ccp2Ctrl.text = inst.ccp2;
    _orderAsuntoCtrl.text = inst.orderDefaultAsunto;
    _excelLabCtrl.text = inst.excelLabName;
    _excelSheetTitleCtrl.text = inst.excelSheetTitle;
  }

  InstitutionalConfig _currentDraftConfig() {
    return InstitutionalConfig(
      directorName: _directorCtrl.text.trim(),
      directorRole: _directorRoleCtrl.text.trim(),
      encargadoName: _encargadoCtrl.text.trim(),
      encargadoRole: _encargadoRoleCtrl.text.trim(),
      remitenteName: _remitenteCtrl.text.trim(),
      remitenteRole: _remitenteRoleCtrl.text.trim(),
      department: _departmentCtrl.text.trim(),
      lema: _lemaCtrl.text.trim(),
      ccp1: _ccp1Ctrl.text.trim(),
      ccp2: _ccp2Ctrl.text.trim(),
    );
  }

  Future<_ExcelPreviewData> _loadExcelPreview() async {
    final bytes = await InstitutionalSettings.instance.getExcelTemplateBytes();
    final workbook = excel_pkg.Excel.decodeBytes(bytes);
    if (workbook.tables.isEmpty) {
      throw const FormatException('La plantilla Excel no contiene hojas.');
    }
    final sheet = workbook.tables.values.first;
    final rows = sheet.rows
        .map((row) => row.map((cell) => cell?.value?.toString() ?? '').toList())
        .toList();
    return _ExcelPreviewData(sheetName: sheet.sheetName, rows: rows);
  }

  void _onFieldChanged() {
    if (!mounted) return;
    setState(() => _isDirty = true);
  }

  void _discardChanges() {
    setState(() {
      _syncControllersFrom(InstitutionalSettings.instance);
      _isDirty = false;
    });
  }

  Future<void> _saveCurrentConfig() async {
    setState(() => _savingConfig = true);
    try {
      final inst = InstitutionalSettings.instance;
      if (_selectedKind == OfficialTemplateKind.controlExcel) {
        await inst.saveExcelSettings(
          department: _departmentCtrl.text,
          labName: _excelLabCtrl.text,
          sheetTitle: _excelSheetTitleCtrl.text,
        );
      } else {
        await inst.saveConfig(_currentDraftConfig());
        if (_selectedKind == OfficialTemplateKind.orderWord) {
          await inst.saveOrderDefaultAsunto(_orderAsuntoCtrl.text);
        }
      }
      if (!mounted) return;
      setState(() {
        _isDirty = false;
        _savingConfig = false;
      });
      _showToast(_selectedKind == OfficialTemplateKind.controlExcel
          ? 'Datos del libro Excel guardados correctamente.'
          : 'Datos institucionales guardados correctamente.');
    } catch (e) {
      debugPrint('TemplatesPanel: save config error: $e');
      if (!mounted) return;
      setState(() => _savingConfig = false);
      _showToast('No se pudieron guardar los cambios.', isError: true);
    }
  }

  // ---------------------------------------------------------------------------
  // UPLOAD / DOWNLOAD / RESET (dispatched per selected template kind)
  // ---------------------------------------------------------------------------
  Future<void> _uploadForSelectedKind() async {
    final kind = _selectedKind;
    final isExcel = kind == OfficialTemplateKind.controlExcel;
    final typeGroup = XTypeGroup(
      label: isExcel ? 'Libros de Excel (*.xlsx)' : 'Documentos Word (*.docx)',
      extensions: [isExcel ? 'xlsx' : 'docx'],
    );
    final file = await openFile(acceptedTypeGroups: [typeGroup]);
    if (file == null) return;

    setState(() {
      _busyUploading = true;
      _feedbackByKind.remove(kind);
    });

    try {
      final bytes = await file.readAsBytes();
      final inst = InstitutionalSettings.instance;

      if (kind == OfficialTemplateKind.inventoryWord) {
        final metadata = await inst.setCustomWordTemplate(bytes, file.name);
        if (!mounted) return;
        setState(() {
          _busyUploading = false;
          _customInvWordName = metadata.displayName;
          _customInvWordUploadedAt = metadata.uploadedAt;
          _invWordSizeBytes = metadata.sizeBytes;
          _isInvWordMissing = false;
          _missingInvWordName = null;
          _invWordValidation = metadata.validation;
          _recordWarnings(kind, metadata);
        });
        _showToast('Plantilla de Inventario activada: ${metadata.displayName}');
      } else if (kind == OfficialTemplateKind.orderWord) {
        final metadata =
            await inst.setCustomOrderWordTemplate(bytes, file.name);
        if (!mounted) return;
        setState(() {
          _busyUploading = false;
          _customOrderWordName = metadata.displayName;
          _customOrderWordUploadedAt = metadata.uploadedAt;
          _orderWordSizeBytes = metadata.sizeBytes;
          _isOrderWordMissing = false;
          _missingOrderWordName = null;
          _orderWordValidation = metadata.validation;
          _recordWarnings(kind, metadata);
        });
        _showToast(
            'Plantilla de Pedido de Materiales activada: ${metadata.displayName}');
      } else {
        final metadata = await inst.setCustomExcelTemplate(bytes, file.name);
        if (!mounted) return;
        setState(() {
          _busyUploading = false;
          _customExcelName = metadata.displayName;
          _customExcelUploadedAt = metadata.uploadedAt;
          _excelSizeBytes = metadata.sizeBytes;
          _isExcelMissing = false;
          _missingExcelName = null;
          _excelPreviewFuture = _loadExcelPreview();
        });
        _showToast('Plantilla Excel activada: ${metadata.displayName}');
      }
    } on TemplateOperationException catch (e) {
      if (!mounted) return;
      setState(() {
        _busyUploading = false;
        _feedbackByKind[kind] = (e.userMessage, e.issues, true);
      });
      _showToast(e.userMessage, isError: true);
    } catch (e) {
      debugPrint('TemplatesPanel: upload error ($kind): $e');
      if (!mounted) return;
      setState(() {
        _busyUploading = false;
        _feedbackByKind[kind] = (
          'No se pudo procesar el archivo seleccionado',
          const [
            TemplateValidationIssue(
              severity: TemplateIssueSeverity.error,
              code: 'READ_ERROR',
              title: 'Error de lectura del archivo',
              detail:
                  'El sistema no pudo leer el archivo desde la ubicación indicada.',
              suggestion:
                  'Verifica que el archivo no esté bloqueado por otro programa y vuelve a intentarlo.',
            ),
          ],
          true,
        );
      });
    }
  }

  void _recordWarnings(OfficialTemplateKind kind, TemplateMetadata metadata) {
    final warnings = metadata.validation?.warnings ?? const [];
    if (warnings.isNotEmpty) {
      _feedbackByKind[kind] = (
        'Plantilla "${metadata.displayName}" activada con ${warnings.length} advertencia${warnings.length == 1 ? '' : 's'}',
        warnings,
        false,
      );
    } else {
      _feedbackByKind.remove(kind);
    }
  }

  Future<void> _downloadForSelectedKind() async {
    final kind = _selectedKind;
    try {
      final inst = InstitutionalSettings.instance;
      final List<int> bytes;
      final String suggestedName;
      final String ext;

      if (kind == OfficialTemplateKind.inventoryWord) {
        bytes = await inst.getWordTemplateBytes();
        suggestedName = _customInvWordName ?? 'plantilla_inventario_3d.docx';
        ext = 'docx';
      } else if (kind == OfficialTemplateKind.orderWord) {
        bytes = await inst.getOrderWordTemplateBytes();
        suggestedName =
            _customOrderWordName ?? 'plantilla_pedido_materiales.docx';
        ext = 'docx';
      } else {
        bytes = await inst.getExcelTemplateBytes();
        suggestedName = _customExcelName ?? 'plantilla_cmi_impresiones.xlsx';
        ext = 'xlsx';
      }

      final location = await getSaveLocation(
        suggestedName: suggestedName,
        acceptedTypeGroups: [
          XTypeGroup(label: ext.toUpperCase(), extensions: [ext]),
        ],
      );
      if (location == null) return;
      await File(location.path).writeAsBytes(bytes, flush: true);
      if (!mounted) return;
      _showToast('Plantilla descargada en ${location.path}');
    } catch (e) {
      debugPrint('TemplatesPanel: download error ($kind): $e');
      if (!mounted) return;
      _showToast('No se pudo descargar la plantilla.', isError: true);
    }
  }

  Future<void> _resetForSelectedKind() async {
    final kind = _selectedKind;
    setState(() => _busyUploading = true);
    try {
      final inst = InstitutionalSettings.instance;
      if (kind == OfficialTemplateKind.inventoryWord) {
        await inst.resetWordTemplate();
        final bytes = await inst.getWordTemplateBytes();
        final val = DocxTemplateService.validateAndInspectDocx(
          bytes,
          fileName: 'plantilla_inventario.docx',
        );
        if (!mounted) return;
        setState(() {
          _busyUploading = false;
          _customInvWordName = null;
          _customInvWordUploadedAt = null;
          _invWordSizeBytes = bytes.length;
          _isInvWordMissing = false;
          _missingInvWordName = null;
          _invWordValidation = val;
          _feedbackByKind.remove(kind);
        });
      } else if (kind == OfficialTemplateKind.orderWord) {
        await inst.resetOrderWordTemplate();
        final bytes = await inst.getOrderWordTemplateBytes();
        final val = DocxTemplateService.validateAndInspectDocx(
          bytes,
          fileName: 'plantilla_pedido_materiales.docx',
        );
        if (!mounted) return;
        setState(() {
          _busyUploading = false;
          _customOrderWordName = null;
          _customOrderWordUploadedAt = null;
          _orderWordSizeBytes = bytes.length;
          _isOrderWordMissing = false;
          _missingOrderWordName = null;
          _orderWordValidation = val;
          _feedbackByKind.remove(kind);
        });
      } else {
        await inst.resetExcelTemplate();
        if (!mounted) return;
        setState(() {
          _busyUploading = false;
          _customExcelName = null;
          _customExcelUploadedAt = null;
          _excelSizeBytes = 0;
          _isExcelMissing = false;
          _missingExcelName = null;
          _excelPreviewFuture = _loadExcelPreview();
          _feedbackByKind.remove(kind);
        });
      }
      _showToast('Se restauró la plantilla predeterminada.');
    } catch (e) {
      debugPrint('TemplatesPanel: reset error ($kind): $e');
      if (!mounted) return;
      setState(() => _busyUploading = false);
      _showToast('No se pudo restaurar la plantilla predeterminada.',
          isError: true);
    }
  }

  void _copyToken(String token) {
    Clipboard.setData(ClipboardData(text: token));
    _showToast('Marcador copiado: $token');
  }

  void _showToast(String message, {bool isError = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        behavior: SnackBarBehavior.floating,
        backgroundColor: isError ? const Color(0xFFB42318) : null,
        duration: Duration(seconds: isError ? 5 : 3),
      ),
    );
  }

  String _formatBytes(int bytes) {
    if (bytes <= 0) return '—';
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
    return '${(bytes / (1024 * 1024)).toStringAsFixed(2)} MB';
  }

  String _formatDate(DateTime? dt) {
    if (dt == null) return 'Incluida en SILM';
    final d = dt.day.toString().padLeft(2, '0');
    final m = dt.month.toString().padLeft(2, '0');
    final h = dt.hour.toString().padLeft(2, '0');
    final min = dt.minute.toString().padLeft(2, '0');
    return '$d/$m/${dt.year} · $h:$min';
  }

  bool get _isSelectedCustom => switch (_selectedKind) {
        OfficialTemplateKind.inventoryWord =>
          _customInvWordName != null && !_isInvWordMissing,
        OfficialTemplateKind.orderWord =>
          _customOrderWordName != null && !_isOrderWordMissing,
        OfficialTemplateKind.controlExcel =>
          _customExcelName != null && !_isExcelMissing,
      };

  bool get _isSelectedMissing => switch (_selectedKind) {
        OfficialTemplateKind.inventoryWord => _isInvWordMissing,
        OfficialTemplateKind.orderWord => _isOrderWordMissing,
        OfficialTemplateKind.controlExcel => _isExcelMissing,
      };

  String? get _selectedMissingName => switch (_selectedKind) {
        OfficialTemplateKind.inventoryWord => _missingInvWordName,
        OfficialTemplateKind.orderWord => _missingOrderWordName,
        OfficialTemplateKind.controlExcel => _missingExcelName,
      };

  TemplateValidationResult? get _selectedWordValidation =>
      _selectedKind == OfficialTemplateKind.orderWord
          ? _orderWordValidation
          : _invWordValidation;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: bgBase,
      appBar: darkAppBar(
        'Plantillas de Oficios',
        widget.onToggleMenu ?? () {},
        subtitle:
            'Inventario, Pedido de Materiales y Control Excel en un solo panel',
        leadingWidget: const SidebarToggleIcon(),
        onHoverEnter: widget.onHoverMenu,
        hideLeading: widget.isPinned,
        actions: [
          if (_isDirty) ...[
            TextButton(
              onPressed: _savingConfig ? null : _discardChanges,
              child: Text(
                'Descartar',
                style: TextStyle(color: textSecondary, fontSize: 12.5),
              ),
            ),
            const SizedBox(width: 6),
          ],
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: _statusChip(
              label: _isSelectedMissing
                  ? 'Archivo faltante'
                  : (_isSelectedCustom ? 'Personalizada' : 'Predeterminada'),
              color: _isSelectedMissing
                  ? const Color(0xFFD97706)
                  : (_isSelectedCustom ? accentPetrol : textSecondary),
              icon: _isSelectedMissing
                  ? Icons.warning_amber_rounded
                  : (_isSelectedCustom
                      ? Icons.verified_rounded
                      : Icons.description_outlined),
            ),
          ),
        ],
      ),
      body: _loading
          ? const Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  CircularProgressIndicator(),
                  SizedBox(height: 12),
                  Text('Analizando plantillas activas...'),
                ],
              ),
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Unified document type selector bar
                Padding(
                  padding: const EdgeInsets.fromLTRB(18, 12, 18, 0),
                  child: _buildTemplateKindSwitcher(),
                ),
                Expanded(
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      final isWide = constraints.maxWidth >= 860;
                      if (isWide) {
                        return Padding(
                          padding: const EdgeInsets.fromLTRB(18, 12, 18, 18),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              SizedBox(
                                width: (constraints.maxWidth * 0.42)
                                    .clamp(360.0, 480.0),
                                child: _buildLeftWorkspace(),
                              ),
                              const SizedBox(width: 18),
                              Expanded(
                                child: _buildRightPreviewPane(),
                              ),
                            ],
                          ),
                        );
                      }

                      return SingleChildScrollView(
                        padding: const EdgeInsets.all(14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            _buildLeftWorkspace(scrollable: false),
                            const SizedBox(height: 16),
                            SizedBox(
                              height: 620,
                              child: _buildRightPreviewPane(),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
    );
  }

  Widget _buildTemplateKindSwitcher() {
    Widget item({
      required OfficialTemplateKind kind,
      required IconData icon,
      required String title,
      required String subtitle,
      required bool isCustom,
      required Color accent,
    }) {
      final selected = _selectedKind == kind;
      return Expanded(
        child: InkWell(
          key: ValueKey('template_kind_${kind.name}'),
          onTap: () => setState(() {
            _selectedKind = kind;
          }),
          borderRadius: BorderRadius.circular(10),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 140),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: selected ? surfaceCard : Colors.transparent,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: selected
                    ? accent.withValues(alpha: 0.45)
                    : Colors.transparent,
              ),
              boxShadow: selected
                  ? [
                      BoxShadow(
                        color: Colors.black
                            .withValues(alpha: isVoxelDarkMode ? 0.28 : 0.06),
                        blurRadius: 6,
                        offset: const Offset(0, 2),
                      ),
                    ]
                  : null,
            ),
            child: Row(
              children: [
                Container(
                  width: 30,
                  height: 30,
                  decoration: BoxDecoration(
                    color: selected
                        ? accent.withValues(alpha: 0.14)
                        : borderSubtle.withValues(alpha: 0.45),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Icon(
                    icon,
                    size: 16,
                    color: selected ? accent : textSecondary,
                  ),
                ),
                const SizedBox(width: 9),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: selected ? textPrimary : textSecondary,
                          fontSize: 12.2,
                          fontWeight:
                              selected ? FontWeight.w700 : FontWeight.w600,
                        ),
                      ),
                      Text(
                        isCustom ? 'Personalizada · $subtitle' : subtitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: isCustom && selected ? accent : textMuted,
                          fontSize: 10.5,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: surfaceElevated,
        borderRadius: BorderRadius.circular(13),
        border: Border.all(color: borderSubtle),
      ),
      child: Row(
        children: [
          item(
            kind: OfficialTemplateKind.inventoryWord,
            icon: Icons.inventory_2_outlined,
            title: 'Inventario (.docx)',
            subtitle: 'Oficio sellado y en uso',
            isCustom: _customInvWordName != null && !_isInvWordMissing,
            accent: accentPetrol,
          ),
          const SizedBox(width: 4),
          item(
            kind: OfficialTemplateKind.orderWord,
            icon: Icons.shopping_cart_outlined,
            title: 'Pedido de Materiales (.docx)',
            subtitle: 'Solicitud de insumos',
            isCustom: _customOrderWordName != null && !_isOrderWordMissing,
            accent: const Color(0xFF0E7490),
          ),
          const SizedBox(width: 4),
          item(
            kind: OfficialTemplateKind.controlExcel,
            icon: Icons.grid_on_rounded,
            title: 'Control CMI (.xlsx)',
            subtitle: 'Libro de impresiones',
            isCustom: _customExcelName != null && !_isExcelMissing,
            accent: const Color(0xFF15803D),
          ),
        ],
      ),
    );
  }

  Widget _buildLeftWorkspace({bool scrollable = true}) {
    final isExcel = _selectedKind == OfficialTemplateKind.controlExcel;
    final tabLabels = isExcel
        ? const ['Plantilla', 'Datos del libro', 'Columnas']
        : const ['Plantilla', 'Autoridades', 'Marcadores'];

    final tabBody = isExcel
        ? switch (_activeTab) {
            0 => _buildExcelFileTab(),
            1 => _buildExcelMetadataTab(),
            _ => _buildExcelColumnsTab(),
          }
        : switch (_activeTab) {
            0 => _buildWordFileTab(),
            1 => _buildAuthoritiesTab(),
            _ => _buildPlaceholdersTab(),
          };

    final showSaveFooter = _activeTab == 1;

    return Container(
      decoration: BoxDecoration(
        color: surfaceCard,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: borderSubtle),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Context-aware segmented tabs
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 8),
            child: Container(
              padding: const EdgeInsets.all(3),
              decoration: BoxDecoration(
                color: surfaceElevated,
                borderRadius: BorderRadius.circular(9),
                border: Border.all(color: borderSubtle),
              ),
              child: Row(
                children: [
                  for (var i = 0; i < tabLabels.length; i++)
                    _tabButton(i, tabLabels[i]),
                ],
              ),
            ),
          ),
          Divider(height: 1, color: borderSubtle),
          if (scrollable)
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(14),
                child: tabBody,
              ),
            )
          else
            Padding(
              padding: const EdgeInsets.all(14),
              child: tabBody,
            ),
          if (showSaveFooter) ...[
            Divider(height: 1, color: borderSubtle),
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      _isDirty
                          ? 'Cambios sin guardar'
                          : 'Sincronizado con la vista previa',
                      style: TextStyle(
                        color: _isDirty ? const Color(0xFFD97706) : textMuted,
                        fontSize: 11.5,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                  FilledButton.icon(
                    key: const ValueKey('templates_save_config_btn'),
                    onPressed:
                        (_savingConfig || !_isDirty) ? null : _saveCurrentConfig,
                    style: FilledButton.styleFrom(
                      backgroundColor: accentPetrol,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(
                          horizontal: 14, vertical: 10),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                    icon: _savingConfig
                        ? const SizedBox(
                            width: 14,
                            height: 14,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Icon(Icons.save_rounded, size: 15),
                    label: const Text(
                      'Guardar cambios',
                      style: TextStyle(
                          fontSize: 12.5, fontWeight: FontWeight.w600),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _tabButton(int index, String label) {
    final selected = _activeTab == index;
    return Expanded(
      child: InkWell(
        onTap: () => setState(() => _activeTab = index),
        borderRadius: BorderRadius.circular(7),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 120),
          padding: const EdgeInsets.symmetric(vertical: 7, horizontal: 4),
          decoration: BoxDecoration(
            color: selected ? surfaceCard : Colors.transparent,
            borderRadius: BorderRadius.circular(7),
            boxShadow: selected
                ? [
                    BoxShadow(
                      color: Colors.black
                          .withValues(alpha: isVoxelDarkMode ? 0.28 : 0.07),
                      blurRadius: 4,
                      offset: const Offset(0, 1),
                    ),
                  ]
                : null,
          ),
          child: Text(
            label,
            textAlign: TextAlign.center,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: selected ? textPrimary : textSecondary,
              fontSize: 11.5,
              fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
            ),
          ),
        ),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // WORD TABS (works independently for Inventario & Pedido de Materiales)
  // ---------------------------------------------------------------------------
  Widget _buildWordFileTab() {
    final isOrder = _selectedKind == OfficialTemplateKind.orderWord;
    final validation = _selectedWordValidation;
    final inspection = validation?.inspection;
    final isCustom = _isSelectedCustom;
    final fileName = isOrder ? _customOrderWordName : _customInvWordName;
    final uploadedAt =
        isOrder ? _customOrderWordUploadedAt : _customInvWordUploadedAt;
    final sizeBytes = isOrder ? _orderWordSizeBytes : _invWordSizeBytes;
    final feedback = _feedbackByKind[_selectedKind];

    final purposeTitle = isOrder
        ? 'Actualizar formato de Pedido (.docx)'
        : 'Actualizar formato de Inventario (.docx)';
    final purposeDesc = isOrder
        ? 'Esta plantilla se usa únicamente al exportar Solicitudes de Pedido de Materiales en Word, conservando encabezados, márgenes, sellos y ambas tablas de solicitud.'
        : 'Esta plantilla se usa únicamente al generar el Reporte Oficial de Inventario (material sellado y en uso), conservando encabezados, márgenes, logos y pies de página.';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_isSelectedMissing) ...[
          _alertBanner(
            isError: false,
            title: 'Plantilla personalizada no encontrada',
            message:
                'El archivo "${_selectedMissingName ?? ''}" fue movido o eliminado fuera de SILM. Actualmente se usa la plantilla predeterminada.',
            actionLabel: 'Restaurar predeterminada',
            onAction: _resetForSelectedKind,
          ),
          const SizedBox(height: 12),
        ],
        if (feedback != null) ...[
          _buildValidationFeedbackCard(
            title: feedback.$1,
            issues: feedback.$2,
            isError: feedback.$3,
          ),
          const SizedBox(height: 12),
        ],
        // Active template summary card
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: surfaceElevated,
            borderRadius: BorderRadius.circular(11),
            border: Border.all(
              color: isCustom
                  ? accentPetrol.withValues(alpha: 0.4)
                  : borderSubtle,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(
                      color: accentPetrol.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(9),
                    ),
                    child: Icon(
                      isOrder
                          ? Icons.shopping_cart_outlined
                          : Icons.description_rounded,
                      color: accentPetrol,
                      size: 18,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          isCustom
                              ? fileName!
                              : (isOrder
                                  ? 'Plantilla predeterminada de Pedido'
                                  : 'Plantilla oficial de Inventario'),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: textPrimary,
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${_formatBytes(sizeBytes)} · ${_formatDate(uploadedAt)}',
                          style: TextStyle(color: textSecondary, fontSize: 11),
                        ),
                      ],
                    ),
                  ),
                  _validationBadge(validation),
                ],
              ),
              if (inspection != null) ...[
                const SizedBox(height: 12),
                Divider(height: 1, color: borderSubtle),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    _metaPill(Icons.aspect_ratio_rounded,
                        inspection.pageSize.formatLabel),
                    _metaPill(Icons.table_chart_outlined,
                        '${inspection.tableCount} tabla${inspection.tableCount == 1 ? '' : 's'}'),
                    _metaPill(Icons.image_outlined,
                        '${inspection.totalImageCount} imagen${inspection.totalImageCount == 1 ? '' : 'es'}'),
                    _metaPill(
                      Icons.code_rounded,
                      '${inspection.detectedPlaceholders.length + inspection.detectedLegacyFields.length} marcadores',
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                _marginsSummaryRow(inspection.margins),
              ],
            ],
          ),
        ),
        const SizedBox(height: 14),
        // Upload action card
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: surfaceElevated.withValues(alpha: 0.6),
            borderRadius: BorderRadius.circular(11),
            border: Border.all(color: borderSubtle),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  const Icon(Icons.upload_file_rounded,
                      size: 18, color: accentPetrol),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      purposeTitle,
                      style: TextStyle(
                        color: textPrimary,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                purposeDesc,
                style: TextStyle(
                  color: textSecondary,
                  fontSize: 11.5,
                  height: 1.4,
                ),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  FilledButton.icon(
                    key: const ValueKey('templates_upload_btn'),
                    onPressed: _busyUploading ? null : _uploadForSelectedKind,
                    style: FilledButton.styleFrom(
                      backgroundColor: accentPetrol,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(
                          horizontal: 14, vertical: 10),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                    icon: _busyUploading
                        ? const SizedBox(
                            width: 14,
                            height: 14,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Icon(Icons.file_upload_outlined, size: 16),
                    label: Text(
                      _busyUploading ? 'Validando...' : 'Subir plantilla .docx',
                      style: const TextStyle(
                          fontSize: 12.5, fontWeight: FontWeight.w600),
                    ),
                  ),
                  OutlinedButton.icon(
                    onPressed: _busyUploading ? null : _downloadForSelectedKind,
                    icon: const Icon(Icons.download_rounded, size: 15),
                    label: const Text('Descargar actual',
                        style: TextStyle(fontSize: 12)),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: textPrimary,
                      side: BorderSide(color: borderSubtle),
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 10),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                  ),
                  if (isCustom)
                    TextButton.icon(
                      onPressed: _busyUploading ? null : _resetForSelectedKind,
                      icon: Icon(Icons.restore_rounded,
                          size: 15, color: textSecondary),
                      label: Text('Restablecer',
                          style: TextStyle(color: textSecondary, fontSize: 12)),
                    ),
                ],
              ),
            ],
          ),
        ),
        if (validation != null &&
            validation.warnings.isNotEmpty &&
            feedback == null) ...[
          const SizedBox(height: 12),
          _buildValidationFeedbackCard(
            title:
                'Avisos de la plantilla activa (${validation.warnings.length})',
            issues: validation.warnings,
            isError: false,
          ),
        ],
      ],
    );
  }

  Widget _buildAuthoritiesTab() {
    final isOrder = _selectedKind == OfficialTemplateKind.orderWord;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (isOrder) ...[
          _groupSection(
            title: 'CONFIGURACIÓN DE SOLICITUD',
            icon: Icons.shopping_cart_outlined,
            children: [
              _field(
                'Asunto predeterminado del pedido',
                _orderAsuntoCtrl,
                'Ej. Solicitud de Materiales e Insumos para Laboratorio 3D',
              ),
            ],
          ),
          const SizedBox(height: 12),
        ],
        _groupSection(
          title: 'DESTINATARIO OFICIAL',
          icon: Icons.account_balance_outlined,
          children: [
            _field('Nombre del Director / Coordinador', _directorCtrl,
                'Ej. JUAN DIONISIO CRUZ GUERRERO'),
            const SizedBox(height: 10),
            _field('Cargo institucional', _directorRoleCtrl,
                'Ej. Director del Instituto Tecnológico de Ciudad Madero'),
          ],
        ),
        const SizedBox(height: 12),
        _groupSection(
          title: 'JEFATURA / FIRMANTE DEL OFICIO',
          icon: Icons.draw_outlined,
          children: [
            _field('Nombre del Encargado / Jefe', _encargadoCtrl,
                'Ej. CÉSAR DAVID RIVERA TOSCANO'),
            const SizedBox(height: 10),
            _field('Puesto del firmante', _encargadoRoleCtrl,
                'Ej. ENCARGADO DEL DEPTO. DE ING. INDUSTRIAL'),
          ],
        ),
        const SizedBox(height: 12),
        _groupSection(
          title: 'RESPONSABLE QUE ELABORA',
          icon: Icons.person_outline_rounded,
          children: [
            _field('Nombre completo', _remitenteCtrl,
                'Ej. Néstor Hilario Torres Campa'),
            const SizedBox(height: 10),
            _field('Cargo o función', _remitenteRoleCtrl,
                'Ej. Auxiliar administrativo'),
          ],
        ),
        const SizedBox(height: 12),
        _groupSection(
          title: 'MEMBRETE, LEMA Y COPIAS',
          icon: Icons.format_quote_rounded,
          children: [
            _field('Departamento', _departmentCtrl,
                'Ej. Departamento de Ingeniería Industrial'),
            const SizedBox(height: 10),
            _field('Lema del año', _lemaCtrl,
                'Ej. 2026, Año de la Educación Tecnológica'),
            const SizedBox(height: 10),
            _field('Copia 1 (CCP)', _ccp1Ctrl, 'Ej. ccp. Archivo'),
            const SizedBox(height: 10),
            _field('Copia 2 (CCP)', _ccp2Ctrl,
                'Ej. ccp. Subdirección Académica'),
          ],
        ),
      ],
    );
  }

  Widget _buildPlaceholdersTab() {
    final inspection = _selectedWordValidation?.inspection;
    final detected = inspection?.detectedPlaceholders ?? {};
    final legacy = inspection?.detectedLegacyFields ?? {};

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: accentPetrol.withValues(alpha: 0.08),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: accentPetrol.withValues(alpha: 0.25)),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(Icons.info_outline_rounded,
                  size: 16, color: accentPetrol),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Coloca estos marcadores en tu archivo .docx (en el cuerpo, encabezado o pie de página). SILM los reemplaza de forma segura incluso si Word los divide entre estilos.',
                  style: TextStyle(
                    color: textPrimary,
                    fontSize: 11.5,
                    height: 1.4,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        for (final spec in TemplateConstants.supportedPlaceholders) ...[
          _placeholderRow(
            spec,
            isDetected: detected.contains(spec.token),
            isLegacy: !detected.contains(spec.token) &&
                legacy.contains(spec.token),
          ),
          const SizedBox(height: 8),
        ],
      ],
    );
  }

  // ---------------------------------------------------------------------------
  // EXCEL TABS (Archivo + Datos editables del libro + Columnas)
  // ---------------------------------------------------------------------------
  Widget _buildExcelFileTab() {
    final isCustom = _customExcelName != null && !_isExcelMissing;
    final feedback = _feedbackByKind[OfficialTemplateKind.controlExcel];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_isExcelMissing) ...[
          _alertBanner(
            isError: false,
            title: 'Plantilla Excel no encontrada',
            message:
                'El archivo "${_missingExcelName ?? ''}" fue eliminado fuera de SILM. Se utiliza la plantilla predeterminada.',
            actionLabel: 'Restaurar',
            onAction: _resetForSelectedKind,
          ),
          const SizedBox(height: 12),
        ],
        if (feedback != null) ...[
          _buildValidationFeedbackCard(
            title: feedback.$1,
            issues: feedback.$2,
            isError: feedback.$3,
          ),
          const SizedBox(height: 12),
        ],
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: surfaceElevated,
            borderRadius: BorderRadius.circular(11),
            border: Border.all(
              color: isCustom
                  ? const Color(0xFF15803D).withValues(alpha: 0.4)
                  : borderSubtle,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(
                      color: const Color(0xFF15803D).withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(9),
                    ),
                    child: const Icon(
                      Icons.grid_on_rounded,
                      color: Color(0xFF15803D),
                      size: 18,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          isCustom
                              ? _customExcelName!
                              : 'Plantilla CMI de Excel (.xlsx)',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: textPrimary,
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Text(
                          isCustom
                              ? 'Personalizada · ${_formatBytes(_excelSizeBytes)} · ${_formatDate(_customExcelUploadedAt)}'
                              : 'Predeterminada del sistema',
                          style: TextStyle(color: textSecondary, fontSize: 11),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                'Se valida la firma binaria ZIP y la estructura SpreadsheetML (xl/workbook.xml) antes de activar cualquier libro nuevo. Usa la pestaña "Datos del libro" para editar el encabezado institucional.',
                style: TextStyle(
                    color: textSecondary, fontSize: 11.5, height: 1.4),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  FilledButton.icon(
                    onPressed: _busyUploading ? null : _uploadForSelectedKind,
                    style: FilledButton.styleFrom(
                      backgroundColor: const Color(0xFF15803D),
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(
                          horizontal: 14, vertical: 10),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                    icon: const Icon(Icons.upload_file_rounded, size: 15),
                    label: const Text('Subir plantilla .xlsx',
                        style: TextStyle(
                            fontSize: 12.5, fontWeight: FontWeight.w600)),
                  ),
                  OutlinedButton.icon(
                    onPressed: _downloadForSelectedKind,
                    icon: const Icon(Icons.download_rounded, size: 15),
                    label: const Text('Descargar actual',
                        style: TextStyle(fontSize: 12)),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: textPrimary,
                      side: BorderSide(color: borderSubtle),
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 10),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                  ),
                  if (isCustom)
                    TextButton.icon(
                      onPressed: _resetForSelectedKind,
                      icon: Icon(Icons.restore_rounded,
                          size: 15, color: textSecondary),
                      label: Text('Restablecer',
                          style: TextStyle(color: textSecondary, fontSize: 12)),
                    ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildExcelMetadataTab() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _groupSection(
          title: 'ENCABEZADOS DEL LIBRO EXCEL (CMI)',
          icon: Icons.edit_note_rounded,
          children: [
            _field(
              'Departamento (celda B5)',
              _departmentCtrl,
              'Ej. Departamento de Ingeniería Industrial',
            ),
            const SizedBox(height: 10),
            _field(
              'Laboratorio / Centro (celda B6)',
              _excelLabCtrl,
              'Ej. Centro de Manufactura Integral',
            ),
            const SizedBox(height: 10),
            _field(
              'Etiqueta de periodo / hoja',
              _excelSheetTitleCtrl,
              'Ej. Agosto- Diciembre 2026',
            ),
          ],
        ),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: const Color(0xFF15803D).withValues(alpha: 0.08),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
                color: const Color(0xFF15803D).withValues(alpha: 0.25)),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(Icons.info_outline_rounded,
                  size: 16, color: Color(0xFF15803D)),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Los cambios se reflejan al instante en la vista previa derecha y se aplican automáticamente al exportar registros de impresión a Excel.',
                  style: TextStyle(
                    color: textPrimary,
                    fontSize: 11.5,
                    height: 1.4,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildExcelColumnsTab() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final col in _excelColumns) ...[
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            decoration: BoxDecoration(
              color: surfaceElevated,
              borderRadius: BorderRadius.circular(9),
              border: Border.all(color: borderSubtle),
            ),
            child: Row(
              children: [
                Container(
                  width: 26,
                  height: 26,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: const Color(0xFF15803D).withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    col.col,
                    style: const TextStyle(
                      color: Color(0xFF15803D),
                      fontSize: 11.5,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        col.header,
                        style: TextStyle(
                          color: textPrimary,
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Text(
                        col.description,
                        style: TextStyle(color: textSecondary, fontSize: 10.8),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 6),
        ],
      ],
    );
  }

  // ---------------------------------------------------------------------------
  // RIGHT PANE: REALISTIC LIVE PREVIEW MATCHING SELECTED TEMPLATE
  // ---------------------------------------------------------------------------
  Widget _buildRightPreviewPane() {
    final isExcel = _selectedKind == OfficialTemplateKind.controlExcel;
    final isOrder = _selectedKind == OfficialTemplateKind.orderWord;
    final inspection = _selectedWordValidation?.inspection;

    final previewTitle = isExcel
        ? 'Vista previa · Control CMI (.xlsx)'
        : (isOrder
            ? 'Vista previa · Pedido de Materiales (.docx)'
            : 'Vista previa · Inventario (.docx)');

    return Container(
      decoration: BoxDecoration(
        color: surfaceCard,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: borderSubtle),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 10, 10, 10),
            child: Wrap(
              spacing: 8,
              runSpacing: 6,
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      isExcel
                          ? Icons.grid_on_rounded
                          : Icons.visibility_outlined,
                      size: 16,
                      color: isExcel ? const Color(0xFF15803D) : accentPetrol,
                    ),
                    const SizedBox(width: 7),
                    Text(
                      previewTitle,
                      style: TextStyle(
                        color: textPrimary,
                        fontSize: 12.2,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (!isExcel) ...[
                      _miniIconToggle(
                        tooltip: 'Mostrar guías de márgenes',
                        icon: Icons.border_outer_rounded,
                        active: _showMargins,
                        onTap: () =>
                            setState(() => _showMargins = !_showMargins),
                      ),
                      const SizedBox(width: 4),
                      _miniIconToggle(
                        tooltip: _showSampleValues
                            ? 'Ver marcadores'
                            : 'Ver valores aplicados',
                        icon: Icons.code_rounded,
                        active: !_showSampleValues,
                        onTap: () => setState(
                            () => _showSampleValues = !_showSampleValues),
                      ),
                      const SizedBox(width: 6),
                    ],
                    IconButton(
                      tooltip: 'Reducir zoom',
                      visualDensity: VisualDensity.compact,
                      iconSize: 17,
                      onPressed: _previewZoom > 0.7
                          ? () => setState(() => _previewZoom =
                              (_previewZoom - 0.1).clamp(0.7, 1.3))
                          : null,
                      icon: const Icon(Icons.zoom_out_rounded),
                    ),
                    Text(
                      '${(_previewZoom * 100).round()}%',
                      style: TextStyle(
                        color: textSecondary,
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    IconButton(
                      tooltip: 'Aumentar zoom',
                      visualDensity: VisualDensity.compact,
                      iconSize: 17,
                      onPressed: _previewZoom < 1.3
                          ? () => setState(() => _previewZoom =
                              (_previewZoom + 0.1).clamp(0.7, 1.3))
                          : null,
                      icon: const Icon(Icons.zoom_in_rounded),
                    ),
                  ],
                ),
              ],
            ),
          ),
          Divider(height: 1, color: borderSubtle),
          Expanded(
            child: Container(
              color: isVoxelDarkMode
                  ? const Color(0xFF14161B)
                  : const Color(0xFFEEF1F5),
              child: isExcel
                  ? _buildExcelPreviewContent()
                  : _buildRealisticWordPaper(inspection, isOrder: isOrder),
            ),
          ),
          Divider(height: 1, color: borderSubtle),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            child: Row(
              children: [
                Icon(
                  isExcel
                      ? Icons.grid_on_rounded
                      : Icons.verified_user_outlined,
                  size: 14,
                  color: textMuted,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    isExcel
                        ? 'Los encabezados editados en "Datos del libro" se muestran en vivo arriba.'
                        : (_showSampleValues
                            ? 'Vista previa en vivo con los recursos reales del .docx seleccionado.'
                            : 'Mostrando marcadores de plantilla sin reemplazar.'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: textSecondary, fontSize: 11),
                  ),
                ),
                if (!isExcel && inspection != null)
                  Text(
                    inspection.pageSize.formatLabel,
                    style: TextStyle(
                      color: textMuted,
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRealisticWordPaper(
    TemplateInspection? inspection, {
    required bool isOrder,
  }) {
    final pageSize = inspection?.pageSize ?? const TemplatePageSize();
    final margins = inspection?.margins ?? const TemplateMargins();
    final config = _currentDraftConfig();
    final asuntoPreview = isOrder
        ? (_orderAsuntoCtrl.text.trim().isNotEmpty
            ? _orderAsuntoCtrl.text.trim()
            : TemplateConstants.defaultOrderAsunto)
        : 'El que se indica (Inventario de Laboratorio 3D)';

    final placeholders = config.toPlaceholderMap(
      fecha: 'Ciudad Madero, Tamaulipas, 12/diciembre/2026',
      oficioNo: 'OFICIO No.: P. 0042/2026',
      asunto: asuntoPreview,
    );

    final allHeaderImages = inspection?.headerImages ?? const [];
    final backgroundImage = allHeaderImages
        .cast<TemplateImageAsset?>()
        .firstWhere((img) => img!.isFullPageLetterhead, orElse: () => null);
    final headerLogos = allHeaderImages
        .where((img) => !img.isFullPageLetterhead)
        .toList();
    final footerImages = (inspection?.footerImages ?? const [])
        .where((img) => !img.isFullPageLetterhead)
        .toList();
    final headerLines = (inspection?.headerLines ?? const [])
        .take(5)
        .map((line) => DocxTemplateService.applyPlaceholdersToText(
              line,
              placeholders,
              showSampleValues: _showSampleValues,
            ))
        .toList();
    final footerLines = (inspection?.footerLines ?? const [])
        .take(4)
        .map((line) => DocxTemplateService.applyPlaceholdersToText(
              line,
              placeholders,
              showSampleValues: _showSampleValues,
            ))
        .toList();

    final baseWidth = 540.0 * _previewZoom;
    final sheetHeight = baseWidth / pageSize.aspectRatio;
    final padL = baseWidth * margins.leftFraction(pageSize);
    final padR = baseWidth * margins.rightFraction(pageSize);
    final hasLetterhead = backgroundImage != null;
    final padT = hasLetterhead
        ? (sheetHeight * 0.145).clamp(64.0, 140.0)
        : (sheetHeight * margins.topFraction(pageSize)).clamp(20.0, 90.0);
    final padB = hasLetterhead
        ? (sheetHeight * 0.085).clamp(44.0, 92.0)
        : (sheetHeight * margins.bottomFraction(pageSize)).clamp(22.0, 80.0);

    String val(String token, String value) =>
        _showSampleValues ? value : token;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Center(
          child: Container(
            key: const ValueKey('templates_realistic_word_paper'),
            width: baseWidth,
            constraints: BoxConstraints(minHeight: sheetHeight),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(4),
              border: Border.all(color: const Color(0xFFD5DAE2)),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x22000000),
                  blurRadius: 18,
                  offset: Offset(0, 8),
                ),
                BoxShadow(
                  color: Color(0x12000000),
                  blurRadius: 4,
                  offset: Offset(0, 2),
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(3),
              child: Stack(
                children: [
                  if (backgroundImage != null)
                    Positioned.fill(
                      child: Opacity(
                        opacity: 0.92,
                        child: Image.memory(
                          backgroundImage.bytes,
                          fit: BoxFit.fill,
                          errorBuilder: (_, __, ___) =>
                              const SizedBox.shrink(),
                        ),
                      ),
                    ),
                  if (_showMargins)
                    Positioned.fill(
                      child: IgnorePointer(
                        child: Padding(
                          padding: EdgeInsets.fromLTRB(padL, padT, padR, padB),
                          child: Container(
                            decoration: BoxDecoration(
                              border: Border.all(
                                color: accentPetrol.withValues(alpha: 0.22),
                                width: 0.9,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  Padding(
                    padding: EdgeInsets.fromLTRB(
                      padL + 4,
                      padT,
                      padR + 4,
                      padB,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (headerLogos.isNotEmpty || headerLines.isNotEmpty)
                          Container(
                            padding: const EdgeInsets.only(bottom: 8),
                            decoration: hasLetterhead
                                ? null
                                : const BoxDecoration(
                                    border: Border(
                                      bottom: BorderSide(
                                          color: Color(0xFFE2E6ED), width: 1),
                                    ),
                                  ),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.center,
                              children: [
                                if (headerLogos.isNotEmpty)
                                  Flexible(
                                    flex: 4,
                                    child: ConstrainedBox(
                                      constraints: BoxConstraints(
                                        maxHeight: 28 * _previewZoom,
                                      ),
                                      child: Image.memory(
                                        headerLogos.first.bytes,
                                        fit: BoxFit.contain,
                                        alignment: Alignment.centerLeft,
                                        errorBuilder: (_, __, ___) =>
                                            const SizedBox.shrink(),
                                      ),
                                    ),
                                  ),
                                if (headerLogos.isNotEmpty)
                                  const SizedBox(width: 8),
                                Expanded(
                                  flex: 5,
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.end,
                                    children: headerLines.isNotEmpty
                                        ? headerLines
                                            .map(
                                              (line) => Text(
                                                line,
                                                textAlign: TextAlign.right,
                                                maxLines: 2,
                                                overflow: TextOverflow.ellipsis,
                                                style: TextStyle(
                                                  color:
                                                      const Color(0xFF1E293B),
                                                  fontSize: 7.4 * _previewZoom,
                                                  fontWeight: FontWeight.w600,
                                                  height: 1.25,
                                                ),
                                              ),
                                            )
                                            .toList()
                                        : [
                                            Text(
                                              val('{{DEPARTAMENTO}}',
                                                  config.department),
                                              textAlign: TextAlign.right,
                                              style: TextStyle(
                                                color: const Color(0xFF1E293B),
                                                fontSize: 8.5 * _previewZoom,
                                                fontWeight: FontWeight.w700,
                                              ),
                                            ),
                                          ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        SizedBox(height: 10 * _previewZoom),
                        if (config.lema.isNotEmpty || !_showSampleValues)
                          Padding(
                            padding: EdgeInsets.only(bottom: 10 * _previewZoom),
                            child: Text(
                              '"${val('{{LEMA}}', config.lema)}"',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: const Color(0xFF475569),
                                fontSize: 7.8 * _previewZoom,
                                fontStyle: FontStyle.italic,
                              ),
                            ),
                          ),
                        Align(
                          alignment: Alignment.centerRight,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Text(
                                val('{{FECHA}}', placeholders['{{FECHA}}']!),
                                style: TextStyle(
                                  color: const Color(0xFF0F172A),
                                  fontSize: 8.2 * _previewZoom,
                                ),
                              ),
                              SizedBox(height: 2 * _previewZoom),
                              Text(
                                val('{{OFICIO_NO}}',
                                    placeholders['{{OFICIO_NO}}']!),
                                style: TextStyle(
                                  color: const Color(0xFF0F172A),
                                  fontSize: 8.2 * _previewZoom,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              SizedBox(height: 2 * _previewZoom),
                              Text(
                                'ASUNTO: ${val('{{ASUNTO}}', placeholders['{{ASUNTO}}']!)}',
                                textAlign: TextAlign.right,
                                style: TextStyle(
                                  color: const Color(0xFF334155),
                                  fontSize: 8.2 * _previewZoom,
                                ),
                              ),
                            ],
                          ),
                        ),
                        SizedBox(height: 14 * _previewZoom),
                        Text(
                          val('{{DIRECTOR}}', config.directorName),
                          style: TextStyle(
                            color: const Color(0xFF0F172A),
                            fontSize: 9.2 * _previewZoom,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        Text(
                          val('{{DIRECTOR_CARGO}}', config.directorRole),
                          style: TextStyle(
                            color: const Color(0xFF1E293B),
                            fontSize: 8.2 * _previewZoom,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        Text(
                          'P R E S E N T E.',
                          style: TextStyle(
                            color: const Color(0xFF0F172A),
                            fontSize: 8.2 * _previewZoom,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 1.2,
                          ),
                        ),
                        SizedBox(height: 4 * _previewZoom),
                        Text(
                          'Atte. ${val('{{REMITENTE}}', config.remitenteName)} · ${val('{{REMITENTE_CARGO}}', config.remitenteRole)}',
                          style: TextStyle(
                            color: const Color(0xFF475569),
                            fontSize: 7.8 * _previewZoom,
                          ),
                        ),
                        SizedBox(height: 14 * _previewZoom),
                        if (isOrder) ...[
                          _paperTablePreview(
                            title: 'Material y Filamentos solicitados',
                            rows: const [
                              ['1', '2 KG.', 'CMI', 'PLA BLANCO [URGENCIA: ALTA]'],
                              ['2', '1 KG.', 'CMI', 'PETG AZUL [URGENCIA: MEDIA]'],
                            ],
                            zoom: _previewZoom,
                          ),
                          SizedBox(height: 10 * _previewZoom),
                          _paperTablePreview(
                            title: 'Insumos y Consumibles solicitados',
                            rows: const [
                              ['1', '2 PZAS.', 'CMI', 'BOQUILLA ACERO 0.4 MM'],
                              ['2', '1 PZA.', 'CMI', 'ADHESIVO PARA CAMA'],
                            ],
                            zoom: _previewZoom,
                          ),
                        ] else ...[
                          _paperTablePreview(
                            title: 'Material sellado',
                            rows: const [
                              ['1', '2 KG.', 'CMI', 'PLA BLANCO'],
                              ['2', '1 KG.', 'CMI', 'PETG AZUL'],
                            ],
                            zoom: _previewZoom,
                          ),
                          SizedBox(height: 10 * _previewZoom),
                          _paperTablePreview(
                            title: 'Material en uso',
                            rows: const [
                              ['1', '1 PZA.', 'CMI', '426 G DE PETG AZUL'],
                              ['2', '1 PZA.', 'CMI', '180 G DE ABS NEGRO'],
                            ],
                            zoom: _previewZoom,
                          ),
                        ],
                        SizedBox(height: 20 * _previewZoom),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            Text(
                              'A T E N T A M E N T E',
                              style: TextStyle(
                                color: const Color(0xFF0F172A),
                                fontSize: 8.2 * _previewZoom,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 1.5,
                              ),
                            ),
                            SizedBox(height: 22 * _previewZoom),
                            Container(
                              width: 190 * _previewZoom,
                              height: 1,
                              color: const Color(0xFF94A3B8),
                            ),
                            SizedBox(height: 4 * _previewZoom),
                            Text(
                              val('{{ENCARGADO}}', config.encargadoName),
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: const Color(0xFF0F172A),
                                fontSize: 8.8 * _previewZoom,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            Text(
                              val('{{ENCARGADO_CARGO}}', config.encargadoRole),
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: const Color(0xFF334155),
                                fontSize: 7.8 * _previewZoom,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                        SizedBox(height: 14 * _previewZoom),
                        if (config.ccp1.isNotEmpty || !_showSampleValues)
                          Text(
                            val('{{CCP1}}', config.ccp1),
                            style: TextStyle(
                              color: const Color(0xFF64748B),
                              fontSize: 7.2 * _previewZoom,
                            ),
                          ),
                        if (config.ccp2.isNotEmpty || !_showSampleValues)
                          Text(
                            val('{{CCP2}}', config.ccp2),
                            style: TextStyle(
                              color: const Color(0xFF64748B),
                              fontSize: 7.2 * _previewZoom,
                            ),
                          ),
                        if (footerLines.isNotEmpty ||
                            footerImages.isNotEmpty) ...[
                          SizedBox(height: 14 * _previewZoom),
                          Container(
                            padding: const EdgeInsets.only(top: 6),
                            decoration: const BoxDecoration(
                              border: Border(
                                top: BorderSide(
                                    color: Color(0xFFE2E6ED), width: 0.8),
                              ),
                            ),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.center,
                              children: [
                                if (footerImages.isNotEmpty) ...[
                                  Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      for (final img in footerImages.take(3))
                                        Padding(
                                          padding:
                                              const EdgeInsets.only(right: 4),
                                          child: SizedBox(
                                            height: 22 * _previewZoom,
                                            child: Image.memory(
                                              img.bytes,
                                              fit: BoxFit.contain,
                                              errorBuilder: (_, __, ___) =>
                                                  const SizedBox.shrink(),
                                            ),
                                          ),
                                        ),
                                    ],
                                  ),
                                  const SizedBox(width: 6),
                                ],
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.center,
                                    children: footerLines
                                        .map(
                                          (line) => Text(
                                            line,
                                            textAlign: TextAlign.center,
                                            maxLines: 2,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              color: const Color(0xFF64748B),
                                              fontSize: 6.2 * _previewZoom,
                                              height: 1.25,
                                            ),
                                          ),
                                        )
                                        .toList(),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _paperTablePreview({
    required String title,
    required List<List<String>> rows,
    required double zoom,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          title,
          style: TextStyle(
            color: const Color(0xFF0F172A),
            fontSize: 8.5 * zoom,
            fontWeight: FontWeight.w700,
          ),
        ),
        SizedBox(height: 4 * zoom),
        Table(
          border: TableBorder.all(color: const Color(0xFFCBD5E1), width: 0.7),
          columnWidths: const {
            0: FlexColumnWidth(0.7),
            1: FlexColumnWidth(1.3),
            2: FlexColumnWidth(1.1),
            3: FlexColumnWidth(3.6),
          },
          children: [
            TableRow(
              decoration: const BoxDecoration(color: Color(0xFFF1F5F9)),
              children: ['N°', 'CANT.', 'UBIC.', 'DESCRIPCIÓN']
                  .map(
                    (h) => Padding(
                      padding: EdgeInsets.symmetric(
                          horizontal: 4 * zoom, vertical: 3 * zoom),
                      child: Text(
                        h,
                        style: TextStyle(
                          color: const Color(0xFF1E293B),
                          fontSize: 7 * zoom,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  )
                  .toList(),
            ),
            for (final row in rows)
              TableRow(
                children: row
                    .map(
                      (cell) => Padding(
                        padding: EdgeInsets.symmetric(
                            horizontal: 4 * zoom, vertical: 3 * zoom),
                        child: Text(
                          cell,
                          style: TextStyle(
                            color: const Color(0xFF334155),
                            fontSize: 7 * zoom,
                          ),
                        ),
                      ),
                    )
                    .toList(),
              ),
          ],
        ),
      ],
    );
  }

  Widget _buildExcelPreviewContent() {
    return FutureBuilder<_ExcelPreviewData>(
      future: _excelPreviewFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snapshot.hasError || snapshot.data == null) {
          return Center(
            child: Text(
              'No se pudo cargar la vista previa de Excel.',
              style: TextStyle(color: textSecondary, fontSize: 12),
            ),
          );
        }
        final data = snapshot.data!;
        final nonEmptyRows = data.rows
            .asMap()
            .entries
            .where((e) => e.value.any((v) => v.trim().isNotEmpty))
            .take(25)
            .toList();

        final displaySheet = _excelSheetTitleCtrl.text.trim().isNotEmpty
            ? _excelSheetTitleCtrl.text.trim()
            : data.sheetName;
        final displayDept = _departmentCtrl.text.trim();
        final displayLab = _excelLabCtrl.text.trim();

        return Padding(
          padding: const EdgeInsets.all(14),
          child: Container(
            key: const ValueKey('templates_excel_preview'),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(6),
              border: Border.all(color: const Color(0xFFD5DAE2)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                  color: const Color(0xFFE8EEF7),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          displaySheet,
                          style: const TextStyle(
                            color: Color(0xFF123D7A),
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      Text(
                        displayLab,
                        style: const TextStyle(
                          color: Color(0xFF334155),
                          fontSize: 10,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: SizedBox(
                      width: 1040 * _previewZoom,
                      child: ListView.builder(
                        itemCount: nonEmptyRows.length,
                        itemBuilder: (context, index) {
                          final entry = nonEmptyRows[index];
                          final isHeader = index == 0;
                          return Row(
                            children: [
                              for (var col = 0; col < 10; col++)
                                Container(
                                  width: (col == 6 ? 160 : 96) * _previewZoom,
                                  height: (isHeader ? 38 : 30) * _previewZoom,
                                  alignment: Alignment.centerLeft,
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 5, vertical: 2),
                                  decoration: BoxDecoration(
                                    color: isHeader
                                        ? const Color(0xFFE8EEF7)
                                        : Colors.white,
                                    border: Border.all(
                                        color: const Color(0xFFD4D9E1),
                                        width: 0.5),
                                  ),
                                  child: Text(
                                    _resolveExcelCellText(
                                      rowIndex: index,
                                      colIndex: col,
                                      raw: col < entry.value.length
                                          ? entry.value[col]
                                          : '',
                                      dept: displayDept,
                                      lab: displayLab,
                                    ),
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color: const Color(0xFF202124),
                                      fontSize: (isHeader ? 8 : 7.5) * _previewZoom,
                                      fontWeight: isHeader
                                          ? FontWeight.w700
                                          : FontWeight.normal,
                                    ),
                                  ),
                                ),
                            ],
                          );
                        },
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  String _resolveExcelCellText({
    required int rowIndex,
    required int colIndex,
    required String raw,
    required String dept,
    required String lab,
  }) {
    if (colIndex == 1 &&
        raw.contains('Departamento de Ingeniería Industrial') &&
        dept.isNotEmpty) {
      return dept;
    }
    if (colIndex == 1 &&
        raw.contains('Centro de Manufactura') &&
        lab.isNotEmpty) {
      return lab;
    }
    return raw;
  }

  // ---------------------------------------------------------------------------
  // REUSABLE UI HELPERS
  // ---------------------------------------------------------------------------
  Widget _marginsSummaryRow(TemplateMargins m) {
    Widget item(String label, double cm) {
      return Expanded(
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 5, horizontal: 6),
          decoration: BoxDecoration(
            color: surfaceCard,
            borderRadius: BorderRadius.circular(7),
            border: Border.all(color: borderSubtle),
          ),
          child: Column(
            children: [
              Text(
                label,
                style: TextStyle(
                  color: textMuted,
                  fontSize: 9.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 1),
              Text(
                '${cm.toStringAsFixed(1)} cm',
                style: TextStyle(
                  color: textPrimary,
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      );
    }

    return Row(
      children: [
        item('Sup.', m.topCm),
        const SizedBox(width: 6),
        item('Inf.', m.bottomCm),
        const SizedBox(width: 6),
        item('Izq.', m.leftCm),
        const SizedBox(width: 6),
        item('Der.', m.rightCm),
      ],
    );
  }

  Widget _placeholderRow(
    TemplatePlaceholderSpec spec, {
    required bool isDetected,
    required bool isLegacy,
  }) {
    final badgeText = isDetected
        ? 'Detectado'
        : (isLegacy ? 'Compatible' : 'Opcional');
    final badgeColor = isDetected
        ? const Color(0xFF15803D)
        : (isLegacy ? accentPetrol : textMuted);

    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: surfaceElevated,
        borderRadius: BorderRadius.circular(9),
        border: Border.all(
          color: isDetected
              ? const Color(0xFF15803D).withValues(alpha: 0.3)
              : borderSubtle,
        ),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: surfaceCard,
                          borderRadius: BorderRadius.circular(5),
                          border: Border.all(color: borderSubtle),
                        ),
                        child: Text(
                          spec.token,
                          style: const TextStyle(
                            color: accentPetrol,
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            fontFamily: 'monospace',
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      badgeText,
                      style: TextStyle(
                        color: badgeColor,
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  '${spec.label} · ${spec.description}',
                  style: TextStyle(color: textSecondary, fontSize: 11),
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: 'Copiar marcador',
            visualDensity: VisualDensity.compact,
            onPressed: () => _copyToken(spec.token),
            icon: Icon(Icons.copy_rounded, size: 15, color: textSecondary),
          ),
        ],
      ),
    );
  }

  Widget _groupSection({
    required String title,
    required IconData icon,
    required List<Widget> children,
  }) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: surfaceElevated,
        borderRadius: BorderRadius.circular(11),
        border: Border.all(color: borderSubtle),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(icon, size: 14, color: accentPetrol),
              const SizedBox(width: 6),
              Text(
                title,
                style: TextStyle(
                  color: textSecondary,
                  fontSize: 10.5,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.6,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          ...children,
        ],
      ),
    );
  }

  Widget _field(String label, TextEditingController controller, String hint) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            color: textPrimary,
            fontSize: 11.5,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 4),
        TextField(
          controller: controller,
          onChanged: (_) => _onFieldChanged(),
          style: TextStyle(color: textPrimary, fontSize: 12.5),
          decoration: InputDecoration(
            hintText: hint,
            hintStyle: TextStyle(color: textMuted, fontSize: 11.5),
            filled: true,
            fillColor: surfaceCard,
            contentPadding:
                const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide: BorderSide(color: borderSubtle),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide: BorderSide(color: borderSubtle),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide: const BorderSide(color: accentPetrol, width: 1.4),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildValidationFeedbackCard({
    required String title,
    required List<TemplateValidationIssue> issues,
    required bool isError,
  }) {
    final accent = isError ? const Color(0xFFB42318) : const Color(0xFFD97706);
    return Container(
      key: const ValueKey('templates_validation_feedback_card'),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: accent.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: accent.withValues(alpha: 0.35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                isError
                    ? Icons.error_outline_rounded
                    : Icons.warning_amber_rounded,
                color: accent,
                size: 17,
              ),
              const SizedBox(width: 7),
              Expanded(
                child: Text(
                  title,
                  style: TextStyle(
                    color: accent,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          for (final issue in issues) ...[
            const SizedBox(height: 8),
            Text(
              issue.title,
              style: TextStyle(
                color: textPrimary,
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              issue.detail,
              style: TextStyle(color: textSecondary, fontSize: 11, height: 1.35),
            ),
            const SizedBox(height: 2),
            Text(
              'Cómo corregir: ${issue.suggestion}',
              style: TextStyle(
                color: accent,
                fontSize: 11,
                fontWeight: FontWeight.w500,
                height: 1.35,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _alertBanner({
    required bool isError,
    required String title,
    required String message,
    String? actionLabel,
    VoidCallback? onAction,
  }) {
    final accent = isError ? const Color(0xFFB42318) : const Color(0xFFD97706);
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: accent.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: accent.withValues(alpha: 0.35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.warning_amber_rounded, size: 16, color: accent),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  title,
                  style: TextStyle(
                    color: accent,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            message,
            style: TextStyle(color: textSecondary, fontSize: 11.5, height: 1.35),
          ),
          if (actionLabel != null && onAction != null) ...[
            const SizedBox(height: 8),
            TextButton.icon(
              onPressed: onAction,
              icon: Icon(Icons.restore_rounded, size: 14, color: accent),
              label: Text(
                actionLabel,
                style: TextStyle(
                    color: accent, fontSize: 11.5, fontWeight: FontWeight.w700),
              ),
              style: TextButton.styleFrom(
                padding: EdgeInsets.zero,
                minimumSize: Size.zero,
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _validationBadge(TemplateValidationResult? result) {
    if (result == null) return const SizedBox.shrink();
    final Color color;
    final String label;
    if (!result.isValid) {
      color = const Color(0xFFB42318);
      label = 'Inválida';
    } else if (result.warnings.isNotEmpty) {
      color = const Color(0xFFD97706);
      label =
          '${result.warnings.length} aviso${result.warnings.length == 1 ? '' : 's'}';
    } else {
      color = const Color(0xFF15803D);
      label = 'Válida';
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: color,
          fontSize: 10.5,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }

  Widget _metaPill(IconData icon, String label) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: surfaceCard,
        borderRadius: BorderRadius.circular(7),
        border: Border.all(color: borderSubtle),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12.5, color: textMuted),
          const SizedBox(width: 5),
          Text(
            label,
            style: TextStyle(
              color: textPrimary,
              fontSize: 11,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  Widget _statusChip({
    required String label,
    required Color color,
    required IconData icon,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13.5, color: color),
          const SizedBox(width: 5),
          Text(
            label,
            style: TextStyle(
              color: color,
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }

  Widget _miniIconToggle({
    required String tooltip,
    required IconData icon,
    required bool active,
    required VoidCallback onTap,
  }) {
    return Tooltip(
      message: tooltip,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(7),
        child: Container(
          padding: const EdgeInsets.all(6),
          decoration: BoxDecoration(
            color: active
                ? accentPetrol.withValues(alpha: 0.12)
                : surfaceElevated,
            borderRadius: BorderRadius.circular(7),
            border: Border.all(
              color: active
                  ? accentPetrol.withValues(alpha: 0.4)
                  : borderSubtle,
            ),
          ),
          child: Icon(
            icon,
            size: 15,
            color: active ? accentPetrol : textSecondary,
          ),
        ),
      ),
    );
  }
}

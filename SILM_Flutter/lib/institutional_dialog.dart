import 'dart:io';
import 'package:excel/excel.dart' as excel_pkg;
import 'package:file_selector/file_selector.dart';
import 'package:material_ui/material_ui.dart';
import 'institutional_settings.dart';
import 'theme.dart';

class _ExcelPreviewData {
  final String sheetName;
  final List<List<String>> rows;

  const _ExcelPreviewData({required this.sheetName, required this.rows});
}

class InstitutionalSettingsDialog extends StatefulWidget {
  const InstitutionalSettingsDialog({super.key});

  static Future<void> show(BuildContext context) {
    return showDialog(
      context: context,
      barrierDismissible: true,
      builder: (_) => const InstitutionalSettingsDialog(),
    );
  }

  @override
  State<InstitutionalSettingsDialog> createState() =>
      _InstitutionalSettingsDialogState();
}

class _InstitutionalSettingsDialogState
    extends State<InstitutionalSettingsDialog> {
  int _selectedTab = 0; // 0: Firmas y Oficio, 1: Plantillas Oficiales

  final _directorCtrl = TextEditingController();
  final _directorRoleCtrl = TextEditingController();
  final _encargadoCtrl = TextEditingController();
  final _encargadoRoleCtrl = TextEditingController();
  final _remitenteCtrl = TextEditingController();
  final _remitenteRoleCtrl = TextEditingController();
  final _departmentCtrl = TextEditingController();
  final _lemaCtrl = TextEditingController();

  bool _loading = true;
  bool _settingsLoadStarted = false;
  String? _customWordName;
  String? _customExcelName;
  double _previewZoom = 1;
  int _previewTemplate = 0;
  Future<_ExcelPreviewData>? _excelPreviewFuture;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_settingsLoadStarted) return;
    _settingsLoadStarted = true;
    _loadCurrentSettings();
  }

  Future<void> _loadCurrentSettings() async {
    final inst = InstitutionalSettings.instance;
    await inst.load();
    if (mounted) {
      setState(() {
        _directorCtrl.text = inst.directorName;
        _directorRoleCtrl.text = inst.directorRole;
        _encargadoCtrl.text = inst.encargadoName;
        _encargadoRoleCtrl.text = inst.encargadoRole;
        _remitenteCtrl.text = inst.remitenteName;
        _remitenteRoleCtrl.text = inst.remitenteRole;
        _departmentCtrl.text = inst.department;
        _lemaCtrl.text = inst.lema;
        _customWordName = inst.customWordName;
        _customExcelName = inst.customExcelName;
        _excelPreviewFuture = _loadExcelPreview();
        _loading = false;
      });
    }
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
    super.dispose();
  }

  void _handleInputChanged() {
    setState(() {});
  }

  Future<void> _saveData() async {
    await InstitutionalSettings.instance.save(
      directorName: _directorCtrl.text,
      directorRole: _directorRoleCtrl.text,
      encargadoName: _encargadoCtrl.text,
      encargadoRole: _encargadoRoleCtrl.text,
      remitenteName: _remitenteCtrl.text,
      remitenteRole: _remitenteRoleCtrl.text,
      department: _departmentCtrl.text,
      lema: _lemaCtrl.text,
      ccp1: InstitutionalSettings.instance.ccp1,
      ccp2: InstitutionalSettings.instance.ccp2,
    );

    if (mounted) {
      Navigator.of(context).pop();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Configuración institucional guardada correctamente'),
          behavior: SnackBarBehavior.floating,
          duration: Duration(seconds: 3),
        ),
      );
    }
  }

  // --- Manejo de Plantilla Word ---
  Future<void> _pickWordTemplate() async {
    const typeGroup = XTypeGroup(
      label: 'Documentos Word (*.docx)',
      extensions: ['docx'],
    );
    final file = await openFile(acceptedTypeGroups: [typeGroup]);
    if (file == null) return;

    final bytes = await file.readAsBytes();
    await InstitutionalSettings.instance
        .setCustomWordTemplate(bytes, file.name);

    if (mounted) {
      setState(() {
        _customWordName = file.name;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Plantilla Word cargada: ${file.name}'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  Future<void> _downloadWordTemplate() async {
    final bytes = await InstitutionalSettings.instance.getWordTemplateBytes();
    final location = await getSaveLocation(
      suggestedName: _customWordName ?? 'plantilla_inventario_3d.docx',
      acceptedTypeGroups: const [
        XTypeGroup(label: 'DOCX', extensions: ['docx']),
      ],
    );
    if (location == null) return;

    final target = File(location.path);
    await target.writeAsBytes(bytes);

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Plantilla descargada en: ${target.path}'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  Future<void> _resetWordTemplate() async {
    await InstitutionalSettings.instance.resetWordTemplate();
    if (mounted) {
      setState(() {
        _customWordName = null;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Se restauró la plantilla Word predeterminada'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  // --- Manejo de Plantilla Excel ---
  Future<void> _pickExcelTemplate() async {
    const typeGroup = XTypeGroup(
      label: 'Libros de Excel (*.xlsx)',
      extensions: ['xlsx'],
    );
    final file = await openFile(acceptedTypeGroups: [typeGroup]);
    if (file == null) return;

    final bytes = await file.readAsBytes();
    await InstitutionalSettings.instance
        .setCustomExcelTemplate(bytes, file.name);

    if (mounted) {
      setState(() {
        _customExcelName = file.name;
        _excelPreviewFuture = _loadExcelPreview();
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Plantilla Excel cargada: ${file.name}'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  Future<void> _downloadExcelTemplate() async {
    final bytes = await InstitutionalSettings.instance.getExcelTemplateBytes();
    final location = await getSaveLocation(
      suggestedName: _customExcelName ?? 'plantilla_cmi_impresiones.xlsx',
      acceptedTypeGroups: const [
        XTypeGroup(label: 'XLSX', extensions: ['xlsx']),
      ],
    );
    if (location == null) return;

    final target = File(location.path);
    await target.writeAsBytes(bytes);

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Plantilla descargada en: ${target.path}'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  Future<void> _resetExcelTemplate() async {
    await InstitutionalSettings.instance.resetExcelTemplate();
    if (mounted) {
      setState(() {
        _customExcelName = null;
        _excelPreviewFuture = _loadExcelPreview();
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Se restauró la plantilla Excel predeterminada'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Dialog(
        child: Padding(
          padding: EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              CircularProgressIndicator(),
              SizedBox(height: 16),
              Text('Cargando configuración...'),
            ],
          ),
        ),
      );
    }

    return Dialog(
      backgroundColor: surfaceCard,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: borderSubtle),
      ),
      insetPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 20),
      child: SizedBox(
        width: MediaQuery.sizeOf(context).width * 0.94,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1120, maxHeight: 780),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Header macOS
              Padding(
                padding: const EdgeInsets.fromLTRB(22, 18, 14, 12),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Configuración Institucional',
                            style: TextStyle(
                              color: textPrimary,
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                              letterSpacing: -0.2,
                              fontFamily: '-apple-system',
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Personaliza firmas oficiales, destinatarios y plantillas para reportes',
                            style: TextStyle(
                              color: textSecondary,
                              fontSize: 12,
                              fontFamily: '-apple-system',
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      icon: Icon(Icons.close_rounded,
                          size: 20, color: textSecondary),
                      splashRadius: 16,
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                  ],
                ),
              ),
              Divider(height: 1, thickness: 1, color: borderSubtle),

              // Selector de pestaña Segmented
              Container(
                margin: const EdgeInsets.fromLTRB(20, 14, 20, 10),
                padding: const EdgeInsets.all(3),
                decoration: BoxDecoration(
                  color: surfaceElevated,
                  borderRadius: BorderRadius.circular(9),
                  border: Border.all(color: borderSubtle),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: _segmentTab(
                        index: 0,
                        title: 'Firmas y Oficio',
                        icon: Icons.edit_note_rounded,
                      ),
                    ),
                    Expanded(
                      child: _segmentTab(
                        index: 1,
                        title: 'Plantillas Word y Excel',
                        icon: Icons.file_present_rounded,
                      ),
                    ),
                  ],
                ),
              ),

              // Contenido dinámico
              Expanded(
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final content = _selectedTab == 0
                        ? _buildFirmasTab()
                        : _buildPlantillasTab();
                    if (constraints.maxWidth >= 700) {
                      return Padding(
                        padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Expanded(
                              flex: 10,
                              child: SingleChildScrollView(child: content),
                            ),
                            const SizedBox(width: 18),
                            Expanded(
                              flex: 11,
                              child: _buildDocumentPreview(),
                            ),
                          ],
                        ),
                      );
                    }
                    return SingleChildScrollView(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 22,
                        vertical: 8,
                      ),
                      child: Column(
                        children: [
                          content,
                          const SizedBox(height: 12),
                          SizedBox(
                            height: 520,
                            child: _buildDocumentPreview(),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),

              Divider(height: 1, thickness: 1, color: borderSubtle),

              // Footer con botones
              Padding(
                padding: const EdgeInsets.fromLTRB(22, 12, 22, 14),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    TextButton(
                      onPressed: () => Navigator.of(context).pop(),
                      style: TextButton.styleFrom(
                        foregroundColor: textSecondary,
                        padding: const EdgeInsets.symmetric(
                            horizontal: 16, vertical: 10),
                      ),
                      child: const Text('Cancelar',
                          style: TextStyle(
                              fontSize: 13, fontWeight: FontWeight.w500)),
                    ),
                    const SizedBox(width: 10),
                    ElevatedButton(
                      onPressed: _saveData,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: accentPetrol,
                        foregroundColor: Colors.white,
                        elevation: 0,
                        padding: const EdgeInsets.symmetric(
                            horizontal: 18, vertical: 10),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                      child: const Text(
                        'Guardar Cambios',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          letterSpacing: -0.1,
                        ),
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

  Widget _segmentTab({
    required int index,
    required String title,
    required IconData icon,
  }) {
    final isSelected = _selectedTab == index;
    return InkWell(
      onTap: () => setState(() => _selectedTab = index),
      borderRadius: BorderRadius.circular(7),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 120),
        padding: const EdgeInsets.symmetric(vertical: 7),
        decoration: BoxDecoration(
          color: isSelected ? surfaceCard : Colors.transparent,
          borderRadius: BorderRadius.circular(7),
          boxShadow: isSelected
              ? [
                  BoxShadow(
                    color: Colors.black
                        .withValues(alpha: isVoxelDarkMode ? 0.25 : 0.06),
                    blurRadius: 4,
                    offset: const Offset(0, 1),
                  ),
                ]
              : null,
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              icon,
              size: 16,
              color: isSelected ? accentPetrol : textSecondary,
            ),
            const SizedBox(width: 7),
            Text(
              title,
              style: TextStyle(
                color: isSelected ? textPrimary : textSecondary,
                fontSize: 12.5,
                fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
                fontFamily: '-apple-system',
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFirmasTab() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _fieldGroupTitle('DESTINATARIO OFICIAL (DIRECTOR O COORDINADOR)'),
        const SizedBox(height: 8),
        _inputField(
          label: 'A quien se dirige el reporte',
          controller: _directorCtrl,
          hint: 'Ej. JUAN DIONISIO CRUZ GUERRERO',
        ),
        const SizedBox(height: 10),
        _inputField(
          label: 'Cargo institucional',
          controller: _directorRoleCtrl,
          hint: 'Ej. Director del Instituto Tecnológico de Ciudad Madero',
        ),
        const SizedBox(height: 18),
        _fieldGroupTitle('JEFATURA DE DEPARTAMENTO O LABORATORIO'),
        const SizedBox(height: 8),
        _inputField(
          label: 'Nombre del Encargado / Jefe',
          controller: _encargadoCtrl,
          hint: 'Ej. CÉSAR DAVID RIVERA TOSCANO',
        ),
        const SizedBox(height: 10),
        _inputField(
          label: 'Puesto del Encargado',
          controller: _encargadoRoleCtrl,
          hint: 'Ej. ENCARGADO DEL DEPTO. DE ING. INDUSTRIAL',
        ),
        const SizedBox(height: 18),
        _fieldGroupTitle('RESPONSABLE O AUXILIAR QUE ELABORA'),
        const SizedBox(height: 8),
        _inputField(
          label: 'Nombre de quien elabora',
          controller: _remitenteCtrl,
          hint: 'Ej. Néstor Hilario Torres Campa',
        ),
        const SizedBox(height: 10),
        _inputField(
          label: 'Cargo o función',
          controller: _remitenteRoleCtrl,
          hint: 'Ej. Auxiliar administrativo',
        ),
        const SizedBox(height: 18),
        _fieldGroupTitle('DATOS DE CABECERA Y LEMA'),
        const SizedBox(height: 8),
        _inputField(
          label: 'Departamento',
          controller: _departmentCtrl,
          hint: 'Ej. Departamento de Ingeniería Industrial',
        ),
        const SizedBox(height: 10),
        _inputField(
          label: 'Lema del año',
          controller: _lemaCtrl,
          hint: 'Ej. 2026, Año de la Educación Tecnológica',
        ),
        const SizedBox(height: 10),
      ],
    );
  }

  Widget _buildDocumentPreview() {
    return Container(
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: surfaceCard,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: borderSubtle),
      ),
      child: Column(
        children: [
          Row(
            children: [
              Icon(Icons.visibility_rounded, size: 17, color: textSecondary),
              const SizedBox(width: 7),
              Expanded(
                child: Text(
                  'Vista Previa del Documento',
                  style: TextStyle(
                    color: textPrimary,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    fontFamily: '-apple-system',
                  ),
                ),
              ),
              IconButton(
                tooltip: 'Reducir vista previa',
                visualDensity: VisualDensity.compact,
                iconSize: 17,
                onPressed: _previewZoom > 0.8
                    ? () => setState(() => _previewZoom =
                        (_previewZoom - 0.1).clamp(0.8, 1.2).toDouble())
                    : null,
                icon: const Icon(Icons.zoom_out_rounded),
              ),
              Text(
                '${(_previewZoom * 100).round()}%',
                style: TextStyle(color: textSecondary, fontSize: 11),
              ),
              IconButton(
                tooltip: 'Ampliar vista previa',
                visualDensity: VisualDensity.compact,
                iconSize: 17,
                onPressed: _previewZoom < 1.2
                    ? () => setState(() => _previewZoom =
                        (_previewZoom + 0.1).clamp(0.8, 1.2).toDouble())
                    : null,
                icon: const Icon(Icons.zoom_in_rounded),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Row(
            children: [
              _previewSelector(
                title: 'Inventario Word',
                selected: _previewTemplate == 0,
                onTap: () => setState(() => _previewTemplate = 0),
              ),
              const SizedBox(width: 6),
              _previewSelector(
                title: 'Control Excel',
                selected: _previewTemplate == 1,
                onTap: () => setState(() => _previewTemplate = 1),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Expanded(
            child: ClipRect(
              child: Center(
                child: Transform.scale(
                  scale: _previewZoom,
                  child: _previewTemplate == 0
                      ? _buildWordPreviewContent()
                      : _buildExcelPreviewContent(),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _previewSelector({
    required String title,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return Expanded(
      child: InkWell(
        borderRadius: BorderRadius.circular(7),
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 120),
          padding: const EdgeInsets.symmetric(vertical: 7, horizontal: 5),
          decoration: BoxDecoration(
            color: selected
                ? accentPetrol.withValues(alpha: 0.12)
                : surfaceElevated,
            borderRadius: BorderRadius.circular(7),
            border: Border.all(
              color: selected
                  ? accentPetrol.withValues(alpha: 0.45)
                  : borderSubtle,
            ),
          ),
          child: Text(
            title,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: selected ? accentPetrol : textSecondary,
              fontSize: 11,
              fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildWordPreviewContent() {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.hasBoundedWidth
            ? constraints.maxWidth < 420
                ? constraints.maxWidth
                : 420.0
            : 420.0;
        final height =
            constraints.hasBoundedHeight ? constraints.maxHeight : 640.0;

        return SizedBox(
          width: width,
          height: height,
          child: Container(
            key: const ValueKey('institutional_word_template_preview'),
            decoration: BoxDecoration(
              color: Colors.white,
              border: Border.all(color: const Color(0xFFE2E5EA)),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x1A000000),
                  blurRadius: 8,
                  offset: Offset(0, 3),
                ),
              ],
            ),
            child: Column(
              children: [
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.all(8),
                    child: FittedBox(
                      fit: BoxFit.contain,
                      child: Image.asset(
                        'assets/inventory_template_reference.png',
                        key:
                            const ValueKey('institutional_word_template_image'),
                      ),
                    ),
                  ),
                ),
                const Padding(
                  padding: EdgeInsets.fromLTRB(12, 8, 12, 12),
                  child: Text(
                    'Muestra del formato original. Los datos actuales se aplican al generar el documento Word.',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 10),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  String _previewText(String text) {
    return text
        .replaceAll(
          InstitutionalSettings.defaultDirectorName,
          _directorCtrl.text,
        )
        .replaceAll(
          InstitutionalSettings.defaultDirectorRole,
          _directorRoleCtrl.text,
        )
        .replaceAll(
          InstitutionalSettings.defaultRemitenteName,
          _remitenteCtrl.text,
        )
        .replaceAll(
          InstitutionalSettings.defaultRemitenteRole,
          _remitenteRoleCtrl.text,
        )
        .replaceAll(
          InstitutionalSettings.defaultEncargadoName,
          _encargadoCtrl.text,
        )
        .replaceAll(
          InstitutionalSettings.defaultEncargadoRole,
          _encargadoRoleCtrl.text,
        )
        .replaceAll(
          InstitutionalSettings.defaultDepartment,
          _departmentCtrl.text,
        );
  }

  Widget _buildExcelPreviewContent() {
    return FutureBuilder<_ExcelPreviewData>(
      future: _excelPreviewFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snapshot.hasError) {
          return _previewError(
            'No se pudo leer la plantilla Excel',
            snapshot.error,
          );
        }
        final data = snapshot.data;
        if (data == null) {
          return _previewError(
            'No se pudo leer la plantilla Excel',
            StateError('La plantilla no devolvió datos.'),
          );
        }
        return _buildExcelSheet(data);
      },
    );
  }

  Widget _buildExcelSheet(_ExcelPreviewData data) {
    final nonEmptyRows = data.rows
        .asMap()
        .entries
        .where((entry) => entry.value.any((value) => value.trim().isNotEmpty))
        .toList();

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: const Color(0xFFE2E5EA)),
      ),
      child: Column(
        children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            color: const Color(0xFFE8EEF7),
            child: Text(
              data.sheetName,
              style: const TextStyle(
                color: Color(0xFF123D7A),
                fontSize: 11,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          Expanded(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: SizedBox(
                width: 1120,
                child: ListView.builder(
                  itemCount: nonEmptyRows.length,
                  itemBuilder: (context, index) {
                    final entry = nonEmptyRows[index];
                    return Row(
                      children: [
                        _excelCell('${entry.key + 1}',
                            width: 34, isIndex: true),
                        for (var column = 0; column < 12; column++)
                          _excelCell(
                            column < entry.value.length
                                ? _previewText(entry.value[column])
                                : '',
                            width: column == 6 ? 150 : 84,
                            isHeader: index == 0,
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
    );
  }

  Widget _excelCell(
    String value, {
    required double width,
    bool isHeader = false,
    bool isIndex = false,
  }) {
    return Container(
      width: width,
      height: isHeader ? 48 : 38,
      alignment: Alignment.centerLeft,
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 3),
      decoration: BoxDecoration(
        color: isHeader
            ? const Color(0xFFE8EEF7)
            : (isIndex ? const Color(0xFFF3F5F8) : Colors.white),
        border: Border.all(color: const Color(0xFFD4D9E1), width: 0.5),
      ),
      child: Text(
        value,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          color: const Color(0xFF202124),
          fontSize: isHeader ? 7.5 : 7,
          fontWeight: isHeader ? FontWeight.w700 : FontWeight.normal,
        ),
      ),
    );
  }

  Widget _previewError(String title, Object? error) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.error_outline_rounded, color: Colors.redAccent),
            const SizedBox(height: 8),
            Text(
              title,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: textPrimary,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              '$error',
              textAlign: TextAlign.center,
              style: TextStyle(color: textSecondary, fontSize: 10),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPlantillasTab() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'El reporte de inventario Word usa el formato oficial mostrado en la vista previa y conserva su membrete, logos y tablas. La plantilla Word personalizada se utiliza para las solicitudes de materiales; la de Excel, para el control de impresiones.',
          style: TextStyle(
            color: textSecondary,
            fontSize: 12.5,
            height: 1.4,
            fontFamily: '-apple-system',
          ),
        ),
        const SizedBox(height: 16),

        // Tarjeta Word
        _templateCard(
          title: 'Plantilla Word para Solicitudes de Materiales (.docx)',
          subtitle:
              'La plantilla cargada se aplica a las solicitudes de materiales. El reporte de inventario usa siempre el formato oficial mostrado arriba.',
          customName: _customWordName,
          fileExtension: '.docx',
          onUpload: _pickWordTemplate,
          onDownload: _downloadWordTemplate,
          onReset: _customWordName != null ? _resetWordTemplate : null,
        ),

        const SizedBox(height: 14),

        // Tarjeta Excel
        _templateCard(
          title: 'Plantilla de Control de Impresiones en Excel (.xlsx)',
          subtitle:
              'Libro de cálculo oficial CMI con encabezados de departamento y columnas tabulares de piezas.',
          customName: _customExcelName,
          fileExtension: '.xlsx',
          onUpload: _pickExcelTemplate,
          onDownload: _downloadExcelTemplate,
          onReset: _customExcelName != null ? _resetExcelTemplate : null,
        ),
      ],
    );
  }

  Widget _templateCard({
    required String title,
    required String subtitle,
    required String? customName,
    required String fileExtension,
    required VoidCallback onUpload,
    required VoidCallback onDownload,
    required VoidCallback? onReset,
  }) {
    final isCustom = customName != null && customName.isNotEmpty;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: surfaceElevated,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: isCustom ? accentPetrol.withValues(alpha: 0.35) : borderSubtle,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  title,
                  style: TextStyle(
                    color: textPrimary,
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    fontFamily: '-apple-system',
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: isCustom
                      ? accentPetrol.withValues(alpha: 0.12)
                      : borderSubtle.withValues(alpha: 0.5),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  isCustom ? 'Personalizada' : 'Predeterminada',
                  style: TextStyle(
                    color: isCustom ? accentPetrol : textSecondary,
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            subtitle,
            style: TextStyle(
              color: textSecondary,
              fontSize: 12,
              fontFamily: '-apple-system',
            ),
          ),
          if (isCustom) ...[
            const SizedBox(height: 8),
            Row(
              children: [
                const Icon(Icons.check_circle_outline_rounded,
                    size: 14, color: accentPetrol),
                const SizedBox(width: 5),
                Expanded(
                  child: Text(
                    'Archivo activo: $customName',
                    style: TextStyle(
                      color: textPrimary,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
          ],
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              OutlinedButton.icon(
                onPressed: onUpload,
                icon: const Icon(Icons.upload_file_rounded, size: 15),
                label: Text('Subir $fileExtension'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: accentPetrol,
                  side: BorderSide(color: accentPetrol.withValues(alpha: 0.4)),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(7),
                  ),
                ),
              ),
              OutlinedButton.icon(
                onPressed: onDownload,
                icon: const Icon(Icons.download_rounded, size: 15),
                label: const Text('Descargar actual'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: textPrimary,
                  side: BorderSide(color: borderSubtle),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(7),
                  ),
                ),
              ),
              if (onReset != null)
                TextButton.icon(
                  onPressed: onReset,
                  icon: Icon(Icons.restore_rounded,
                      size: 15, color: textSecondary),
                  label: Text('Restablecer',
                      style: TextStyle(color: textSecondary, fontSize: 12)),
                  style: TextButton.styleFrom(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _fieldGroupTitle(String title) {
    return Text(
      title,
      style: TextStyle(
        color: textSecondary,
        fontSize: 10.5,
        fontWeight: FontWeight.w700,
        letterSpacing: 0.6,
        fontFamily: '-apple-system',
      ),
    );
  }

  Widget _inputField({
    required String label,
    required TextEditingController controller,
    required String hint,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            color: textPrimary,
            fontSize: 12,
            fontWeight: FontWeight.w600,
            fontFamily: '-apple-system',
          ),
        ),
        const SizedBox(height: 4),
        Container(
          height: 38,
          decoration: BoxDecoration(
            color: surfaceCard,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: borderSubtle),
          ),
          child: TextField(
            controller: controller,
            onChanged: (_) => _handleInputChanged(),
            style: TextStyle(
              color: textPrimary,
              fontSize: 13,
              fontFamily: '-apple-system',
            ),
            decoration: InputDecoration(
              hintText: hint,
              hintStyle: TextStyle(color: textMuted, fontSize: 12),
              isDense: true,
              border: InputBorder.none,
              contentPadding:
                  const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
            ),
          ),
        ),
      ],
    );
  }
}

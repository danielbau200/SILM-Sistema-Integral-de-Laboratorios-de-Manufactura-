import 'package:flutter/foundation.dart';
import 'database.dart';
import 'models.dart';
import 'theme.dart';

class AuthViewModel extends ChangeNotifier {
  String? error;
  bool login(String email, String password) {
    final cleanEmail = email.trim().toLowerCase();
    if ((cleanEmail == 'admin' ||
            cleanEmail == 'admin@silm.com' ||
            cleanEmail == 'admin@voxel.com') &&
        password.trim() == 'admin123') {
      error = null;
      return true;
    }
    error = 'Credenciales incorrectas. Usa admin/admin123';
    notifyListeners();
    return false;
  }
}

class PrintViewModel extends ChangeNotifier {
  final AppDatabase db;
  List<PrintRecord> allRecords = [];
  PrintRecord? selectedRecord;
  String? error;
  bool _disposed = false;
  PrintViewModel(this.db) {
    refresh();
  }
  Future<void> refresh() async {
    try {
      final records = await db.records();
      if (_disposed) return;
      error = null;
      allRecords = records;
      notifyListeners();
    } catch (exception) {
      if (_disposed) return;
      error = 'No se pudieron cargar los registros: $exception';
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  int get totalPrints => allRecords.length;
  int get totalPieces => allRecords.fold(0, (sum, r) => sum + r.cantidad);
  double get totalGrams => allRecords.fold(0.0, (sum, r) => sum + r.totalGrams);
  double get totalPlaGrams => allRecords.fold(
      0.0,
      (sum, r) =>
          sum +
          r.materials
              .where((m) => m.type.toUpperCase() == 'PLA')
              .fold(0.0, (s, m) => s + (m.grams * r.cantidad)));
  double get totalPetgGrams => allRecords.fold(
      0.0,
      (sum, r) =>
          sum +
          r.materials
              .where((m) => m.type.toUpperCase() == 'PETG')
              .fold(0.0, (s, m) => s + (m.grams * r.cantidad)));

  PrintRecord? get latestRecord => allRecords.isEmpty ? null : allRecords.first;

  /// Retorna un rango continuo de meses (rellena con 0 los meses intermedios como JUN, JUL, AGO)
  List<MonthlyStats> get monthlyAnalytics {
    final now = DateTime.now();
    DateTime start;
    DateTime end = DateTime(now.year, now.month, 1);

    if (allRecords.isEmpty) {
      // Si no hay registros, mostramos los últimos 6 meses en cero
      start = DateTime(now.year, now.month - 5, 1);
    } else {
      final sortedDates = allRecords
          .map((r) => DateTime.fromMillisecondsSinceEpoch(r.date))
          .toList()
        ..sort();
      final earliest = sortedDates.first;
      final latest = sortedDates.last;
      start = DateTime(earliest.year, earliest.month, 1);
      final latestMonth = DateTime(latest.year, latest.month, 1);
      if (latestMonth.isAfter(end)) end = latestMonth;

      // Asegurar al menos 6 meses de rango para una gráfica visualmente balanceada
      final monthDiff = (end.year - start.year) * 12 + end.month - start.month;
      if (monthDiff < 5) {
        start = DateTime(end.year, end.month - 5, 1);
      }
    }

    final grouped = <String, List<PrintRecord>>{};
    for (final record in allRecords) {
      final date = DateTime.fromMillisecondsSinceEpoch(record.date);
      final key = '${date.year}-${date.month}';
      grouped.putIfAbsent(key, () => []).add(record);
    }

    final result = <MonthlyStats>[];
    var current = DateTime(start.year, start.month, 1);
    while (!current.isAfter(end)) {
      final key = '${current.year}-${current.month}';
      final recordsInMonth = grouped[key] ?? [];
      final grams = recordsInMonth.fold(
          0.0,
          (sum, r) =>
              sum +
              r.materials.fold(0.0, (s, m) => s + (m.grams * r.cantidad)));
      final pieces = recordsInMonth.fold(0, (sum, r) => sum + r.cantidad);
      result.add(MonthlyStats(
        _month(current.month),
        grams,
        pieces, // Suma de cantidades producidas
        current.millisecondsSinceEpoch,
      ));
      current = DateTime(current.year, current.month + 1, 1);
    }

    return result;
  }

  /// Desglose de consumo por material (gramos totales = gramos × cantidad)
  Map<String, double> get materialBreakdown {
    final map = <String, double>{};
    for (final r in allRecords) {
      for (final m in r.materials) {
        final key = m.type.trim().toUpperCase();
        map[key] = (map[key] ?? 0.0) + (m.grams * r.cantidad);
      }
    }
    return map;
  }

  /// Desglose de consumo por color (nombre del color y gramos totales = gramos × cantidad)
  Map<String, double> get colorBreakdown {
    final map = <String, double>{};
    for (final r in allRecords) {
      for (final m in r.materials) {
        final colorObj = findVoxelColor(value: m.color, name: m.colorName);
        final key = colorObj.name;
        map[key] = (map[key] ?? 0.0) + (m.grams * r.cantidad);
      }
    }
    return map;
  }

  String _month(int month) => const [
        'ENE',
        'FEB',
        'MAR',
        'ABR',
        'MAY',
        'JUN',
        'JUL',
        'AGO',
        'SEP',
        'OCT',
        'NOV',
        'DIC'
      ][month - 1];

  void selectRecord(PrintRecord? record) {
    selectedRecord = record;
    notifyListeners();
  }

  Future<void> saveRecord(PrintRecord record) async {
    if (record.id == 0) {
      await db.insertRecord(record);
    } else {
      await db.updateRecord(record);
    }
    await refresh();
  }

  Future<void> deleteRecord(PrintRecord record) async {
    final deleted = await db.deleteRecord(record);
    if (deleted != 1) {
      throw StateError('El registro de impresión ya no existe.');
    }
    await refresh();
  }
}

class InventoryViewModel extends ChangeNotifier {
  final AppDatabase db;
  late final Future<void> _initialization;
  List<InventoryItem> inventoryItems = [];
  List<ExternalMaterial> externalMaterials = [];
  List<MaterialCatalogItem> materialCatalog = [];
  List<ColorCatalogItem> colorCatalog = [];
  String? error;
  bool _disposed = false;

  InventoryViewModel(this.db) {
    _initialization = _init();
  }

  Future<void> _init() async {
    try {
      const materials = [
        'PLA',
        'PETG',
        'ABS',
        'TPU',
        'ASA',
        'Nylon',
        'Carbon Fiber',
        'Resina'
      ];
      await db.ensureDefaultCatalog(
        materials:
            materials.map((item) => MaterialCatalogItem(item, false)).toList(),
        colors: voxelColorPalette
            .map((item) => ColorCatalogItem(item.name, item.hex, false))
            .toList(),
      );
      if (_disposed) return;
      await _refresh();
    } catch (exception) {
      if (_disposed) return;
      error = 'No se pudo iniciar el inventario: $exception';
      notifyListeners();
    }
  }

  Future<void> refresh() async {
    await _initialization;
    await _refresh();
  }

  Future<void> _refresh() async {
    try {
      final items = await db.inventory();
      final external = await db.externalMaterials();
      final materials = await db.materialCatalog();
      final colors = await db.colorCatalog();
      if (_disposed) return;
      error = null;
      inventoryItems = items;
      externalMaterials = external;
      materialCatalog = materials;
      colorCatalog = colors;
      notifyListeners();
    } catch (exception) {
      if (_disposed) return;
      error = 'No se pudo cargar el inventario: $exception';
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  int get lowStockCount => inventoryItems
      .where(
          (i) => i.stockInicial > 0 && (i.stockActual / i.stockInicial) <= 0.2)
      .length;

  List<InventoryItem> get lowStockItems => inventoryItems
      .where(
          (i) => i.stockInicial > 0 && (i.stockActual / i.stockInicial) <= 0.2)
      .toList();

  InventoryItem? findMatchingItem(
    String material, {
    String? colorName,
    String? colorHex,
    int? colorValue,
    String? preferredItemId,
  }) {
    if (preferredItemId != null && preferredItemId.isNotEmpty) {
      for (final item in inventoryItems) {
        if (item.isConsumable) continue;
        if (item.id == preferredItemId) return item;
      }
    }

    final matClean = material.trim().toLowerCase();
    final targetColor =
        findVoxelColor(value: colorValue, name: colorName, hex: colorHex);

    final matching = <InventoryItem>[];
    for (final item in inventoryItems) {
      if (item.isConsumable) continue;
      if (item.material.trim().toLowerCase() == matClean) {
        if (item.color.trim().toLowerCase() == targetColor.name.toLowerCase() ||
            item.colorHex.replaceAll('#', '').toUpperCase() ==
                targetColor.hex.replaceAll('#', '').toUpperCase()) {
          matching.add(item);
        }
      }
    }

    if (matching.isEmpty) return null;

    // Prioridad 1: Bobina que ya está en uso con stock disponible
    for (final item in matching) {
      if (item.isEnUso && item.stockActual > 0) return item;
    }

    // Prioridad 2: Bobina con stock disponible
    for (final item in matching) {
      if (item.stockActual > 0) return item;
    }

    return matching.first;
  }

  double getAvailableStock(
    String material, {
    String? colorName,
    String? colorHex,
    int? colorValue,
    String? preferredItemId,
  }) {
    final item = findMatchingItem(
      material,
      colorName: colorName,
      colorHex: colorHex,
      colorValue: colorValue,
      preferredItemId: preferredItemId,
    );
    return item?.stockActual ?? 0.0;
  }

  /// Descuenta gramos del inventario y marca el carrete como en uso.
  /// Retorna verdadero si la bobina quedó en estado de bajo stock (<= 20%).
  Future<bool> deductGrams(
    String material,
    double grams, {
    String? colorName,
    String? colorHex,
    int? colorValue,
    String? preferredItemId,
  }) async {
    final item = findMatchingItem(
      material,
      colorName: colorName,
      colorHex: colorHex,
      colorValue: colorValue,
      preferredItemId: preferredItemId,
    );
    if (item == null) return false;

    item.stockActual = (item.stockActual - grams).clamp(0.0, double.infinity);
    item.enUso = true;
    await db.updateItem(item);
    await refresh();

    final isLow =
        item.stockInicial > 0 && (item.stockActual / item.stockInicial) <= 0.2;
    return isLow;
  }

  Future<void> toggleEnUso(InventoryItem item, bool enUso) async {
    item.enUso = enUso;
    await db.updateItem(item);
    await refresh();
  }

  /// Devuelve gramos al inventario (ej. al eliminar o reducir una impresión).
  Future<void> restoreGrams(
    String material,
    double grams, {
    String? colorName,
    String? colorHex,
    int? colorValue,
  }) async {
    final item = findMatchingItem(
      material,
      colorName: colorName,
      colorHex: colorHex,
      colorValue: colorValue,
    );
    if (item == null) return;

    item.stockActual =
        (item.stockActual + grams).clamp(0.0, item.stockInicial * 2);
    await db.updateItem(item);
    await refresh();
  }

  Future<double> deletePrintRecord(
    PrintRecord record, {
    required bool returnToStock,
  }) async {
    final updatedItems = <String, InventoryItem>{};
    var restoredGrams = 0.0;

    if (returnToStock) {
      for (final material in record.materials) {
        final item = findMatchingItem(
          material.type,
          colorName: material.colorName,
          colorValue: material.color,
        );
        if (item == null) continue;

        final current = updatedItems[item.id] ?? item;
        final newStock =
            (current.stockActual + material.grams * record.cantidad)
                .clamp(0.0, current.stockInicial * 2)
                .toDouble();
        restoredGrams += newStock - current.stockActual;
        updatedItems[item.id] = current.copyWith(stockActual: newStock);
      }
    }

    final deleted = await db.deleteRecord(
      record,
      inventoryUpdates: updatedItems.values.toList(),
    );
    if (deleted != 1) {
      throw StateError('El registro de impresión ya no existe.');
    }
    await refresh();
    return restoredGrams;
  }

  static const List<String> defaultBrands = [
    'eSun',
    'Sunlu',
    'Polymaker',
    'Creality',
    'Bambu Lab',
    'Overture',
    'Prusament',
    'Anycubic',
    'Flashforge',
    'Printalot',
    'GST3D',
    'Hatchbox',
    'Kingroon',
    'Genérica',
  ];

  static const List<String> defaultFinishes = [
    'Estándar',
    'Insumo',
    'Silk (Seda)',
    'Mate',
    'Glitter / Brillante',
    'Fibra de Carbono',
    'Transparente',
    'Madera / Wood',
    'Mármol / Marble',
    'Glow in Dark',
  ];

  double get totalGramsInStock =>
      inventoryItems.fold(0.0, (sum, i) => sum + i.stockActual);

  double get totalKgInStock => totalGramsInStock / 1000.0;

  double get totalInventoryValue =>
      inventoryItems.fold(0.0, (sum, i) => sum + i.currentEstimatedValue);

  int get activeSpoolsCount =>
      inventoryItems.where((i) => !i.isDepleted).length;

  int get depletedStockCount =>
      inventoryItems.where((i) => i.isDepleted).length;

  List<String> get allBrands {
    final set = <String>{...defaultBrands};
    for (final item in inventoryItems) {
      if (item.brand.trim().isNotEmpty) set.add(item.brand.trim());
    }
    return set.toList();
  }

  Future<void> setExactStock(InventoryItem item, double newStock) async {
    item.stockActual = newStock.clamp(0.0, double.infinity);
    await db.updateItem(item);
    await refresh();
  }

  Future<void> addItem(InventoryItem item) async {
    await db.insertItem(item);
    await db.insertMaterial(MaterialCatalogItem(item.material));
    await db.insertColor(ColorCatalogItem(item.color, item.colorHex));
    await refresh();
  }

  Future<void> addExternalMaterial(ExternalMaterial item) async {
    await db.insertExternalMaterial(item);
    await refresh();
  }

  Future<void> keepExternalMaterialOutside(ExternalMaterial item) async {
    await db.keepExternalMaterialOutside(item.id);
    await refresh();
  }

  Future<void> discardExternalMaterial(ExternalMaterial item) async {
    await db.deleteExternalMaterial(item.id);
    await refresh();
  }

  Future<void> addExternalMaterialToInventory(
    ExternalMaterial external,
  ) async {
    final externalNotes = <String>[
      if (external.source?.trim().isNotEmpty == true)
        'Procedencia externa: ${external.source!.trim()}',
      if (external.notes?.trim().isNotEmpty == true) external.notes!.trim(),
    ];
    final item = InventoryItem(
      id: external.id.startsWith('demo-')
          ? 'demo-inventory-${external.id.substring(5)}'
          : null,
      material: external.material,
      color: external.color,
      colorHex: external.colorHex,
      stockActual: external.grams,
      stockInicial: external.initialGrams,
      brand: external.brand,
      finish: external.finish,
      price: external.price,
      tareWeight: external.tareWeight,
      diameter: external.diameter,
      tempNozzle: external.tempNozzle,
      tempBed: external.tempBed,
      enUso: external.enUso,
      notes: externalNotes.isEmpty ? null : externalNotes.join(' · '),
      location: 'CMI',
    );
    await db.moveExternalMaterialToInventory(external, item);
    await refresh();
  }

  Future<void> updateItem(InventoryItem item) async {
    await db.updateItem(item);
    await db.insertMaterial(MaterialCatalogItem(item.material));
    await db.insertColor(ColorCatalogItem(item.color, item.colorHex));
    await refresh();
  }

  Future<void> addConsumableToInventory({
    required String name,
    required double quantity,
    required double cost,
    String unit = 'piezas',
    String brand = 'Genérica',
    String location = 'CMI',
    String? link,
    String? notes,
  }) async {
    final cleanName = name.trim();
    final cleanUnit = unit.trim().isEmpty ? 'piezas' : unit.trim();
    final existing = inventoryItems.where((item) {
      return item.material.trim().toLowerCase() == 'consumible' &&
          item.color.trim().toLowerCase() == cleanName.toLowerCase() &&
          item.stockUnit.trim().toLowerCase() == cleanUnit.toLowerCase();
    }).toList();

    if (existing.isNotEmpty) {
      final item = existing.first;
      item.stockActual = item.stockActual + quantity;
      item.stockInicial = item.stockInicial + quantity;
      item.price = item.price + cost;
      if (brand.trim().isNotEmpty && brand.trim() != 'Genérica') {
        item.brand = brand.trim();
      }
      if (location.trim().isNotEmpty) item.location = location.trim();
      item.notes = [
        if (item.notes?.trim().isNotEmpty == true) item.notes!.trim(),
        if (notes?.trim().isNotEmpty == true) notes!.trim(),
        if (link?.trim().isNotEmpty == true) 'Enlace: ${link!.trim()}',
      ].join(' · ');
      await db.updateItem(item);
      await refresh();
      return;
    }

    await addItem(
      InventoryItem(
        material: 'Consumible',
        color: cleanName,
        stockActual: quantity,
        stockInicial: quantity,
        stockUnit: cleanUnit,
        brand: brand.trim().isEmpty ? 'Genérica' : brand.trim(),
        finish: 'Insumo',
        price: cost,
        location: location.trim().isEmpty ? 'CMI' : location.trim(),
        notes: [
          if (notes?.trim().isNotEmpty == true) notes!.trim(),
          if (link?.trim().isNotEmpty == true) 'Enlace: ${link!.trim()}',
        ].join(' · ').isEmpty
            ? null
            : [
                if (notes?.trim().isNotEmpty == true) notes!.trim(),
                if (link?.trim().isNotEmpty == true) 'Enlace: ${link!.trim()}',
              ].join(' · '),
      ),
    );
  }

  Future<void> duplicateItem(InventoryItem item) async {
    final copy = item.copyWith(
      id: DateTime.now().microsecondsSinceEpoch.toString(),
      stockActual: item.stockInicial,
    );
    await addItem(copy);
  }

  Future<void> updateStock(InventoryItem item, double delta) async {
    item.stockActual =
        (item.stockActual + delta).clamp(0.0, item.stockInicial * 2).toDouble();
    await db.updateItem(item);
    await refresh();
  }

  Future<void> deleteItem(InventoryItem item) async {
    await db.deleteItem(item);
    await refresh();
  }

  Future<void> retireExternalItem(InventoryItem item) async {
    await db.retireExternalItem(item.id);
    await refresh();
  }
}

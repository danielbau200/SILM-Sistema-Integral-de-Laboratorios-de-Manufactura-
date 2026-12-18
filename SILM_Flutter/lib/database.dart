import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'models.dart';
import 'postgres_sync_service.dart';

class AppDatabase {
  static const _storageKey = 'silm_database_v1';
  static Future<void>? _ready;
  static final _records = <PrintRecord>[];
  static final _inventory = <InventoryItem>[];
  static final _externalMaterials = <ExternalMaterial>[];
  static final _materials = <MaterialCatalogItem>[];
  static final _colors = <ColorCatalogItem>[];
  static int _nextRecordId = 1;

  @visibleForTesting
  static void resetForTesting() {
    _ready = null;
    _records.clear();
    _inventory.clear();
    _externalMaterials.clear();
    _materials.clear();
    _colors.clear();
    _nextRecordId = 1;
  }

  static Future<void> _ensureReady() => _ready ??= _load();

  static Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_storageKey) ??
        prefs.getString('voxelcost3d_database_v1');
    if (raw == null) return;

    final data = Map<String, dynamic>.from(jsonDecode(raw) as Map);
    final rawRecords = _decodeList(data['records']);
    _records.addAll(rawRecords.map(PrintRecord.fromMap));
    _inventory
        .addAll(_decodeList(data['inventory']).map(InventoryItem.fromMap));
    _externalMaterials.addAll(
        _decodeList(data['externalMaterials']).map(ExternalMaterial.fromMap));
    _materials.addAll(_decodeList(data['materials']).map((item) =>
        MaterialCatalogItem(
            item['nombre'] as String, (item['esPersonalizado'] as int) == 1)));
    _colors.addAll(_decodeList(data['colors']).map((item) => ColorCatalogItem(
        item['nombre'] as String,
        item['hex'] as String,
        (item['esPersonalizado'] as int) == 1)));

    // Migración automática: asegurar cantidad >= 1 para registros legados y persistir
    var needsMigrationSave = false;
    for (final r in _records) {
      if (r.cantidad < 1) {
        r.cantidad = 1;
        needsMigrationSave = true;
      }
    }
    if (rawRecords.any((m) => !m.containsKey('cantidad'))) {
      needsMigrationSave = true;
    }
    if (needsMigrationSave) {
      await _save();
    }

    if (_records.isNotEmpty) {
      _nextRecordId =
          _records.map((record) => record.id).reduce((a, b) => a > b ? a : b) +
              1;
    }

    // Sincronizar registros locales existentes con PostgreSQL (silm_db) en segundo plano
    _syncAllExistingToPostgres();
  }

  static Future<void> _syncAllExistingToPostgres() async {
    final pg = PostgresSyncService.instance;
    final invSnapshot = List<InventoryItem>.from(_inventory);
    final extSnapshot = List<ExternalMaterial>.from(_externalMaterials);
    final recSnapshot = List<PrintRecord>.from(_records);
    for (final item in invSnapshot) {
      await pg.upsertInventoryItem(item);
    }
    for (final ext in extSnapshot) {
      await pg.upsertExternalMaterial(ext);
    }
    for (final rec in recSnapshot) {
      await pg.upsertPrintRecord(rec);
    }
  }

  static List<Map<String, dynamic>> _decodeList(dynamic value) {
    if (value is! List) return [];
    return value.map((item) => Map<String, dynamic>.from(item as Map)).toList();
  }

  static Future<void> _save() async {
    final prefs = await SharedPreferences.getInstance();
    final saved = await prefs.setString(
      _storageKey,
      jsonEncode({
        'records': _records.map((item) => item.toMap()).toList(),
        'inventory': _inventory.map((item) => item.toMap()).toList(),
        'externalMaterials':
            _externalMaterials.map((item) => item.toMap()).toList(),
        'materials': _materials.map((item) => item.toMap()).toList(),
        'colors': _colors.map((item) => item.toMap()).toList(),
      }),
    );
    if (!saved) {
      throw StateError('El almacenamiento rechazó los cambios.');
    }
  }

  Future<List<PrintRecord>> records() async {
    await _ensureReady();
    return [..._records]..sort((a, b) => b.date.compareTo(a.date));
  }

  Future<void> removeDemoDataIfPresent() async {
    await _ensureReady();
    final previousRecords = [..._records];
    final previousInventory = [..._inventory];
    final previousExternalMaterials = [..._externalMaterials];
    _records.removeWhere(
      (record) => record.projectName?.startsWith('DEMO: ') == true,
    );
    _inventory.removeWhere((item) => item.id.startsWith('demo-'));
    _externalMaterials.removeWhere((item) => item.id.startsWith('demo-'));

    if (_records.length == previousRecords.length &&
        _inventory.length == previousInventory.length &&
        _externalMaterials.length == previousExternalMaterials.length) {
      return;
    }

    try {
      await _save();
    } catch (_) {
      _records
        ..clear()
        ..addAll(previousRecords);
      _inventory
        ..clear()
        ..addAll(previousInventory);
      _externalMaterials
        ..clear()
        ..addAll(previousExternalMaterials);
      rethrow;
    }
  }

  Future<void> seedTemporaryDemoData() async {
    await _ensureReady();
    final now = DateTime.now();
    final demoConsumables = <InventoryItem>[
      InventoryItem(
        id: 'demo-consumable-nozzle',
        material: 'Consumible',
        color: 'Boquilla de acero 0.4 mm',
        stockActual: 4,
        stockInicial: 6,
        stockUnit: 'piezas',
        brand: 'Genérica',
        finish: 'Insumo',
        price: 240,
        location: 'CMI · Gabinete de herramientas',
        notes: 'DEMO: boquillas de repuesto para impresoras 3D.',
      ),
      InventoryItem(
        id: 'demo-consumable-glue',
        material: 'Consumible',
        color: 'Adhesivo para cama',
        stockActual: 2,
        stockInicial: 3,
        stockUnit: 'frascos',
        brand: 'Genérica',
        finish: 'Insumo',
        price: 150,
        location: 'CMI · Estante de consumibles',
        notes: 'DEMO: adhesivo para mejorar la adherencia de impresión.',
      ),
      InventoryItem(
        id: 'demo-consumable-blade',
        material: 'Consumible',
        color: 'Cuchilla de repuesto',
        stockActual: 5,
        stockInicial: 10,
        stockUnit: 'piezas',
        brand: 'Genérica',
        finish: 'Insumo',
        price: 100,
        location: 'CMI · Gabinete de herramientas',
        notes: 'DEMO: cuchillas para mantenimiento y acabado de piezas.',
      ),
    ];
    var demoConsumablesAdded = false;
    const demoConsumableUnits = {
      'demo-consumable-nozzle': 'piezas',
      'demo-consumable-glue': 'frascos',
      'demo-consumable-blade': 'piezas',
    };
    for (final item in _inventory) {
      final expectedUnit = demoConsumableUnits[item.id];
      if (expectedUnit != null &&
          item.stockUnit != expectedUnit &&
          (item.stockUnit == 'g' || item.stockUnit == 'piezas')) {
        item.stockUnit = expectedUnit;
        demoConsumablesAdded = true;
      }
    }
    final hasExistingDemoData = _records.any(
          (record) => record.projectName?.startsWith('DEMO: ') == true,
        ) ||
        _inventory.any((item) => item.id.startsWith('demo-')) ||
        _externalMaterials.any((item) => item.id.startsWith('demo-'));
    if (hasExistingDemoData) {
      for (final consumable in demoConsumables) {
        if (!_inventory.any((item) => item.id == consumable.id)) {
          _inventory.add(consumable);
          demoConsumablesAdded = true;
        }
      }
      if (demoConsumablesAdded) {
        await _save();
      }
      return;
    }
    final demoInventory = [
      ...demoConsumables,
      InventoryItem(
        id: 'demo-pla-white',
        material: 'PLA',
        color: 'Blanco',
        colorHex: '#FFFFFF',
        stockActual: 720,
        stockInicial: 1000,
        brand: 'eSun',
        finish: 'Estándar',
        price: 320,
        tareWeight: 220,
        tempNozzle: 210,
        tempBed: 60,
        location: 'CMI · Estante A1',
        notes: 'DEMO: compra de muestra a proveedor local.',
      ),
      InventoryItem(
        id: 'demo-petg-blue',
        material: 'PETG',
        color: 'Azul',
        colorHex: '#1E88E5',
        stockActual: 415,
        stockInicial: 1000,
        brand: 'Polymaker',
        finish: 'Transparente',
        price: 410,
        tareWeight: 230,
        tempNozzle: 240,
        tempBed: 80,
        location: 'CMI · Estante A2',
        notes: 'DEMO: adquirido para prototipos resistentes.',
      ),
      InventoryItem(
        id: 'demo-abs-black',
        material: 'ABS',
        color: 'Negro',
        colorHex: '#111111',
        stockActual: 180,
        stockInicial: 750,
        brand: 'Creality',
        finish: 'Estándar',
        price: 360,
        tareWeight: 210,
        tempNozzle: 250,
        tempBed: 100,
        location: 'CMI · Gabinete cerrado',
        notes: 'DEMO: compra institucional; carrete abierto.',
        enUso: true,
      ),
      InventoryItem(
        id: 'demo-tpu-red',
        material: 'TPU',
        color: 'Rojo',
        colorHex: '#E53935',
        stockActual: 890,
        stockInicial: 1000,
        brand: 'Sunlu',
        finish: 'Estándar',
        price: 520,
        tareWeight: 240,
        tempNozzle: 225,
        tempBed: 50,
        location: 'CMI · Estante B1',
        notes: 'DEMO: compra de muestra para piezas flexibles.',
      ),
      InventoryItem(
        id: 'demo-asa-gray',
        material: 'ASA',
        color: 'Gris',
        colorHex: '#808080',
        stockActual: 95,
        stockInicial: 1000,
        brand: 'Bambu Lab',
        finish: 'Mate',
        price: 590,
        tareWeight: 250,
        tempNozzle: 260,
        tempBed: 100,
        location: 'CMI · Estante B2',
        notes: 'DEMO: muestra de proveedor; existencia baja.',
        enUso: true,
      ),
      InventoryItem(
        id: 'demo-external-inventory-pla',
        material: 'PLA',
        color: 'Beige',
        colorHex: '#D7C4A3',
        stockActual: 630,
        stockInicial: 1000,
        brand: 'Hatchbox',
        finish: 'Mate',
        price: 0,
        tareWeight: 230,
        tempNozzle: 210,
        tempBed: 60,
        location: 'CMI · Estante externo A',
        notes: 'DEMO: préstamo temporal del equipo de robótica.',
        externalOwner: 'Equipo de robótica',
        enUso: true,
        isExternal: true,
      ),
      InventoryItem(
        id: 'demo-external-inventory-petg',
        material: 'PETG',
        color: 'Verde',
        colorHex: '#43A047',
        stockActual: 450,
        stockInicial: 750,
        brand: 'Prusament',
        finish: 'Estándar',
        price: 0,
        tareWeight: 220,
        tempNozzle: 245,
        tempBed: 85,
        location: 'CMI · Estante externo B',
        notes:
            'DEMO: carrete aportado temporalmente por la docente Ana Torres.',
        externalOwner: 'Docente Ana Torres',
        enUso: true,
        isExternal: true,
      ),
    ];

    final demoExternalMaterials = [
      ExternalMaterial(
        id: 'demo-external-pla',
        material: 'PLA',
        color: 'Naranja',
        colorHex: '#FB8C00',
        brand: 'Overture',
        grams: 360,
        initialGrams: 1000,
        finish: 'Silk (Seda)',
        price: 390,
        tempNozzle: 215,
        tempBed: 60,
        source: 'Préstamo de taller de robótica',
        notes: 'DEMO: pertenece al equipo estudiantil; no agregar al stock.',
        createdAt:
            now.subtract(const Duration(hours: 5)).millisecondsSinceEpoch,
      ),
      ExternalMaterial(
        id: 'demo-external-petg',
        material: 'PETG',
        color: 'Verde',
        colorHex: '#43A047',
        brand: 'Prusament',
        grams: 540,
        initialGrams: 750,
        finish: 'Estándar',
        price: 480,
        tempNozzle: 245,
        tempBed: 85,
        enUso: true,
        source: 'Aportación temporal de docente',
        notes: 'DEMO: material externo resguardado por su propietario.',
        createdAt: now.subtract(const Duration(days: 1)).millisecondsSinceEpoch,
        status: ExternalMaterialStatus.keptOutside,
      ),
    ];

    final demoRecords = [
      PrintRecord(
        pieceType: 'Engrane helicoidal',
        figureCategory: 'Prototipo',
        date: now.subtract(const Duration(days: 2)).millisecondsSinceEpoch,
        materials: [
          MaterialData(
            type: 'PETG',
            grams: 38,
            color: 0xFF1E88E5,
            colorName: 'Azul',
            brand: 'Polymaker',
          ),
        ],
        cantidad: 3,
        requesterType: 'Estudiante',
        requesterName: 'María López',
        requesterId: 'DEMO-2401',
        printerName: 'Bambulab A1 Mini Combo (Impresora #1)',
        printTime: '2h 18m',
        projectName: 'DEMO: Transmisión didáctica',
        notes: 'Pieza de prueba para ensamble mecánico.',
      ),
      PrintRecord(
        pieceType: 'Carcasa para sensor',
        figureCategory: 'Electrónica',
        date: now.subtract(const Duration(days: 5)).millisecondsSinceEpoch,
        materials: [
          MaterialData(
            type: 'PLA',
            grams: 46,
            color: 0xFFFFFFFF,
            colorName: 'Blanco',
            brand: 'eSun',
          ),
          MaterialData(
            type: 'TPU',
            grams: 8,
            color: 0xFFE53935,
            colorName: 'Rojo',
            brand: 'Sunlu',
            combine: false,
          ),
        ],
        cantidad: 2,
        hasMaterialCombination: true,
        requesterType: 'Docente',
        requesterName: 'Carlos Ruiz',
        requesterId: 'DEMO-EMP-18',
        printerName: 'Bambu Lab H2C (Impresora #1)',
        printTime: '3h 42m',
        projectName: 'DEMO: Instrumentación de laboratorio',
        notes: 'Carcasa rígida con aislante flexible.',
      ),
      PrintRecord(
        pieceType: 'Soporte angular',
        figureCategory: 'Refacción',
        date: now.subtract(const Duration(days: 9)).millisecondsSinceEpoch,
        materials: [
          MaterialData(
            type: 'ABS',
            grams: 72,
            color: 0xFF111111,
            colorName: 'Negro',
            brand: 'Creality',
          ),
        ],
        requesterType: 'Otro',
        customRequesterType: 'Mantenimiento',
        requesterName: 'Área de mantenimiento',
        requesterId: 'DEMO-MANT-02',
        printerName: 'Creality Ender V3 SE',
        printTime: '4h 05m',
        projectName: 'DEMO: Reparación de equipo',
      ),
      PrintRecord(
        pieceType: 'Articulación flexible',
        figureCategory: 'Educativo',
        date: now.subtract(const Duration(days: 15)).millisecondsSinceEpoch,
        materials: [
          MaterialData(
            type: 'TPU',
            grams: 24,
            color: 0xFFE53935,
            colorName: 'Rojo',
            brand: 'Sunlu',
          ),
        ],
        cantidad: 4,
        requesterType: 'Estudiante',
        requesterName: 'Diego Pérez',
        requesterId: 'DEMO-2408',
        printerName: 'Bambulab A1 Mini Combo (Impresora #2)',
        printTime: '5h 20m',
        projectName: 'DEMO: Práctica de materiales flexibles',
      ),
      PrintRecord(
        pieceType: 'Cubierta para exterior',
        figureCategory: 'Prototipo',
        date: now.subtract(const Duration(days: 22)).millisecondsSinceEpoch,
        materials: [
          MaterialData(
            type: 'ASA',
            grams: 95,
            color: 0xFF808080,
            colorName: 'Gris',
            brand: 'Bambu Lab',
            finish: 'Mate',
          ),
        ],
        requesterType: 'Docente',
        requesterName: 'Ana Torres',
        requesterId: 'DEMO-EMP-07',
        printerName: 'Flashforge Creator 3 Pro',
        printTime: '6h 12m',
        projectName: 'DEMO: Protección para sensor ambiental',
        notes: 'Muestra para validar resistencia a la intemperie.',
      ),
    ];

    final previousNextRecordId = _nextRecordId;
    for (final record in demoRecords) {
      record.id = _nextRecordId++;
    }
    _inventory.addAll(demoInventory);
    _externalMaterials.addAll(demoExternalMaterials);
    _records.addAll(demoRecords);

    try {
      await _save();
    } catch (_) {
      _inventory.removeWhere((item) => item.id.startsWith('demo-'));
      _externalMaterials.removeWhere((item) => item.id.startsWith('demo-'));
      _records.removeWhere(
        (record) => record.projectName?.startsWith('DEMO: ') == true,
      );
      _nextRecordId = previousNextRecordId;
      rethrow;
    }
  }

  Future<int> insertRecord(PrintRecord record) async {
    await _ensureReady();
    record.id = _nextRecordId++;
    _records.add(record);
    await _save();
    await PostgresSyncService.instance.upsertPrintRecord(record);
    return record.id;
  }

  Future<int> updateRecord(PrintRecord record) async {
    await _ensureReady();
    final index = _records.indexWhere((item) => item.id == record.id);
    if (index < 0) return 0;
    _records[index] = record;
    await _save();
    await PostgresSyncService.instance.upsertPrintRecord(record);
    return 1;
  }

  Future<int> deleteRecord(
    PrintRecord record, {
    List<InventoryItem> inventoryUpdates = const [],
  }) async {
    await _ensureReady();
    final recordIndex = _records.indexWhere((item) => item.id == record.id);
    if (recordIndex < 0) return 0;

    final removedRecord = _records.removeAt(recordIndex);
    final previousInventory = <int, InventoryItem>{};
    for (final updatedItem in inventoryUpdates) {
      final index = _inventory.indexWhere((item) => item.id == updatedItem.id);
      if (index < 0) continue;
      previousInventory[index] = _inventory[index];
      _inventory[index] = updatedItem;
    }

    try {
      await _save();
    } catch (_) {
      _records.insert(recordIndex, removedRecord);
      for (final entry in previousInventory.entries) {
        _inventory[entry.key] = entry.value;
      }
      rethrow;
    }
    for (final updatedItem in inventoryUpdates) {
      await PostgresSyncService.instance.upsertInventoryItem(updatedItem);
    }
    await PostgresSyncService.instance.deletePrintRecord(record.id);
    return 1;
  }

  Future<List<InventoryItem>> inventory({bool includeRetired = false}) async {
    await _ensureReady();
    return includeRetired
        ? [..._inventory]
        : _inventory.where((item) => !item.isRetired).toList();
  }

  Future<List<ExternalMaterial>> externalMaterials() async {
    await _ensureReady();
    return [..._externalMaterials]
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
  }

  Future<void> insertExternalMaterial(ExternalMaterial item) async {
    await _ensureReady();
    _externalMaterials.add(item);
    try {
      await _save();
    } catch (_) {
      _externalMaterials.removeWhere((current) => current.id == item.id);
      rethrow;
    }
    await PostgresSyncService.instance.upsertExternalMaterial(item);
  }

  Future<void> keepExternalMaterialOutside(String id) async {
    await _ensureReady();
    final index = _externalMaterials.indexWhere((item) => item.id == id);
    if (index < 0) throw StateError('El material externo ya no existe.');

    final previous = _externalMaterials[index];
    final updated =
        previous.copyWith(status: ExternalMaterialStatus.keptOutside);
    _externalMaterials[index] = updated;
    try {
      await _save();
    } catch (_) {
      _externalMaterials[index] = previous;
      rethrow;
    }
    await PostgresSyncService.instance.upsertExternalMaterial(updated);
  }

  Future<void> deleteExternalMaterial(String id) async {
    await _ensureReady();
    final index = _externalMaterials.indexWhere((item) => item.id == id);
    if (index < 0) throw StateError('El material externo ya no existe.');

    final removed = _externalMaterials.removeAt(index);
    try {
      await _save();
    } catch (_) {
      _externalMaterials.insert(index, removed);
      rethrow;
    }
    await PostgresSyncService.instance.deleteExternalMaterial(id);
  }

  Future<void> moveExternalMaterialToInventory(
    ExternalMaterial external,
    InventoryItem inventoryItem,
  ) async {
    await _ensureReady();
    final externalIndex =
        _externalMaterials.indexWhere((item) => item.id == external.id);
    if (externalIndex < 0) {
      throw StateError('El material externo ya no existe.');
    }

    final removed = _externalMaterials.removeAt(externalIndex);
    _inventory.add(inventoryItem);
    final addedMaterial =
        !_materials.any((item) => item.nombre == inventoryItem.material);
    final addedColor =
        !_colors.any((item) => item.nombre == inventoryItem.color);
    if (addedMaterial) {
      _materials.add(MaterialCatalogItem(inventoryItem.material));
    }
    if (addedColor) {
      _colors
          .add(ColorCatalogItem(inventoryItem.color, inventoryItem.colorHex));
    }

    try {
      await _save();
    } catch (_) {
      _externalMaterials.insert(externalIndex, removed);
      _inventory.removeWhere((item) => item.id == inventoryItem.id);
      if (addedMaterial) {
        _materials.removeWhere((item) => item.nombre == inventoryItem.material);
      }
      if (addedColor) {
        _colors.removeWhere((item) => item.nombre == inventoryItem.color);
      }
      rethrow;
    }
    await PostgresSyncService.instance.deleteExternalMaterial(external.id);
    await PostgresSyncService.instance.upsertInventoryItem(inventoryItem);
  }

  Future<void> insertItem(InventoryItem item) async {
    await _ensureReady();
    _inventory.removeWhere((current) => current.id == item.id);
    _inventory.add(item);
    await _save();
    await PostgresSyncService.instance.upsertInventoryItem(item);
  }

  Future<void> updateItem(InventoryItem item) => insertItem(item);

  Future<void> retireExternalItem(String id) async {
    await _ensureReady();
    final index = _inventory.indexWhere((item) => item.id == id);
    if (index < 0) throw StateError('El carrete externo ya no existe.');

    final previous = _inventory[index];
    if (!previous.isExternal) {
      throw StateError(
          'Solo se pueden retirar carretes marcados como externos.');
    }
    if (previous.isRetired) return;

    final retired = previous.copyWith(isRetired: true);
    _inventory[index] = retired;
    try {
      await _save();
    } catch (_) {
      _inventory[index] = previous;
      rethrow;
    }
    await PostgresSyncService.instance.upsertInventoryItem(retired);
  }

  Future<void> deleteItem(InventoryItem item) async {
    await _ensureReady();
    _inventory.removeWhere((current) => current.id == item.id);
    await _save();
    await PostgresSyncService.instance.deleteInventoryItem(item);
  }

  Future<List<MaterialCatalogItem>> materialCatalog() async {
    await _ensureReady();
    return [..._materials];
  }

  Future<List<ColorCatalogItem>> colorCatalog() async {
    await _ensureReady();
    return [..._colors];
  }

  Future<void> insertMaterial(MaterialCatalogItem item) async {
    await _ensureReady();
    if (!_materials.any((current) => current.nombre == item.nombre)) {
      _materials.add(item);
      await _save();
      await PostgresSyncService.instance.upsertMaterialCatalog(item.nombre);
    }
  }

  Future<void> insertColor(ColorCatalogItem item) async {
    await _ensureReady();
    if (!_colors.any((current) => current.nombre == item.nombre)) {
      _colors.add(item);
      await _save();
      await PostgresSyncService.instance
          .upsertColorCatalog(item.nombre, item.hex);
    }
  }

  Future<void> ensureDefaultCatalog({
    required List<MaterialCatalogItem> materials,
    required List<ColorCatalogItem> colors,
  }) async {
    await _ensureReady();
    var changed = false;
    for (final item in materials) {
      if (_materials.any((current) => current.nombre == item.nombre)) continue;
      _materials.add(item);
      changed = true;
    }
    for (final item in colors) {
      if (_colors.any((current) => current.nombre == item.nombre)) continue;
      _colors.add(item);
      changed = true;
    }
    if (changed) await _save();
  }
}

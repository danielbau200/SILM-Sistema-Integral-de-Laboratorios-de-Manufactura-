import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:postgres/postgres.dart';

import 'models.dart';
import 'templates/template_models.dart';

/// DTO representing a material order batch/line for PostgreSQL synchronization.
class MaterialOrderSyncEntry {
  final String id;
  final String batchId;
  final DateTime createdAt;
  final String link;
  final String material;
  final String color;
  final String urgency;
  final String urgencyType;
  final String urgencyDetails;
  final double? spoolGrams;
  final double cost;
  final bool isConsumableOnly;
  final List<
      ({
        String name,
        String quantity,
        String urgency,
        String urgencyDetails,
        double cost
      })> consumableRequests;

  const MaterialOrderSyncEntry({
    required this.id,
    required this.batchId,
    required this.createdAt,
    required this.link,
    required this.material,
    required this.color,
    required this.urgency,
    required this.urgencyType,
    required this.urgencyDetails,
    required this.spoolGrams,
    required this.cost,
    required this.isConsumableOnly,
    required this.consumableRequests,
  });
}

/// Parameterized PostgreSQL synchronization service for `silm_db`.
///
/// Ensures every data entry in SILM (impressions, spools, consumables, external
/// materials, catalogs, material orders, and institutional config) is persisted
/// into PostgreSQL in addition to local cache.
class PostgresSyncService {
  PostgresSyncService._internal();

  static final PostgresSyncService instance = PostgresSyncService._internal();

  Connection? _connection;
  Future<Connection?>? _connecting;
  bool _schemaReady = false;
  bool _allowInTests = false;

  @visibleForTesting
  void setAllowInTests(bool value) {
    _allowInTests = value;
  }

  bool get _shouldSkipDb {
    if (_allowInTests) return false;
    return Platform.environment.containsKey('FLUTTER_TEST');
  }

  String get _host => Platform.environment['SILM_DB_HOST'] ?? '127.0.0.1';
  int get _port =>
      int.tryParse(Platform.environment['SILM_DB_PORT'] ?? '') ?? 5432;
  String get _database => Platform.environment['SILM_DB_NAME'] ?? 'silm_db';
  String get _username => Platform.environment['SILM_DB_USER'] ?? 'postgres';
  String get _password =>
      Platform.environment['SILM_DB_PASSWORD'] ?? 'postgres';

  Future<Connection?> _getConnection() async {
    if (_shouldSkipDb) return null;
    if (_connection != null && _connection!.isOpen) {
      return _connection;
    }
    if (_connecting != null) {
      return _connecting;
    }
    _connecting = _openAndPrepare();
    try {
      return await _connecting;
    } finally {
      _connecting = null;
    }
  }

  Future<Connection?> _openAndPrepare() async {
    try {
      final conn = await Connection.open(
        Endpoint(
          host: _host,
          port: _port,
          database: _database,
          username: _username,
          password: _password,
        ),
        settings: const ConnectionSettings(
          sslMode: SslMode.disable,
          connectTimeout: Duration(seconds: 3),
          queryTimeout: Duration(seconds: 8),
        ),
      );
      _connection = conn;
      if (!_schemaReady) {
        await _ensureSchemaExtensions(conn);
        _schemaReady = true;
      }
      return conn;
    } catch (e) {
      debugPrint('PostgresSyncService: connection unavailable ($e)');
      return null;
    }
  }

  Future<void> _ensureSchemaExtensions(Connection conn) async {
    await conn.execute('''
      CREATE TABLE IF NOT EXISTS materiales_externos (
        id VARCHAR(80) PRIMARY KEY,
        material VARCHAR(80) NOT NULL,
        color VARCHAR(80) NOT NULL,
        marca VARCHAR(80) NOT NULL DEFAULT 'Genérica',
        acabado VARCHAR(80) NOT NULL DEFAULT 'Estándar',
        diametro_mm NUMERIC(4,2) NOT NULL DEFAULT 1.75,
        stock_inicial_g NUMERIC(10,2) NOT NULL DEFAULT 1000.00,
        stock_actual_g NUMERIC(10,2) NOT NULL DEFAULT 1000.00,
        precio NUMERIC(10,2) NOT NULL DEFAULT 0.00,
        propietario VARCHAR(120) NOT NULL DEFAULT '',
        ubicacion VARCHAR(120) NOT NULL DEFAULT 'CMI · Estante externo',
        estado VARCHAR(30) NOT NULL DEFAULT 'pending',
        notas TEXT NOT NULL DEFAULT '',
        creado_el TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT CURRENT_TIMESTAMP
      )
    ''');

    await conn.execute('''
      ALTER TABLE config_institucional
      ADD COLUMN IF NOT EXISTS director_name VARCHAR(150),
      ADD COLUMN IF NOT EXISTS director_role VARCHAR(200),
      ADD COLUMN IF NOT EXISTS remitente_name VARCHAR(150),
      ADD COLUMN IF NOT EXISTS remitente_role VARCHAR(200),
      ADD COLUMN IF NOT EXISTS encargado_name VARCHAR(150),
      ADD COLUMN IF NOT EXISTS encargado_role VARCHAR(200),
      ADD COLUMN IF NOT EXISTS department VARCHAR(200),
      ADD COLUMN IF NOT EXISTS lema VARCHAR(220),
      ADD COLUMN IF NOT EXISTS ccp1 VARCHAR(160),
      ADD COLUMN IF NOT EXISTS ccp2 VARCHAR(160),
      ADD COLUMN IF NOT EXISTS order_default_asunto VARCHAR(220),
      ADD COLUMN IF NOT EXISTS excel_lab_name VARCHAR(180),
      ADD COLUMN IF NOT EXISTS excel_sheet_title VARCHAR(120)
    ''');

    await conn.execute('''
      ALTER TABLE pedidos_materiales
      ADD COLUMN IF NOT EXISTS batch_id VARCHAR(60)
    ''');
  }

  @visibleForTesting
  Future<void> close() async {
    if (_connection != null && _connection!.isOpen) {
      await _connection!.close();
    }
    _connection = null;
    _schemaReady = false;
  }

  /// Generates a deterministic valid UUID from any SILM string ID so
  /// PostgreSQL `uuid` primary keys stay stable across updates and deletes.
  static String toStableUuid(String rawId) {
    final trimmed = rawId.trim();
    final uuidRegex = RegExp(
      r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$',
    );
    if (uuidRegex.hasMatch(trimmed)) {
      return trimmed.toLowerCase();
    }
    // Pure-Dart deterministic 128-bit FNV-1a derived bytes
    final bytes = utf8.encode('silm:$trimmed');
    int h1 = 0x811c9dc5;
    int h2 = 0x9e3779b9;
    int h3 = 0x85ebca6b;
    int h4 = 0xc2b2ae35;
    for (final b in bytes) {
      h1 = ((h1 ^ b) * 0x01000193) & 0xffffffff;
      h2 = ((h2 ^ (b + 17)) * 0x01000193) & 0xffffffff;
      h3 = ((h3 ^ (b + 53)) * 0x01000193) & 0xffffffff;
      h4 = ((h4 ^ (b + 97)) * 0x01000193) & 0xffffffff;
    }
    final out = <int>[
      (h1 >> 24) & 0xff,
      (h1 >> 16) & 0xff,
      (h1 >> 8) & 0xff,
      h1 & 0xff,
      (h2 >> 24) & 0xff,
      (h2 >> 16) & 0xff,
      ((h2 >> 8) & 0x0f) | 0x50,
      h2 & 0xff,
      ((h3 >> 24) & 0x3f) | 0x80,
      (h3 >> 16) & 0xff,
      (h3 >> 8) & 0xff,
      h3 & 0xff,
      (h4 >> 24) & 0xff,
      (h4 >> 16) & 0xff,
      (h4 >> 8) & 0xff,
      h4 & 0xff,
    ];
    String hex(int v) => v.toRadixString(16).padLeft(2, '0');
    return '${hex(out[0])}${hex(out[1])}${hex(out[2])}${hex(out[3])}-'
        '${hex(out[4])}${hex(out[5])}-'
        '${hex(out[6])}${hex(out[7])}-'
        '${hex(out[8])}${hex(out[9])}-'
        '${hex(out[10])}${hex(out[11])}${hex(out[12])}${hex(out[13])}${hex(out[14])}${hex(out[15])}';
  }

  // ---------------------------------------------------------------------------
  // CATALOG HELPERS
  // ---------------------------------------------------------------------------
  Future<void> upsertMaterialCatalog(String name) async {
    final cleaned = name.trim();
    if (cleaned.isEmpty) return;
    final conn = await _getConnection();
    if (conn == null) return;
    try {
      await _resolveOrCreateMaterialId(conn, cleaned);
    } catch (e) {
      debugPrint('PostgresSyncService.upsertMaterialCatalog error: $e');
    }
  }

  Future<void> upsertColorCatalog(String name, String hex) async {
    final cleaned = name.trim();
    if (cleaned.isEmpty) return;
    final conn = await _getConnection();
    if (conn == null) return;
    try {
      await _resolveOrCreateColorId(conn, cleaned, hex: hex);
    } catch (e) {
      debugPrint('PostgresSyncService.upsertColorCatalog error: $e');
    }
  }

  Future<int> _resolveOrCreateMaterialId(Session session, String name) async {
    final cleaned = name.trim().isEmpty ? 'PLA' : name.trim();
    final existing = await session.execute(
      Sql.named(
          'SELECT id FROM tipos_material WHERE LOWER(nombre_tecnico) = LOWER(@name) LIMIT 1'),
      parameters: {'name': cleaned},
    );
    if (existing.isNotEmpty) return existing.first[0] as int;
    final inserted = await session.execute(
      Sql.named('''
        INSERT INTO tipos_material (nombre_tecnico)
        VALUES (@name)
        ON CONFLICT (nombre_tecnico) DO UPDATE SET nombre_tecnico = EXCLUDED.nombre_tecnico
        RETURNING id
      '''),
      parameters: {'name': cleaned},
    );
    return inserted.first[0] as int;
  }

  Future<int> _resolveOrCreateColorId(
    Session session,
    String name, {
    String hex = '#111111',
  }) async {
    final cleaned = name.trim().isEmpty ? 'Estándar' : name.trim();
    final safeHex = hex.trim().isEmpty ? '#111111' : hex.trim();
    final existing = await session.execute(
      Sql.named(
          'SELECT id FROM colores WHERE LOWER(nombre_color) = LOWER(@name) LIMIT 1'),
      parameters: {'name': cleaned},
    );
    if (existing.isNotEmpty) return existing.first[0] as int;
    final inserted = await session.execute(
      Sql.named('''
        INSERT INTO colores (nombre_color, codigo_hex)
        VALUES (@name, @hex)
        ON CONFLICT (nombre_color) DO UPDATE SET nombre_color = EXCLUDED.nombre_color
        RETURNING id
      '''),
      parameters: {'name': cleaned, 'hex': safeHex},
    );
    return inserted.first[0] as int;
  }

  Future<int?> _resolveOrCreateBrandId(Session session, String brand) async {
    final cleaned = brand.trim();
    if (cleaned.isEmpty) return null;
    final existing = await session.execute(
      Sql.named(
          'SELECT id FROM marcas WHERE LOWER(nombre) = LOWER(@name) LIMIT 1'),
      parameters: {'name': cleaned},
    );
    if (existing.isNotEmpty) return existing.first[0] as int;
    final inserted = await session.execute(
      Sql.named('''
        INSERT INTO marcas (nombre)
        VALUES (@name)
        ON CONFLICT (nombre) DO UPDATE SET nombre = EXCLUDED.nombre
        RETURNING id
      '''),
      parameters: {'name': cleaned},
    );
    return inserted.first[0] as int;
  }

  Future<int?> _resolveOrCreateFinishId(Session session, String finish) async {
    final cleaned = finish.trim();
    if (cleaned.isEmpty) return null;
    final existing = await session.execute(
      Sql.named(
          'SELECT id FROM acabados WHERE LOWER(nombre) = LOWER(@name) LIMIT 1'),
      parameters: {'name': cleaned},
    );
    if (existing.isNotEmpty) return existing.first[0] as int;
    final inserted = await session.execute(
      Sql.named('''
        INSERT INTO acabados (nombre)
        VALUES (@name)
        ON CONFLICT (nombre) DO UPDATE SET nombre = EXCLUDED.nombre
        RETURNING id
      '''),
      parameters: {'name': cleaned},
    );
    return inserted.first[0] as int;
  }

  Future<int?> _resolveOrCreatePrinterId(Session session, String? model) async {
    final cleaned = (model ?? '').trim();
    if (cleaned.isEmpty) return null;
    final existing = await session.execute(
      Sql.named('''
        SELECT id FROM impresoras
        WHERE LOWER(nombre_identificador) = LOWER(@name)
           OR LOWER(modelo) = LOWER(@name)
        LIMIT 1
      '''),
      parameters: {'name': cleaned},
    );
    if (existing.isNotEmpty) return existing.first[0] as int;
    final inserted = await session.execute(
      Sql.named('''
        INSERT INTO impresoras (nombre_identificador, marca, modelo)
        VALUES (@name, @marca, @modelo)
        ON CONFLICT (nombre_identificador) DO UPDATE SET modelo = EXCLUDED.modelo
        RETURNING id
      '''),
      parameters: {
        'name': cleaned,
        'marca': cleaned.split(' ').first,
        'modelo': cleaned,
      },
    );
    return inserted.first[0] as int;
  }

  Future<int?> _resolveOrCreateProjectId(
    Session session,
    PrintRecord record,
  ) async {
    final reqName = (record.requesterName ?? '').trim();
    final projName = (record.projectName ?? record.pieceType).trim();
    if (reqName.isEmpty && projName.isEmpty) return null;

    final code =
        'PRJ-${toStableUuid('${record.requesterType ?? ''}|$reqName|$projName').substring(0, 8).toUpperCase()}';
    final solTipo = switch (record.requesterType) {
      'Docente' => 'Docente',
      'Posgrado' => 'Posgrado',
      'Externo' => 'Externo',
      'Estudiante' => 'Estudiante',
      _ => 'Otro',
    };

    final inserted = await session.execute(
      Sql.named('''
        INSERT INTO proyectos_solicitantes (
          codigo_proyecto, nombre_proyecto, solicitante_nombre, solicitante_tipo
        )
        VALUES (@code, @proj, @sol, @tipo::tipo_solicitante_enum)
        ON CONFLICT (codigo_proyecto) DO UPDATE SET
          nombre_proyecto = EXCLUDED.nombre_proyecto,
          solicitante_nombre = EXCLUDED.solicitante_nombre
        RETURNING id
      '''),
      parameters: {
        'code': code,
        'proj': projName.isEmpty ? 'Proyecto Laboratorio 3D' : projName,
        'sol': reqName.isEmpty ? 'Usuario Laboratorio' : reqName,
        'tipo': solTipo,
      },
    );
    return inserted.first[0] as int;
  }

  // ---------------------------------------------------------------------------
  // INVENTORY (SPOOLS & CONSUMABLES)
  // ---------------------------------------------------------------------------
  Future<void> upsertInventoryItem(InventoryItem item) async {
    if (item.id.startsWith('demo-')) return;
    final conn = await _getConnection();
    if (conn == null) return;

    try {
      final uuid = toStableUuid(item.id);
      if (item.isConsumable) {
        final category = _mapConsumableCategory(item.finish, item.color);
        await conn.execute(
          Sql.named('''
            INSERT INTO consumibles_catalogo (
              id, nombre, categoria, unidad_medida, stock_actual,
              costo_referencia, ubicacion_almacen, esta_activo
            )
            VALUES (
              @id::uuid, @nombre, @cat::categoria_consumible_enum, @unidad,
              @stock, @costo, @ubic, TRUE
            )
            ON CONFLICT (id) DO UPDATE SET
              nombre = EXCLUDED.nombre,
              categoria = EXCLUDED.categoria,
              unidad_medida = EXCLUDED.unidad_medida,
              stock_actual = EXCLUDED.stock_actual,
              costo_referencia = EXCLUDED.costo_referencia,
              ubicacion_almacen = EXCLUDED.ubicacion_almacen
          '''),
          parameters: {
            'id': uuid,
            'nombre':
                item.color.trim().isEmpty ? 'Consumible' : item.color.trim(),
            'cat': category,
            'unidad': item.stockUnit.trim().isEmpty
                ? 'piezas'
                : item.stockUnit.trim(),
            'stock': item.stockActual < 0 ? 0.0 : item.stockActual,
            'costo': item.price,
            'ubic': item.effectiveLocation,
          },
        );
        return;
      }

      final matId = await _resolveOrCreateMaterialId(conn, item.material);
      final colId =
          await _resolveOrCreateColorId(conn, item.color, hex: item.colorHex);
      final brandId = await _resolveOrCreateBrandId(conn, item.brand);
      final finishId = await _resolveOrCreateFinishId(conn, item.finish);

      final estado = _mapSpoolStatus(item);
      await conn.execute(
        Sql.named('''
          INSERT INTO bobinas_inventario (
            id, codigo_barras_qr, id_tipo_material, id_color, id_marca,
            id_acabado, diametro_mm, peso_inicial_g, stock_actual_g,
            tara_carrete_g, costo_bobina, ubicacion_almacen,
            temperatura_boquilla, temperatura_cama, estado_bobina,
            en_uso, notas
          )
          VALUES (
            @id::uuid, @qr, @mat, @col, @brand,
            @finish, @diam, @pesoIni, @stockAct,
            @tara, @costo, @ubic,
            @nozzle, @bed, @estado::estado_bobina_enum,
            @enUso, @notas
          )
          ON CONFLICT (id) DO UPDATE SET
            id_tipo_material = EXCLUDED.id_tipo_material,
            id_color = EXCLUDED.id_color,
            id_marca = EXCLUDED.id_marca,
            id_acabado = EXCLUDED.id_acabado,
            diametro_mm = EXCLUDED.diametro_mm,
            peso_inicial_g = EXCLUDED.peso_inicial_g,
            stock_actual_g = EXCLUDED.stock_actual_g,
            tara_carrete_g = EXCLUDED.tara_carrete_g,
            costo_bobina = EXCLUDED.costo_bobina,
            ubicacion_almacen = EXCLUDED.ubicacion_almacen,
            temperatura_boquilla = EXCLUDED.temperatura_boquilla,
            temperatura_cama = EXCLUDED.temperatura_cama,
            estado_bobina = EXCLUDED.estado_bobina,
            en_uso = EXCLUDED.en_uso,
            notas = EXCLUDED.notas
        '''),
        parameters: {
          'id': uuid,
          'qr': 'SILM-${uuid.substring(0, 8).toUpperCase()}',
          'mat': matId,
          'col': colId,
          'brand': brandId,
          'finish': finishId,
          'diam': item.diameter,
          'pesoIni': item.stockInicial,
          'stockAct': item.stockActual < 0 ? 0.0 : item.stockActual,
          'tara': item.tareWeight,
          'costo': item.price,
          'ubic': item.effectiveLocation,
          'nozzle': item.tempNozzle,
          'bed': item.tempBed,
          'estado': estado,
          'enUso': item.enUso,
          'notas': item.notes,
        },
      );
    } catch (e) {
      debugPrint('PostgresSyncService.upsertInventoryItem error: $e');
    }
  }

  Future<void> deleteInventoryItem(InventoryItem item) async {
    if (item.id.startsWith('demo-')) return;
    final conn = await _getConnection();
    if (conn == null) return;
    try {
      final uuid = toStableUuid(item.id);
      if (item.isConsumable) {
        await conn.execute(
          Sql.named(
              'UPDATE items_pedido_consumible SET id_consumible = NULL WHERE id_consumible = @id::uuid'),
          parameters: {'id': uuid},
        );
        await conn.execute(
          Sql.named('DELETE FROM consumibles_catalogo WHERE id = @id::uuid'),
          parameters: {'id': uuid},
        );
      } else {
        await conn.execute(
          Sql.named(
              'UPDATE detalle_material_impresion SET id_bobina = NULL WHERE id_bobina = @id::uuid'),
          parameters: {'id': uuid},
        );
        await conn.execute(
          Sql.named('DELETE FROM bobinas_inventario WHERE id = @id::uuid'),
          parameters: {'id': uuid},
        );
      }
    } catch (e) {
      debugPrint('PostgresSyncService.deleteInventoryItem error: $e');
    }
  }

  String _mapConsumableCategory(String finish, String name) {
    final text = '$finish $name'.toLowerCase();
    if (text.contains('alcohol') ||
        text.contains('acetona') ||
        text.contains('limp') ||
        text.contains('adhesivo')) {
      return 'Limpieza_Quimico';
    }
    if (text.contains('lubri') ||
        text.contains('grasa') ||
        text.contains('aceite')) {
      return 'Lubricante';
    }
    if (text.contains('llave') ||
        text.contains('pinza') ||
        text.contains('cuchilla') ||
        text.contains('espátula') ||
        text.contains('espatula')) {
      return 'Herramienta';
    }
    return 'Refaccion_Mecanica';
  }

  String _mapSpoolStatus(InventoryItem item) {
    if (item.stockActual <= 0) return 'agotado';
    if (item.stockActual <= 100) return 'bajo_stock';
    if (item.enUso) return 'en_uso';
    return 'sellado';
  }

  // ---------------------------------------------------------------------------
  // EXTERNAL MATERIALS
  // ---------------------------------------------------------------------------
  Future<void> upsertExternalMaterial(ExternalMaterial item) async {
    if (item.id.startsWith('demo-')) return;
    final conn = await _getConnection();
    if (conn == null) return;
    try {
      await conn.execute(
        Sql.named('''
          INSERT INTO materiales_externos (
            id, material, color, marca, acabado, diametro_mm,
            stock_inicial_g, stock_actual_g, precio, propietario,
            ubicacion, estado, notas
          )
          VALUES (
            @id, @mat, @col, @marca, @acabado, @diam,
            @stockIni, @stockAct, @precio, @prop,
            @ubic, @estado, @notas
          )
          ON CONFLICT (id) DO UPDATE SET
            material = EXCLUDED.material,
            color = EXCLUDED.color,
            marca = EXCLUDED.marca,
            acabado = EXCLUDED.acabado,
            diametro_mm = EXCLUDED.diametro_mm,
            stock_inicial_g = EXCLUDED.stock_inicial_g,
            stock_actual_g = EXCLUDED.stock_actual_g,
            precio = EXCLUDED.precio,
            propietario = EXCLUDED.propietario,
            ubicacion = EXCLUDED.ubicacion,
            estado = EXCLUDED.estado,
            notas = EXCLUDED.notas
        '''),
        parameters: {
          'id': item.id,
          'mat': item.material,
          'col': item.color,
          'marca': item.brand,
          'acabado': item.finish,
          'diam': item.diameter,
          'stockIni': item.initialGrams,
          'stockAct': item.grams,
          'precio': item.price,
          'prop': item.source ?? '',
          'ubic': 'CMI · Estante externo',
          'estado': item.status.name,
          'notas': item.notes ?? '',
        },
      );
    } catch (e) {
      debugPrint('PostgresSyncService.upsertExternalMaterial error: $e');
    }
  }

  Future<void> deleteExternalMaterial(String id) async {
    if (id.startsWith('demo-')) return;
    final conn = await _getConnection();
    if (conn == null) return;
    try {
      await conn.execute(
        Sql.named('DELETE FROM materiales_externos WHERE id = @id'),
        parameters: {'id': id},
      );
    } catch (e) {
      debugPrint('PostgresSyncService.deleteExternalMaterial error: $e');
    }
  }

  // ---------------------------------------------------------------------------
  // PRINT RECORDS
  // ---------------------------------------------------------------------------
  Future<void> upsertPrintRecord(PrintRecord record) async {
    if (record.projectName?.startsWith('DEMO: ') == true) return;
    final conn = await _getConnection();
    if (conn == null) return;

    try {
      await conn.runTx((tx) async {
        final projectId = await _resolveOrCreateProjectId(tx, record);
        final printerId =
            await _resolveOrCreatePrinterId(tx, record.printerName);
        final folio = 'SILM-${record.id}';
        final categoria = _mapCategoriaPieza(record.figureCategory);
        final totalMinutes = _parsePrintMinutes(record.printTime);
        final fecha = DateTime.fromMillisecondsSinceEpoch(record.date).toUtc();

        final orderRes = await tx.execute(
          Sql.named('''
            INSERT INTO ordenes_impresion (
              folio_orden, id_proyecto, id_impresora, nombre_pieza,
              categoria_pieza, cantidad_piezas, tiempo_impresion_texto,
              minutos_totales, numero_impresoras_usadas,
              tiene_combinacion_material, fecha_impresion, notas
            )
            VALUES (
              @folio, @proj, @printer, @pieza,
              @cat::categoria_pieza_enum, @cant, @tiempo,
              @mins, @numPrinters,
              @combo, @fecha, @notas
            )
            ON CONFLICT (folio_orden) DO UPDATE SET
              id_proyecto = EXCLUDED.id_proyecto,
              id_impresora = EXCLUDED.id_impresora,
              nombre_pieza = EXCLUDED.nombre_pieza,
              categoria_pieza = EXCLUDED.categoria_pieza,
              cantidad_piezas = EXCLUDED.cantidad_piezas,
              tiempo_impresion_texto = EXCLUDED.tiempo_impresion_texto,
              minutos_totales = EXCLUDED.minutos_totales,
              numero_impresoras_usadas = EXCLUDED.numero_impresoras_usadas,
              tiene_combinacion_material = EXCLUDED.tiene_combinacion_material,
              fecha_impresion = EXCLUDED.fecha_impresion,
              notas = EXCLUDED.notas
            RETURNING id
          '''),
          parameters: {
            'folio': folio,
            'proj': projectId,
            'printer': printerId,
            'pieza': record.pieceType,
            'cat': categoria,
            'cant': record.cantidad < 1 ? 1 : record.cantidad,
            'tiempo': record.printTime,
            'mins': totalMinutes,
            'numPrinters': record.printerCount < 1 ? 1 : record.printerCount,
            'combo': record.hasMaterialCombination || record.materials.length > 1,
            'fecha': fecha,
            'notas': record.notes,
          },
        );

        final ordenId = orderRes.first[0] as int;

        // Replace material detail lines cleanly; se_desconto_inventario = FALSE
        // because AppDatabase already updated bobinas_inventario directly.
        await tx.execute(
          Sql.named(
              'DELETE FROM detalle_material_impresion WHERE id_orden_impresion = @oid'),
          parameters: {'oid': ordenId},
        );

        for (final mat in record.materials) {
          if (mat.grams <= 0) continue;
          String? bobinaUuid;
          if (mat.spoolId != null && mat.spoolId!.isNotEmpty) {
            final candidate = toStableUuid(mat.spoolId!);
            final exists = await tx.execute(
              Sql.named(
                  'SELECT 1 FROM bobinas_inventario WHERE id = @id::uuid LIMIT 1'),
              parameters: {'id': candidate},
            );
            if (exists.isNotEmpty) {
              bobinaUuid = candidate;
            }
          }
          final totalGrams = mat.grams * (record.cantidad < 1 ? 1 : record.cantidad);
          await tx.execute(
            Sql.named('''
              INSERT INTO detalle_material_impresion (
                id_orden_impresion, id_bobina, gramos_unitarios,
                gramos_totales_lote, costo_linea, se_desconto_inventario
              )
              VALUES (
                @oid, @bid::uuid, @gUnit, @gTotal, @costo, FALSE
              )
            '''),
            parameters: {
              'oid': ordenId,
              'bid': bobinaUuid,
              'gUnit': mat.grams,
              'gTotal': totalGrams > 0 ? totalGrams : mat.grams,
              'costo': 0.0,
            },
          );
        }
      });
    } catch (e) {
      debugPrint('PostgresSyncService.upsertPrintRecord error: $e');
    }
  }

  Future<void> deletePrintRecord(int id) async {
    final conn = await _getConnection();
    if (conn == null) return;
    try {
      await conn.execute(
        Sql.named('DELETE FROM ordenes_impresion WHERE folio_orden = @folio'),
        parameters: {'folio': 'SILM-$id'},
      );
    } catch (e) {
      debugPrint('PostgresSyncService.deletePrintRecord error: $e');
    }
  }

  int _parsePrintMinutes(String? printTime) {
    if (printTime == null || printTime.trim().isEmpty) return 0;
    final hMatch = RegExp(r'(\d+)\s*h').firstMatch(printTime);
    final mMatch = RegExp(r'(\d+)\s*m').firstMatch(printTime);
    final h = int.tryParse(hMatch?.group(1) ?? '') ?? 0;
    final m = int.tryParse(mMatch?.group(1) ?? '') ?? 0;
    return h * 60 + m;
  }

  String _mapCategoriaPieza(String category) {
    final lower = category.toLowerCase();
    if (lower.contains('funcional')) return 'Pieza Funcional';
    if (lower.contains('miniatura')) return 'Miniatura';
    if (lower.contains('molde')) return 'Molde';
    if (lower.contains('soporte')) return 'Soporte';
    if (lower.contains('prototipo')) return 'Prototipo';
    return 'Otro';
  }

  // ---------------------------------------------------------------------------
  // MATERIAL ORDERS
  // ---------------------------------------------------------------------------
  Future<void> syncMaterialOrders(List<MaterialOrderSyncEntry> orders) async {
    final conn = await _getConnection();
    if (conn == null) return;

    try {
      final realOrders =
          orders.where((o) => !o.id.startsWith('demo-order-')).toList();
      final activeIds = realOrders.map((o) => o.id).toSet();

      await conn.runTx((tx) async {
        final existingRows = await tx.execute(
          Sql.named('SELECT id FROM pedidos_materiales'),
        );
        for (final row in existingRows) {
          final existingId = row[0] as String;
          if (!activeIds.contains(existingId)) {
            await tx.execute(
              Sql.named('DELETE FROM pedidos_materiales WHERE id = @id'),
              parameters: {'id': existingId},
            );
          }
        }

        for (final order in realOrders) {
          final urgencyEnum = _mapUrgencyEnum(order.urgency);
          final totalConsumables =
              order.consumableRequests.fold<double>(0.0, (s, c) => s + c.cost);
          final totalOrderCost =
              (order.isConsumableOnly ? 0.0 : order.cost) + totalConsumables;

          await tx.execute(
            Sql.named('''
              INSERT INTO pedidos_materiales (
                id, batch_id, enlace_pagina_web, estado_urgencia,
                tipo_urgencia, detalle_urgencia, es_solo_consumibles,
                costo_total_pedido, fecha_pedido
              )
              VALUES (
                @id, @lote, @link, @urg::nivel_urgencia_enum,
                @urgType, @urgDet, @soloCons,
                @total, @fecha
              )
              ON CONFLICT (id) DO UPDATE SET
                batch_id = EXCLUDED.batch_id,
                enlace_pagina_web = EXCLUDED.enlace_pagina_web,
                estado_urgencia = EXCLUDED.estado_urgencia,
                tipo_urgencia = EXCLUDED.tipo_urgencia,
                detalle_urgencia = EXCLUDED.detalle_urgencia,
                es_solo_consumibles = EXCLUDED.es_solo_consumibles,
                costo_total_pedido = EXCLUDED.costo_total_pedido,
                fecha_pedido = EXCLUDED.fecha_pedido
            '''),
            parameters: {
              'id': order.id,
              'lote': order.batchId,
              'link': order.link,
              'urg': urgencyEnum,
              'urgType': order.urgencyType,
              'urgDet': order.urgencyDetails,
              'soloCons': order.isConsumableOnly,
              'total': totalOrderCost,
              'fecha': order.createdAt.toUtc(),
            },
          );

          await tx.execute(
            Sql.named('DELETE FROM items_pedido_filamento WHERE id_pedido = @id'),
            parameters: {'id': order.id},
          );
          await tx.execute(
            Sql.named('DELETE FROM items_pedido_consumible WHERE id_pedido = @id'),
            parameters: {'id': order.id},
          );

          if (!order.isConsumableOnly && order.material.trim().isNotEmpty) {
            final matId = await _resolveOrCreateMaterialId(tx, order.material);
            await tx.execute(
              Sql.named('''
                INSERT INTO items_pedido_filamento (
                  id_pedido, id_tipo_material, color_nombre,
                  peso_carrete_g, costo_unitario
                )
                VALUES (@pid, @mid, @color, @peso, @costo)
              '''),
              parameters: {
                'pid': order.id,
                'mid': matId,
                'color': order.color.trim().isEmpty
                    ? 'Estándar'
                    : order.color.trim(),
                'peso': order.spoolGrams ?? 1000.0,
                'costo': order.cost,
              },
            );
          }

          for (final req in order.consumableRequests) {
            await tx.execute(
              Sql.named('''
                INSERT INTO items_pedido_consumible (
                  id_pedido, nombre_insumo, cantidad_texto,
                  costo_unitario, estado_urgencia
                )
                VALUES (@pid, @nombre, @cant, @costo, @urg::nivel_urgencia_enum)
              '''),
              parameters: {
                'pid': order.id,
                'nombre': req.name,
                'cant': req.quantity.trim().isEmpty
                    ? '1 unidad'
                    : req.quantity.trim(),
                'costo': req.cost,
                'urg': _mapUrgencyEnum(req.urgency),
              },
            );
          }
        }
      });
    } catch (e) {
      debugPrint('PostgresSyncService.syncMaterialOrders error: $e');
    }
  }

  String _mapUrgencyEnum(String urgency) {
    final lower = urgency.toLowerCase();
    if (lower.contains('alta') || lower.contains('rojo')) return 'Rojo';
    if (lower.contains('media') || lower.contains('amarillo')) {
      return 'Amarillo';
    }
    return 'Verde';
  }

  // ---------------------------------------------------------------------------
  // INSTITUTIONAL CONFIGURATION
  // ---------------------------------------------------------------------------
  Future<void> saveInstitutionalConfig(
    InstitutionalConfig config, {
    String? orderDefaultAsunto,
    String? excelLabName,
    String? excelSheetTitle,
  }) async {
    final conn = await _getConnection();
    if (conn == null) return;
    try {
      final existing = await conn.execute(
        Sql.named('SELECT id FROM config_institucional ORDER BY id LIMIT 1'),
      );
      if (existing.isEmpty) {
        await conn.execute(
          Sql.named('''
            INSERT INTO config_institucional (
              nombre_laboratorio, director_name, director_role,
              remitente_name, remitente_role, encargado_name,
              encargado_role, department, lema, ccp1, ccp2,
              order_default_asunto, excel_lab_name, excel_sheet_title,
              actualizado_el
            )
            VALUES (
              @lab, @dir, @dirRole, @rem, @remRole, @enc, @encRole,
              @dept, @lema, @ccp1, @ccp2, @asunto, @excelLab, @excelSheet,
              CURRENT_TIMESTAMP
            )
          '''),
          parameters: {
            'lab': excelLabName ?? 'Laboratorio de Manufactura Avanzada SILM',
            'dir': config.directorName,
            'dirRole': config.directorRole,
            'rem': config.remitenteName,
            'remRole': config.remitenteRole,
            'enc': config.encargadoName,
            'encRole': config.encargadoRole,
            'dept': config.department,
            'lema': config.lema,
            'ccp1': config.ccp1,
            'ccp2': config.ccp2,
            'asunto': orderDefaultAsunto ?? TemplateConstants.defaultOrderAsunto,
            'excelLab': excelLabName ?? TemplateConstants.defaultExcelLabName,
            'excelSheet':
                excelSheetTitle ?? TemplateConstants.defaultExcelSheetTitle,
          },
        );
      } else {
        final id = existing.first[0] as int;
        await conn.execute(
          Sql.named('''
            UPDATE config_institucional SET
              director_name = @dir,
              director_role = @dirRole,
              remitente_name = @rem,
              remitente_role = @remRole,
              encargado_name = @enc,
              encargado_role = @encRole,
              department = @dept,
              lema = @lema,
              ccp1 = @ccp1,
              ccp2 = @ccp2,
              order_default_asunto = COALESCE(@asunto, order_default_asunto),
              excel_lab_name = COALESCE(@excelLab, excel_lab_name),
              excel_sheet_title = COALESCE(@excelSheet, excel_sheet_title),
              actualizado_el = CURRENT_TIMESTAMP
            WHERE id = @id
          '''),
          parameters: {
            'id': id,
            'dir': config.directorName,
            'dirRole': config.directorRole,
            'rem': config.remitenteName,
            'remRole': config.remitenteRole,
            'enc': config.encargadoName,
            'encRole': config.encargadoRole,
            'dept': config.department,
            'lema': config.lema,
            'ccp1': config.ccp1,
            'ccp2': config.ccp2,
            'asunto': orderDefaultAsunto,
            'excelLab': excelLabName,
            'excelSheet': excelSheetTitle,
          },
        );
      }
    } catch (e) {
      debugPrint('PostgresSyncService.saveInstitutionalConfig error: $e');
    }
  }
}

# SILM — Sistema Integral de Laboratorios de Manufactura

**SILM** es una aplicación de escritorio multiplataforma (Linux, Windows y macOS) desarrollada en Flutter con base de datos PostgreSQL para **automatizar y simplificar la operación diaria de los encargados de laboratorios de impresión 3D y manufactura** en los campus del **TecNM (Tecnológico Nacional de México)**.

En lugar de llevar bitácoras en hojas de cálculo sueltas, calcular pesos y costos a mano o revisar carrete por carrete al final del semestre, SILM centraliza todo el flujo del laboratorio en un solo sistema: desde que llega un estudiante o docente con su archivo 3D, hasta el descuento automático de filamento y la generación de reportes institucionales.

---

## Cómo ayuda SILM en el día a día del laboratorio

- **Captura automática desde el archivo del laminador (Drag & Drop)**:
  El encargado solo arrastra el archivo exportado de **Bambu Studio** (`.gcode.3mf`, `.3mf`, `.gcode`), **Flashforge 5** (`.gx`, `.3mf`, `.gcode`) o **Cura Slicer** (`.gcode`, `.ufp`) al formulario de nueva impresión. El sistema lee los metadatos en memoria sin guardar el archivo y rellena automáticamente el nombre de la pieza, cantidad, tiempo estimado, impresora, gramos por filamento (incluyendo impresiones multicolor/AMS) y el carrete compatible en inventario.
- **Descuento automático de inventario y control de bobinas**:
  Cada orden registrada descuenta automáticamente los gramos consumidos del carrete seleccionado, soporta registro de tara para pesaje en báscula, clasifica el estado del almacén (*Stock óptimo*, *Atención requerida*, *Stock crítico*) y calcula la autonomía estimada en semanas.
- **Análisis de Producción por ciclo semestral**:
  Organiza automáticamente la actividad por semestres académicos (`ENE-MAY` y `AGO-DIC`), calcula la inversión acumulada en MXN, kilogramos consumidos, piezas fabricadas, evolución mensual, distribución de carga por impresora, proyectos de mayor demanda y desglose de comunidad atendida (estudiantes, docentes e investigadores), con comparativas porcentuales frente al semestre anterior.
- **Historial Técnico y trazabilidad completa**:
  Consulta rápida de órdenes con búsqueda instantánea, filtros por semestre y material, vista en lista o tarjetas, y detalle técnico completo por orden.
- **Pedidos de material y exportación institucional**:
  Gestión de solicitudes y pedidos de filamentos y consumibles con niveles de urgencia, además de exportación directa de bitácoras e inventario a **PDF**, **Excel** y **Word** listos para entregar informes de cierre de semestre.

---

## Estructura del Repositorio

```text
├── README.md                       # Documentación principal del proyecto
├── SILM.code-workspace             # Abre el proyecto Flutter con su SDK fijado
├── silm_database_completa.sql      # Esquema completo de la base de datos PostgreSQL
├── iniciar_postgresql.sh           # Script de inicio del servicio PostgreSQL local
├── detener_postgresql.sh           # Script para detener PostgreSQL
├── estado_postgresql.sh            # Verificación de estado de PostgreSQL
└── SILM_Flutter/                   # Aplicación multiplataforma en Flutter
    ├── lib/
    │   ├── main.dart               # Entrada principal, atajos de zoom y marco de ventana
    │   ├── screens.dart            # Pantallas principales, formularios y vistas
    │   ├── production_analytics_widgets.dart # Panel Análisis de Producción
    │   ├── bambu_file_parser.dart  # Lector de metadatos 3D (Bambu, Flashforge 5, Cura)
    │   ├── pedido_materiales.dart  # Módulo de pedidos de material y consumibles
    │   ├── controllers.dart        # ViewModels y lógica de estado
    │   ├── database.dart           # Conexión y consultas PostgreSQL
    │   ├── models.dart             # Modelos de dominio
    │   ├── theme.dart              # Paleta Jet Black / Claro y componentes compartidos
    │   └── word_inventory_exporter.dart # Exportación de reportes
    ├── linux/                      # Runner Linux (ventana sin bordes y redimensionable)
    ├── windows/                    # Runner Windows
    ├── macos/                      # Runner macOS
    └── pubspec.yaml                # Dependencias del proyecto
```

---

## Requisitos y Ejecución

1. **Requisitos previos**:
   - FVM y Flutter 3.50.1, fijado en `SILM_Flutter/.fvmrc`
   - PostgreSQL 16 (o compatible) con la base cargada desde `silm_database_completa.sql`

2. **Ejecución en Windows**:
   - Abre `SILM.code-workspace` en VS Code para que se carguen la configuración
     y las tareas del proyecto Flutter.
   - Desde PowerShell, en la raíz del repositorio:
     ```powershell
     Set-Location .\SILM_Flutter
     fvm install 3.50.1
     $flutter = '.\.fvm\versions\3.50.1\bin\flutter.bat'
     & $flutter pub get
     & $flutter run --release -d windows
     ```
   - En VS Code también puedes elegir **SILM: Windows (Release)** y pulsar F5.
     La tarea llama directamente al SDK fijado; no uses el `flutter` global para
     arrancar esta app.

3. **Pruebas** (desde `SILM_Flutter`):
   ```powershell
   $flutter = '.\.fvm\versions\3.50.1\bin\flutter.bat'
   & $flutter analyze
   & $flutter test
   ```

---

## Propósito

Proyecto orientado a modernizar y reducir la carga operativa de los laboratorios de manufactura aditiva e ingeniería del TecNM, brindando control técnico, transparencia en el uso de insumos y métricas confiables para toda la comunidad académica.

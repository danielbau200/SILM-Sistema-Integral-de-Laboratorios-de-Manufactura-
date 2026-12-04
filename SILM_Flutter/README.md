# SILM — Sistema Integral de Laboratorios de Manufactura

Aplicación Flutter para administrar impresiones 3D, inventario de materiales,
catálogos técnicos, historial y reportes de un laboratorio de manufactura.

## Requisitos

- Flutter SDK 3.50.1, fijado en `.fvmrc`.
- Visual Studio 2022 con la carga de trabajo **Desarrollo para el escritorio con C++** para compilar en Windows.

## Ejecutar en Windows

Abre esta carpeta (`SILM_Flutter`) en VS Code y ejecuta:

```powershell
$flutter = '.\.fvm\versions\3.50.1\bin\flutter.bat'
& $flutter pub get
& $flutter run --release -d windows
```

Usa el SDK del proyecto; el Flutter global puede ser una versión distinta.
La configuración de CMake de Windows también bloquea compilaciones si no se
está usando Flutter 3.50.1, para evitar que una ejecución con el SDK global
reemplace silenciosamente el motor correcto.
También puedes seleccionar **SILM: Windows (Release)** en Run and Debug y
pulsar F5. La tarea de preparación asigna temporalmente `V:` a la carpeta contenedora
y compila desde `V:\SILM_Flutter` para mantener corta la ruta y evitar
un error de CMake al compilar desde la raíz de una unidad. Si `V:` apunta a
una ruta antigua que ya no existe, o al directorio anterior del proyecto, el
script la reasigna; si apunta a otra ubicación existente, detiene la ejecución
para no modificar una unidad válida.

Para depurar, abre `SILM.code-workspace` o directamente la carpeta
`SILM_Flutter` (no una carpeta padre como `proyectos`) y selecciona
**SILM: Windows (Debug, FVM 3.50.1)** en Run and Debug. Así VS Code carga
la configuración Dart del proyecto y usa su SDK FVM. También puedes ejecutar
la tarea **Ejecutar Flutter Windows (Debug FVM 3.50.1)** desde Terminal > Run Task;
esta es la tarea de compilación predeterminada (**Ctrl+Shift+B**).

## Comprobaciones

```powershell
$flutter = '.\.fvm\versions\3.50.1\bin\flutter.bat'
& $flutter analyze
& $flutter test
```

## Funciones

- Inicio de sesión de operador.
- Gestión e historial de impresiones y consumo de materiales.
- Inventario por material y color, con alertas de bajo stock, marca de filamento externo, comentarios y retiro conservando el registro.
- Catálogos técnicos y analítica de producción.
- Persistencia local y exportación de reportes.
- Al iniciar se cargan piezas, carretes y materiales externos de demostración con procedencias indicadas; la pantalla de pedidos muestra requisiciones temporales de filamento. Los datos DEMO se limpian al volver a iniciar la app o abrir pedidos; los datos reales se conservan.

Credenciales de demostración: `admin` / `admin123`.

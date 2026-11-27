import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:silm/institutional_dialog.dart';
import 'package:silm/institutional_settings.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('default Word template is bundled and readable', () async {
    final bytes = await InstitutionalSettings.instance.getWordTemplateBytes();

    expect(bytes.take(2).toList(), [0x50, 0x4B]);
  });

  testWidgets(
      'institutional settings show a generic Word preview and remain editable',
      (tester) async {
    SharedPreferences.setMockInitialValues({});

    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(platform: TargetPlatform.windows),
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () => InstitutionalSettingsDialog.show(context),
              child: const Text('Open settings'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Open settings'));
    await tester.pumpAndSettle();

    expect(find.text('Vista Previa del Documento'), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(find.text('Formato institucional'), findsOneWidget);
    expect(find.textContaining('conserva el formato'), findsOneWidget);

    await tester.tap(find.text('Control Excel'));
    await tester.pumpAndSettle();
    expect(
      find.textContaining('Centro de Manufactura Integral'),
      findsOneWidget,
    );

    await tester.tap(find.text('Plantillas Word y Excel'));
    await tester.pumpAndSettle();
    expect(
        find.text('Plantilla de Inventario en Word (.docx)'), findsOneWidget);
    expect(find.text('Vista Previa del Documento'), findsOneWidget);

    await tester.tap(find.text('Firmas y Oficio'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Inventario Word'));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField).first, 'NOMBRE DE PRUEBA');
    await tester.pump();

    expect(find.text('NOMBRE DE PRUEBA'), findsOneWidget);
  });
}

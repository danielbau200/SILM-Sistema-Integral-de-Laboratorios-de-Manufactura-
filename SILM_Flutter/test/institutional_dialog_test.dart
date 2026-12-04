import 'package:material_ui/material_ui.dart';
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
      'institutional settings show the Word design reference and remain editable',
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
    expect(
      find.byKey(const ValueKey('institutional_word_template_preview')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('institutional_word_template_image')),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);

    await tester.tap(find.text('Control Excel'));
    await tester.pumpAndSettle();
    expect(
      find.textContaining('Centro de Manufactura Integral'),
      findsOneWidget,
    );

    await tester.tap(find.text('Plantillas Word y Excel'));
    await tester.pumpAndSettle();
    expect(find.text('Plantilla Word para Solicitudes de Materiales (.docx)'),
        findsOneWidget);
    expect(find.text('Vista Previa del Documento'), findsOneWidget);

    await tester.tap(find.text('Firmas y Oficio'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Inventario Word'));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField).first, 'NOMBRE DE PRUEBA');
    await tester.pump();

    expect(
      tester.widget<TextField>(find.byType(TextField).first).controller!.text,
      'NOMBRE DE PRUEBA',
    );
  });
}

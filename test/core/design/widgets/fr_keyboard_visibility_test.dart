// Con el teclado arriba, el campo con foco queda siempre a la vista: el dock
// no lo tapa y el desplazamiento deja ver su etiqueta y su ayuda.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:frecu/app/theme/app_theme.dart';
import 'package:frecu/core/design/widgets/fr_field.dart';
import 'package:frecu/core/design/widgets/fr_scaffold.dart';

const _bodyKey = Key('body');
const _dockKey = Key('dock');

Widget _app({required double keyboard}) => MaterialApp(
  theme: AppTheme.dark,
  home: Builder(
    builder: (context) => MediaQuery(
      data: MediaQuery.of(
        context,
      ).copyWith(viewInsets: EdgeInsets.only(bottom: keyboard)),
      child: const FrScaffold(
        body: SizedBox.expand(key: _bodyKey),
        dock: SizedBox(key: _dockKey, height: 58),
      ),
    ),
  ),
);

void main() {
  testWidgets('sin teclado, el cuerpo ocupa la pantalla bajo el dock', (
    tester,
  ) async {
    await tester.pumpWidget(_app(keyboard: 0));

    final body = tester.getRect(find.byKey(_bodyKey));
    final dock = tester.getRect(find.byKey(_dockKey));
    expect(body.bottom, greaterThan(dock.top));
  });

  testWidgets('con teclado, el cuerpo termina donde empieza el dock', (
    tester,
  ) async {
    await tester.pumpWidget(_app(keyboard: 300));

    final screen = tester.getSize(find.byType(Scaffold));
    final body = tester.getRect(find.byKey(_bodyKey));
    final dock = tester.getRect(find.byKey(_dockKey));
    expect(body.bottom, lessThanOrEqualTo(dock.top));
    // El dock queda sobre el teclado.
    expect(dock.bottom, lessThanOrEqualTo(screen.height - 300 + 0.01));
  });

  testWidgets('el campo deja a la vista su etiqueta y su ayuda', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark,
        home: const Scaffold(body: FrField(label: 'Nombre', help: 'Ayuda')),
      ),
    );

    final field = tester.widget<TextField>(find.byType(TextField));
    expect(field.scrollPadding, FrField.scrollPadding);
    expect(field.scrollPadding.top, greaterThanOrEqualTo(60));
    expect(field.scrollPadding.bottom, greaterThanOrEqualTo(80));
  });
}

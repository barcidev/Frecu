import 'package:flutter_test/flutter_test.dart';
import 'package:frecu/core/error/failure.dart';
import 'package:frecu/features/lobby/data/datasources/image_picker_datasource.dart';
import 'package:image_picker/image_picker.dart';

void main() {
  test('AC1: elegir una imagen devuelve su ruta', () async {
    final picker = ImagePickerDataSource(
      pickFromGallery: () async => XFile('/fotos/qr.png'),
    );
    final result = await picker.pick();
    expect(result.isSuccess, isTrue);
    expect(result.dataOrNull, '/fotos/qr.png');
  });

  test('AC2: cancelar la selección devuelve éxito con null', () async {
    final picker = ImagePickerDataSource(pickFromGallery: () async => null);
    final result = await picker.pick();
    expect(result.isSuccess, isTrue);
    expect(result.dataOrNull, isNull);
  });

  test('AC3: si el selector falla devuelve un Failure', () async {
    final picker = ImagePickerDataSource(
      pickFromGallery: () async => throw Exception('boom'),
    );
    final result = await picker.pick();
    expect(result.isFailure, isTrue);
    expect(result.failureOrNull, isA<Failure>());
  });
}

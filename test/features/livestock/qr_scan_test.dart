import 'package:flutter_test/flutter_test.dart';
import 'package:gethics/core/common/result.dart';
import 'package:gethics/core/network/api_client.dart';
import 'package:gethics/features/livestock/data/livestock_repository.dart';
import 'package:gethics/features/livestock/domain/animal.dart';
import 'package:gethics/features/livestock/presentation/qr_scan_page.dart';
import 'package:gethics/features/livestock/presentation/qr_scan_view_model.dart';
import 'package:gethics/l10n/app_localizations.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';

const _jsonHeaders = {'content-type': 'application/json; charset=utf-8'};
const _animalJson = '{"id":"a1","farmId":null,"tag":"MX-1","qrCode":"GTH-1","name":null,"breed":"Holstein",'
    '"sex":"FEMALE","birthDate":"2022-05-12","initialWeightKg":650.0,"photoUrl":null,"status":"ACTIVE"}';

/// Responde 200 al codigo GTH-1 y 404 a cualquier otro; registra los codigos consultados.
class _Backend {
  final codes = <String>[];
  bool offline = false;

  LivestockRepository get repository => LivestockRepository(
        ApiClient(
          baseUrl: 'https://api.example.com',
          client: MockClient((request) async {
            if (offline) throw http.ClientException('sin red');
            final code = request.url.pathSegments.last;
            codes.add(code);
            return code == 'GTH-1'
                ? http.Response(_animalJson, 200, headers: _jsonHeaders)
                : http.Response('{"message":"Animal not found"}', 404, headers: _jsonHeaders);
          }),
        ),
      );
}

void main() {
  group('LivestockRepository.getAnimalByQrCode', () {
    test('consulta el codigo en la ruta del QR y devuelve el animal', () async {
      final backend = _Backend();

      final result = await backend.repository.getAnimalByQrCode(' GTH-1 ');

      expect(backend.codes, ['GTH-1']);
      expect((result as Success<Animal>).data.tag, 'MX-1');
    });

    test('un codigo con caracteres especiales se codifica en la ruta', () async {
      late Uri sent;
      final repository = LivestockRepository(
        ApiClient(
          baseUrl: 'https://api.example.com',
          client: MockClient((request) async {
            sent = request.url;
            return http.Response(_animalJson, 200, headers: _jsonHeaders);
          }),
        ),
      );

      await repository.getAnimalByQrCode('GTH 1/2');

      expect(sent.path, '/api/v1/animals/qr/GTH%201%2F2');
    });

    test('un codigo sin animal devuelve el message del backend', () async {
      final result = await _Backend().repository.getAnimalByQrCode('otro');

      expect((result as Failure).message, 'Animal not found');
    });
  });

  group('QrScanViewModel', () {
    test('un codigo valido deja el animal identificado', () async {
      final viewModel = QrScanViewModel(_Backend().repository);

      await viewModel.lookup('GTH-1');

      expect(viewModel.animal?.id, 'a1');
      expect(viewModel.error, isNull);
      expect(viewModel.lookingUp, isFalse);
    });

    test('un codigo vacio no consulta', () async {
      final backend = _Backend();
      final viewModel = QrScanViewModel(backend.repository);

      await viewModel.lookup('   ');

      expect(backend.codes, isEmpty);
    });

    test('un codigo sin animal deja el error y no repite la consulta con la misma lectura de la camara', () async {
      final backend = _Backend();
      final viewModel = QrScanViewModel(backend.repository);

      await viewModel.lookup('otro');
      await viewModel.lookup('otro');
      await viewModel.lookup('otro');

      expect(viewModel.animal, isNull);
      expect(viewModel.error?.message, 'Animal not found');
      expect(backend.codes, ['otro']);
    });

    test('tras un error otro codigo se consulta', () async {
      final backend = _Backend();
      final viewModel = QrScanViewModel(backend.repository);

      await viewModel.lookup('otro');
      await viewModel.lookup('GTH-1');

      expect(backend.codes, ['otro', 'GTH-1']);
      expect(viewModel.animal?.id, 'a1');
      expect(viewModel.error, isNull);
    });

    test('mientras consulta ignora las lecturas repetidas', () async {
      final backend = _Backend();
      final viewModel = QrScanViewModel(backend.repository);

      await Future.wait([viewModel.lookup('GTH-1'), viewModel.lookup('GTH-1'), viewModel.lookup('GTH-1')]);

      expect(backend.codes, ['GTH-1']);
    });

    test('sin conexion deja un error de conexion', () async {
      final backend = _Backend()..offline = true;
      final viewModel = QrScanViewModel(backend.repository);

      await viewModel.lookup('GTH-1');

      expect(viewModel.error?.isConnection, isTrue);
    });
  });

  group('QrScanPage', () {
    // Sin camara en las pruebas: el "escaner" es un boton que entrega el codigo de la lectura.
    Widget fakeScanner(BuildContext context, void Function(String) onCode) => Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextButton(key: const Key('read-ok'), onPressed: () => onCode('GTH-1'), child: const Text('leer')),
              TextButton(key: const Key('read-bad'), onPressed: () => onCode('otro'), child: const Text('leer mal')),
            ],
          ),
        );

    Future<String?> open(WidgetTester tester, _Backend backend, {Locale locale = const Locale('es')}) async {
      String? result;
      await tester.pumpWidget(
        MaterialApp(
          locale: locale,
          localizationsDelegates: const [AppLocalizations.delegate, ...GlobalMaterialLocalizations.delegates],
          supportedLocales: AppLocalizations.supportedLocales,
          home: Builder(
            builder: (context) => TextButton(
              onPressed: () async =>
                  result = await Navigator.of(context).push(qrScanRoute(backend.repository, scannerBuilder: fakeScanner)),
              child: const Text('abrir'),
            ),
          ),
        ),
      );
      await tester.tap(find.text('abrir'));
      await tester.pumpAndSettle();
      return result;
    }

    testWidgets('al leer un QR valido se cierra y devuelve el id del animal', (tester) async {
      String? result;
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: const [AppLocalizations.delegate, ...GlobalMaterialLocalizations.delegates],
          supportedLocales: AppLocalizations.supportedLocales,
          locale: const Locale('es'),
          home: Builder(
            builder: (context) => TextButton(
              onPressed: () async =>
                  result = await Navigator.of(context).push(qrScanRoute(_Backend().repository, scannerBuilder: fakeScanner)),
              child: const Text('abrir'),
            ),
          ),
        ),
      );
      await tester.tap(find.text('abrir'));
      await tester.pumpAndSettle();
      expect(find.text('Identificar con código QR'), findsOneWidget);

      await tester.tap(find.byKey(const Key('read-ok')));
      await tester.pumpAndSettle();

      expect(result, 'a1');
      expect(find.text('Identificar con código QR'), findsNothing);
    });

    testWidgets('un QR sin animal muestra el aviso y la pantalla sigue abierta', (tester) async {
      await open(tester, _Backend());

      await tester.tap(find.byKey(const Key('read-bad')));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('qr-error')), findsOneWidget);
      expect(find.text('Animal not found'), findsOneWidget);
      expect(find.text('Identificar con código QR'), findsOneWidget);
    });

    testWidgets('el codigo escrito a mano identifica al animal', (tester) async {
      String? result;
      final backend = _Backend();
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: const [AppLocalizations.delegate, ...GlobalMaterialLocalizations.delegates],
          supportedLocales: AppLocalizations.supportedLocales,
          locale: const Locale('es'),
          home: Builder(
            builder: (context) => TextButton(
              onPressed: () async =>
                  result = await Navigator.of(context).push(qrScanRoute(backend.repository, scannerBuilder: fakeScanner)),
              child: const Text('abrir'),
            ),
          ),
        ),
      );
      await tester.tap(find.text('abrir'));
      await tester.pumpAndSettle();

      await tester.enterText(find.byKey(const Key('qr-code-field')), 'GTH-1');
      await tester.tap(find.byKey(const Key('qr-search')));
      await tester.pumpAndSettle();

      expect(result, 'a1');
      expect(backend.codes, ['GTH-1']);
    });

    testWidgets('un codigo escrito a mano sin conexion avisa y se puede reintentar con el mismo codigo', (tester) async {
      final backend = _Backend()..offline = true;
      await open(tester, backend);

      await tester.enterText(find.byKey(const Key('qr-code-field')), 'GTH-1');
      await tester.tap(find.byKey(const Key('qr-search')));
      await tester.pumpAndSettle();
      expect(find.text('No se pudo conectar con el servidor.'), findsOneWidget);

      backend.offline = false;
      await tester.tap(find.byKey(const Key('qr-search')));
      await tester.pumpAndSettle();

      expect(backend.codes, ['GTH-1']);
    });

    testWidgets('en ingles usa los textos en ingles', (tester) async {
      await open(tester, _Backend(), locale: const Locale('en'));

      expect(find.text('Identify with QR code'), findsOneWidget);
      expect(find.text('Or type the animal code'), findsOneWidget);
    });
  });
}

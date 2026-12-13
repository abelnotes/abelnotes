import 'package:abelnotes/config/app_config.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  tearDown(() => AppConfig.opaqueRemoteNames = false);

  test('plain libraries keep title and id in the server name', () {
    expect(AppConfig.remoteNotebookPath('Analisi 2: limiti!', 'abc'),
        '/AbelNotes/analisi_2_limiti_abc.abelnote');
  });

  test('encrypted libraries name new notebooks by id only', () {
    AppConfig.opaqueRemoteNames = true;
    expect(AppConfig.remoteNotebookPath('Diario privato', 'abc'),
        '/AbelNotes/abc.abelnote');
  });
}

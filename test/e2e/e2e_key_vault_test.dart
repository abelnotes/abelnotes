// The library key lives in the keyring; the preferences hold it only while
// there is no keyring to use.

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:abelnotes/core/e2e/e2e_controller.dart';

const _channel = MethodChannel('plugins.it_nomads.com/flutter_secure_storage');
const _name = 'e2e_key_acc';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const vault = SecureE2eKeyVault();
  late Map<String, String> keyring;
  late bool there;
  late bool forgets;

  setUp(() {
    keyring = {};
    there = true;
    forgets = false;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_channel, (call) async {
      if (!there) throw PlatformException(code: 'no keyring');
      final key = (call.arguments as Map)['key'] as String?;
      switch (call.method) {
        case 'read':
          return keyring[key];
        case 'write':
          if (!forgets) {
            keyring[key!] = (call.arguments as Map)['value'] as String;
          }
        case 'delete':
          keyring.remove(key);
      }
      return null;
    });
  });
  tearDown(() => TestDefaultBinaryMessengerBinding
      .instance.defaultBinaryMessenger
      .setMockMethodCallHandler(_channel, null));

  Future<String?> inPrefs() async =>
      (await SharedPreferences.getInstance()).getString(_name);

  test('with a keyring the preferences never hold the key', () async {
    SharedPreferences.setMockInitialValues({});
    await vault.write('acc', 'k1');
    expect(keyring[_name], 'k1');
    expect(await inPrefs(), isNull);
    expect(await vault.read('acc'), 'k1');
  });

  test('without one the key is kept, and moves once there is one', () async {
    SharedPreferences.setMockInitialValues({});
    there = false;
    await vault.write('acc', 'k1');
    expect(await inPrefs(), 'k1');
    expect(await vault.read('acc'), 'k1');
    there = true;
    expect(await vault.read('acc'), 'k1');
    expect(keyring[_name], 'k1');
    expect(await inPrefs(), isNull);
    expect(await vault.read('acc'), 'k1');
  });

  test('a keyring that does not keep the key loses nothing', () async {
    SharedPreferences.setMockInitialValues({_name: 'k1'});
    forgets = true;
    expect(await vault.read('acc'), 'k1');
    expect(await inPrefs(), 'k1');
  });

  test('the keyring wins over an old copy, which goes', () async {
    SharedPreferences.setMockInitialValues({_name: 'old'});
    keyring[_name] = 'new';
    expect(await vault.read('acc'), 'new');
    expect(await inPrefs(), isNull);
  });

  test('a new key replaces the readable copy of the old one', () async {
    SharedPreferences.setMockInitialValues({_name: 'old'});
    await vault.write('acc', 'new');
    expect(await inPrefs(), isNull);
    expect(await vault.read('acc'), 'new');
  });
}

// Fixed bytes made by the native build: every platform (VM, browser with
// WebCrypto, native crypto on phones) must open them. Run in a browser too:
// flutter test --platform chrome test/e2e/e2e_vector_test.dart
import 'dart:convert';

import 'package:abelnotes/core/e2e/e2e_format.dart';
import 'package:abelnotes/core/e2e/e2e_keys.dart';
import 'package:abelnotes/core/notebook/page_codec.dart';
import 'package:abelnotes/core/sync/stroke_ops.dart';
import 'package:abelnotes/shared/models/notebook_format.dart';
import 'package:flutter_test/flutter_test.dart';

const _sealed = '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';
const _keyFile = "{\"format\":1,\"key_id\":\"6ddafc27a3f97e45\",\"state\":\"migrating\",\"passphrase\":{\"kdf\":\"pbkdf2-sha256\",\"iterations\":1000,\"salt\":\"HqSy1jKnrN1ywT0a310JeA==\",\"nonce\":\"grp7abuuXy5e9Ajs\",\"box\":\"L3XKW4Z74KAZDNoYIjC7pdGgixkSEw9an+W7MKS73Ys=\",\"mac\":\"/x2ZKWSZ5syeBTBjNGl7UQ==\"},\"recovery\":{\"kdf\":\"hkdf-sha256\",\"salt\":\"egg4cPxOGD+QhIZSGfkfPw==\",\"nonce\":\"wN0n4MyoXfEgM+VR\",\"box\":\"6uE4QNXyIrGsXl6XH98oWMjGpwQ5ifschSV/bfllqlU=\",\"mac\":\"Hmwm67eEr9hLEDBv/fhpcQ==\"}}";
const _recovery = 'F55W-B32T-5XHH-ND97-EXR9-ZWHT-10D6-X9DC-2DYB-BTC9-GZ0B-WQF1-TK60';

void main() {
  test('a key file and a file sealed on another platform open here',
      () async {
    final f = E2eKeyFile.parse(utf8.encode(_keyFile));
    for (final key in [
      await f.unlockWithPassphrase('vettore di prova'),
      await f.unlockWithRecovery(_recovery),
    ]) {
      final plain =
          await E2eFormat.decrypt(base64.decode(_sealed), libraryKey: key.key);
      expect(utf8.decode(plain), 'A' * 1500);
    }
  });

  test('a compressed file comes back whole, and is refused when touched',
      () async {
    final lib = List.generate(32, (i) => i), id = List.filled(8, 3);
    final plain = utf8.encode(
        jsonEncode([for (var i = 0; i < 20000; i++) {'x': i % 97, 'y': i}]));
    final sealed = await E2eFormat.encrypt(plain,
        libraryKey: lib, keyId: id, compress: true);
    expect(sealed[4], E2eFormat.versionDeflated);
    expect(sealed.length, lessThan(plain.length ~/ 3));
    expect(await E2eFormat.decrypt(sealed, libraryKey: lib), plain);
    // The version byte is authenticated: no passing one for the other.
    final swapped = [...sealed]..[4] = E2eFormat.version;
    await expectLater(E2eFormat.decrypt(swapped, libraryKey: lib),
        throwsA(isA<E2eFormatException>()));
    final tiny = await E2eFormat.encrypt(utf8.encode('{}'),
        libraryKey: lib, keyId: id, compress: true);
    expect(tiny[4], E2eFormat.version);
  });

  test('a page goes in as the binary form and comes back byte for byte',
      () async {
    final lib = List.generate(32, (i) => i), id = List.filled(8, 3);
    final page = PageData(
      pageId: 'p',
      pageNumber: 1,
      width: 595,
      height: 842,
      layers: RenderingLayers(content: [
        for (var s = 0; s < 40; s++)
          ContentElement.stroke(
            id: 's$s',
            zIndex: s,
            data: StrokeData(points: [
              for (var i = 0; i < 80; i++)
                StrokePoint(
                    x: 10 + i * 1.37 + s,
                    y: 20 + (i * i % 13) * 0.71,
                    pressure: 0.3 + (i % 9) / 30,
                    timestamp: i * 8),
            ]),
          ),
      ]),
    );
    final json = utf8.encode(compactPageJson(page));
    final folded = withFoldedOps(
        json, [const ChunkId('aaaaaaaa', 7)]);
    for (final bytes in [json, folded]) {
      final sealed = await E2eFormat.encrypt(bytes,
          libraryKey: lib, keyId: id, compress: true, page: true);
      expect(sealed[4], E2eFormat.versionPage);
      expect(sealed.length, lessThan(bytes.length ~/ 4));
      expect(await E2eFormat.decrypt(sealed, libraryKey: lib), bytes);
    }
    // A key this version does not know must survive: the JSON stays.
    final future = utf8.encode(
        '{"fromLater":[${List.filled(300, '"abc"').join(',')}],${utf8.decode(json).substring(1)}');
    final kept = await E2eFormat.encrypt(future,
        libraryKey: lib, keyId: id, compress: true, page: true);
    expect(kept[4], E2eFormat.versionDeflated);
    expect(await E2eFormat.decrypt(kept, libraryKey: lib), future);
  });
}

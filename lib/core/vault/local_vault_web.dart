import 'dart:typed_data';

/// The browser has nowhere to keep a key apart from the files it would
/// protect, so nothing is sealed there (README.md, "Web").
class LocalVault {
  static const bool available = false;
  static const bool hasKey = false;
  static const bool sealing = false;

  static void setKey(List<int> key) {}
  static void setSealing(bool on) {}
  static bool isSealed(List<int> head) => false;
  static Uint8List seal(List<int> plain) =>
      plain is Uint8List ? plain : Uint8List.fromList(plain);
  static Uint8List open(Uint8List bytes) => bytes;
  static Uint8List sealAlways(List<int> plain) => throw UnsupportedError('web');
  static int sealedLength(int plain) => plain;
  static String sealText(String text) => text;
  static String openText(String text) => text;
  static String sealName(String name) => name;
  static String openName(String name) => name;
  static bool isSealedText(String text) => false;
}

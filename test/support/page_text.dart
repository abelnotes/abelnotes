import 'dart:io';

import 'package:abelnotes/core/notebook/page_codec.dart';

/// What a stored page holds as compact JSON, in whichever form it is stored:
/// tests look for ids in it. The suite also runs with ABEL_BINARY_PAGES on.
String pageText(List<int> bytes) => compactPageJson(decodePageBytes(bytes));

String pageFileText(File f) => pageText(f.readAsBytesSync());

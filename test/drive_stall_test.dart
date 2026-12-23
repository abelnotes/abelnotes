// A dead pooled connection to Drive: the read never answers while Drive
// itself does. The read is cut and asked again instead of waiting minutes.
import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

import 'package:abelnotes/core/services/google_drive_store.dart';

class _FixedAuth implements DriveAuth {
  @override
  Future<String> accessToken({bool forceRefresh = false}) async => 'token';
}

/// Answers ids and the probe; the first media read goes silent until aborted.
class _DeadFirstRead extends http.BaseClient {
  int mediaReads = 0;
  bool aborted = false;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    final q = request.url.queryParameters;
    if (q['alt'] == 'media') {
      mediaReads++;
      if (mediaReads == 1) {
        final c = StreamController<List<int>>();
        if (request is http.Abortable) {
          request.abortTrigger?.whenComplete(() {
            aborted = true;
            c.addError(http.RequestAbortedException(request.url));
            c.close();
          });
        }
        return http.StreamedResponse(c.stream, 200);
      }
      return http.StreamedResponse(Stream.value(utf8.encode('{"a":1}')), 200);
    }
    if (request.url.path.endsWith('/about')) {
      return http.StreamedResponse(Stream.value(utf8.encode('{}')), 200);
    }
    // Folder and file lookups.
    return http.StreamedResponse(
        Stream.value(utf8.encode(jsonEncode({'files': [{'id': 'x'}]}))), 200);
  }
}

void main() {
  final silence = GoogleDriveStore.readSilence;
  setUp(() => GoogleDriveStore.readSilence = const Duration(seconds: 1));
  tearDown(() => GoogleDriveStore.readSilence = silence);

  test('a read on a dead connection is cut and asked again', () async {
    final client = _DeadFirstRead();
    final s = GoogleDriveStore(_FixedAuth(), client: client);
    final clock = Stopwatch()..start();
    final got = await s.downloadFile('/AbelNotes/nb/page_1.json');
    expect(utf8.decode(got), '{"a":1}');
    expect(client.aborted, isTrue);
    expect(client.mediaReads, 2);
    expect(clock.elapsed, lessThan(const Duration(seconds: 10)));
  }, timeout: const Timeout(Duration(minutes: 1)));
}

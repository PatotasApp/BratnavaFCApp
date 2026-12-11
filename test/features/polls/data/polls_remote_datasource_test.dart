import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:patotas_app/features/polls/data/datasources/polls_remote_datasource.dart';

class _Adapter implements HttpClientAdapter {
  final requests = <String>[];

  @override
  Future<ResponseBody> fetch(RequestOptions options, Stream<Uint8List>? body,
      Future<void>? cancelFuture) async {
    requests.add(options.method);
    if (options.method == 'DELETE') {
      return ResponseBody.fromString('', 204);
    }
    return ResponseBody.fromString(
      jsonEncode({
        'success': true,
        'data': {
          'id': 'poll',
          'title': 'Bola',
          'options': [
            {'id': 'remaining', 'text': 'Sim'}
          ]
        }
      }),
      200,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType]
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  test('exclusão sem corpo busca a enquete atualizada', () async {
    final adapter = _Adapter();
    final dio = Dio()..httpClientAdapter = adapter;
    final result = await PollsRemoteDataSource(dio)
        .deleteOption('group', 'poll', 'option');
    expect(adapter.requests, ['DELETE', 'GET']);
    expect(result.options.single.id, 'remaining');
  });
}

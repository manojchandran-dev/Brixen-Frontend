import 'dart:typed_data';
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/network/api_client.dart';
import '../../../../core/network/api_endpoints.dart';
import '../domain/channel_report.dart';

final channelDatasourceProvider = Provider<ChannelDatasource>(
  (ref) => ChannelDatasource(ref.read(dioProvider)),
);

/// Online sales channels (`/sales/channels/:channel`, the Sales permission):
/// file uploads (preview, then save) and the report.
class ChannelDatasource {
  final Dio _dio;
  const ChannelDatasource(this._dio);

  Map<String, dynamic> _data(Response resp) =>
      ((resp.data is Map ? resp.data['data'] : null) ?? resp.data)
          as Map<String, dynamic>;

  Future<T> _call<T>(Future<T> Function() fn) async {
    try {
      return await fn();
    } on DioException catch (e) {
      throw mapDioError(e);
    }
  }

  /// Uploads several files at once (.xlsx or .csv); the server finds
  /// each one's kind. With [preview] it only reads them (counts, bad rows,
  /// already saved); without, it saves. One result per file.
  Future<List<ChannelFileResult>> uploadFiles(
    String channel,
    List<({String name, Uint8List bytes})> files, {
    required bool preview,
  }) => _call(() async {
    final form = FormData();
    form.files.addAll([
      for (final f in files)
        MapEntry('files', MultipartFile.fromBytes(f.bytes, filename: f.name)),
    ]);
    final resp = await _dio.post(
      ApiEndpoints.salesChannel(channel, 'files'),
      queryParameters: {if (preview) 'preview': '1'},
      data: form,
      // Reading a few workbooks can take a while.
      options: Options(
        receiveTimeout: const Duration(seconds: 120),
        sendTimeout: const Duration(seconds: 120),
      ),
    );
    final list = _data(resp)['files'] as List? ?? const [];
    return [
      for (final f in list)
        ChannelFileResult.fromJson((f as Map).cast<String, dynamic>()),
    ];
  });

  /// The last upload of each kind (null = never).
  Future<Map<String, LastUpload?>> lastUploads(String channel) =>
      _call(() async {
        final data = _data(
          await _dio.get(ApiEndpoints.salesChannel(channel, 'uploads')),
        );
        return {
          for (final e in data.entries)
            e.key: e.value is Map
                ? LastUpload.fromJson((e.value as Map).cast<String, dynamic>())
                : null,
        };
      });

  /// One page of orders; [query] carries offset, limit, search, status,
  /// payment, type, from, to and today (see the API).
  Future<ChannelOrdersPage> orders(String channel, Map<String, String> query) =>
      _call(
        () async => ChannelOrdersPage.fromJson(
          _data(
            await _dio.get(
              ApiEndpoints.salesChannel(channel, 'orders'),
              queryParameters: query,
            ),
          ),
        ),
      );

  /// What to upload next (which file, which month, why). [today] is the
  /// phone's date, YYYY-MM-DD.
  Future<UploadSuggestions> suggestions(String channel, String today) => _call(
    () async => UploadSuggestions.fromJson(
      _data(
        await _dio.get(
          ApiEndpoints.salesChannel(channel, 'suggestions'),
          queryParameters: {'today': today},
        ),
      ),
    ),
  );

  /// The report; [query] is from / to (YYYY-MM-DD) for a period, empty for
  /// all time.
  Future<MeeshoReport> meeshoReport([String query = '']) => _call(
    () async => MeeshoReport.fromJson(
      _data(
        await _dio.get(
          ApiEndpoints.salesChannel('meesho', 'report'),
          queryParameters: query.isEmpty ? null : Uri.splitQueryString(query),
        ),
      ),
    ),
  );
}

/// The last upload of each kind, per channel.
final channelUploadsProvider = FutureProvider.autoDispose
    .family<Map<String, LastUpload?>, String>(
      (ref, channel) =>
          ref.read(channelDatasourceProvider).lastUploads(channel),
    );

/// What to upload next, per channel; none when it can't be loaded (an older
/// server), so it never blocks the page.
final channelSuggestionsProvider = FutureProvider.autoDispose
    .family<UploadSuggestions, String>((ref, channel) async {
      final now = DateTime.now();
      final today =
          '${now.year}-${'${now.month}'.padLeft(2, '0')}-'
          '${'${now.day}'.padLeft(2, '0')}';
      try {
        return await ref
            .read(channelDatasourceProvider)
            .suggestions(channel, today);
      } catch (_) {
        return UploadSuggestions.none;
      }
    });

/// Bumped after an upload, so an open order list loads again.
final channelOrdersVersionProvider = StateProvider.family<int, String>(
  (ref, channel) => 0,
);

/// The Meesho report for a period: keyed by its query (from / to), '' for
/// all time.
final meeshoReportProvider = FutureProvider.autoDispose
    .family<MeeshoReport, String>(
      (ref, query) => ref.read(channelDatasourceProvider).meeshoReport(query),
    );

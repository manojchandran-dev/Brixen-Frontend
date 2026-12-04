import 'dart:typed_data';
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/network/api_client.dart';
import '../../../../core/network/api_endpoints.dart';
import '../domain/channel_report.dart';
import '../domain/sales_channel.dart';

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

  /// Uploads [bytes] for [upload]: with [preview] the server only reads it
  /// (rows found, bad rows); without, it saves.
  Future<UploadResult> upload(
    String channel,
    ChannelUpload upload, {
    required String fileName,
    required Uint8List bytes,
    required bool preview,
  }) => _call(() async {
    final resp = await _dio.post(
      ApiEndpoints.salesChannel(
        channel,
        upload.isPayment ? 'payments' : 'orders',
      ),
      queryParameters: {
        if (upload.isPayment) 'kind': upload.kind,
        if (preview) 'preview': '1',
      },
      data: FormData.fromMap({
        'file': MultipartFile.fromBytes(bytes, filename: fileName),
      }),
      // Parsing a payment workbook can take a moment.
      options: Options(receiveTimeout: const Duration(seconds: 60)),
    );
    return UploadResult.fromJson(_data(resp));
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

  Future<MeeshoReport> meeshoReport() => _call(
    () async => MeeshoReport.fromJson(
      _data(await _dio.get(ApiEndpoints.salesChannel('meesho', 'report'))),
    ),
  );
}

/// The last upload of each kind, per channel.
final channelUploadsProvider = FutureProvider.autoDispose
    .family<Map<String, LastUpload?>, String>(
      (ref, channel) =>
          ref.read(channelDatasourceProvider).lastUploads(channel),
    );

/// Bumped after an upload, so an open order list loads again.
final channelOrdersVersionProvider = StateProvider.family<int, String>(
  (ref, channel) => 0,
);

final meeshoReportProvider = FutureProvider.autoDispose<MeeshoReport>(
  (ref) => ref.read(channelDatasourceProvider).meeshoReport(),
);

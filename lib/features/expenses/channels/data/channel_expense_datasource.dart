import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/network/api_client.dart';
import '../../../../core/network/api_endpoints.dart';
import '../domain/channel_expenses.dart';

final channelExpenseDatasourceProvider = Provider<ChannelExpenseDatasource>(
  (ref) => ChannelExpenseDatasource(ref.read(dioProvider)),
);

/// Expenses per sales channel (`/expenses/channels/:channel`, the Expenses
/// permission): product costs, and the expenses worked out per order.
class ChannelExpenseDatasource {
  final Dio _dio;
  const ChannelExpenseDatasource(this._dio);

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

  Future<ChannelProducts> products(String channel) => _call(
    () async => ChannelProducts.fromJson(
      _data(await _dio.get(ApiEndpoints.expenseChannel(channel, 'products'))),
    ),
  );

  /// Saves one product's costs; an empty [items] removes them.
  Future<void> saveProduct(
    String channel,
    String key,
    String name,
    List<CostItem> items,
  ) => _call(
    () => _dio.put(
      ApiEndpoints.expenseChannel(
        channel,
        'products/${Uri.encodeComponent(key)}',
      ),
      data: {
        'name': name,
        'items': [for (final i in items) i.toJson()],
      },
    ),
  );

  /// [query]: from, to, product, search, offset, limit (see the API).
  Future<ChannelExpenses> expenses(String channel, Map<String, String> query) =>
      _call(
        () async => ChannelExpenses.fromJson(
          _data(
            await _dio.get(
              ApiEndpoints.expenseChannel(channel, 'expenses'),
              queryParameters: query,
            ),
          ),
        ),
      );
}

/// A channel's products with their costs.
final channelProductCostsProvider = FutureProvider.autoDispose
    .family<ChannelProducts, String>(
      (ref, channel) =>
          ref.read(channelExpenseDatasourceProvider).products(channel),
    );

/// A channel's expenses for one query: (channel, query string).
final channelExpensesProvider = FutureProvider.autoDispose
    .family<ChannelExpenses, (String, String)>((ref, key) {
      final query = Uri.splitQueryString(key.$2);
      return ref.read(channelExpenseDatasourceProvider).expenses(key.$1, query);
    });

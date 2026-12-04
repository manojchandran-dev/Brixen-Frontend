// What the channel API returns: upload previews, the last uploads and the
// Meesho report. Money is in rupees; dates are "YYYY-MM-DD".

double _d(Object? v) => v is num ? v.toDouble() : double.tryParse('$v') ?? 0;
double? _dn(Object? v) => v == null ? null : _d(v);
int _i(Object? v) => v is num ? v.toInt() : int.tryParse('$v') ?? 0;
Map<String, dynamic> _m(Object? v) =>
    v is Map ? v.cast<String, dynamic>() : const {};
List<Map<String, dynamic>> _l(Object? v) => [
  for (final x in (v is List ? v : const [])) _m(x),
];

/// A row the server couldn't read, and why.
class BadRow {
  final int row;
  final String? sheet;
  final String? subOrderNo;
  final String reason;
  BadRow.fromJson(Map<String, dynamic> j)
    : row = _i(j['row']),
      sheet = j['sheet'] as String?,
      subOrderNo = j['sub_order_no'] as String?,
      reason = '${j['reason'] ?? ''}';
}

/// What a file holds (preview), or what was saved.
class UploadResult {
  final String kind;
  final String fileName;
  final int rowsFound;
  final int adsFound;
  final List<BadRow> badRows;
  final List<String> warnings;

  /// Rows in the file that are already saved (a save updates them, never
  /// adds them again) and rows that are new. Null from an older server.
  final int? alreadySaved;
  final int? newRows;

  /// Rows written; null for a preview.
  final int? saved;
  UploadResult.fromJson(Map<String, dynamic> j)
    : kind = '${j['kind'] ?? ''}',
      fileName = '${j['file_name'] ?? ''}',
      rowsFound = _i(j['rows_found']),
      adsFound = _i(j['ads_found']),
      badRows = [for (final b in _l(j['bad_rows'])) BadRow.fromJson(b)],
      warnings = [for (final w in (j['warnings'] as List? ?? const [])) '$w'],
      alreadySaved = j['already_saved'] == null ? null : _i(j['already_saved']),
      newRows = j['new_rows'] == null ? null : _i(j['new_rows']),
      saved = j['saved'] == null ? null : _i(j['saved']);
}

/// One file of a multi-file upload (POST /:channel/files): the kind the
/// server found (orders · paid · upcoming · ads · gst), its counts in
/// [result], or why it can't be read ([error]). [fromZip]: the .zip it was in.
class ChannelFileResult {
  final String fileName;
  final String? fromZip;
  final String? kind;
  final String? error;
  final UploadResult? result;
  ChannelFileResult.fromJson(Map<String, dynamic> j)
    : fileName = '${j['file_name'] ?? ''}',
      fromZip = j['from_zip'] as String?,
      kind = j['kind'] as String?,
      error = j['error'] as String?,
      result = j['error'] == null ? UploadResult.fromJson(j) : null;

  bool get ok => error == null;
}

class LastUpload {
  final String fileName;
  final int rowsSaved;
  final int rowsSkipped;
  final DateTime uploadedAt;
  LastUpload.fromJson(Map<String, dynamic> j)
    : fileName = '${j['file_name'] ?? ''}',
      rowsSaved = _i(j['rows_saved']),
      rowsSkipped = _i(j['rows_skipped']),
      uploadedAt =
          DateTime.tryParse('${j['uploaded_at']}')?.toLocal() ?? DateTime.now();
}

class BankDay {
  final String date;
  final bool received;

  /// The payment date has come but Meesho hasn't sent the money yet (no
  /// Transaction ID in the Paid file).
  final bool processing;
  final int orders;
  final double orderMoney;
  final double adsCut;
  final double youGet;
  BankDay.fromJson(Map<String, dynamic> j)
    : date = '${j['date']}',
      received = j['status'] == 'received',
      processing = j['status'] == 'processing',
      orders = _i(j['orders']),
      orderMoney = _d(j['order_money']),
      adsCut = _d(j['ads_cut']),
      youGet = _d(j['you_get']);
}

class ChannelOrder {
  final String subOrderNo;
  final String? date;
  final String? product;
  final String? size;
  final String? state;
  final bool isAd;
  final String status;
  final String payment;
  final String? paymentDate;
  final double salePrice;
  final double? meeshoPays;

  /// False when the order is only in a payment file: those have no size or
  /// customer state (they come from the Orders file).
  final bool inOrdersFile;
  ChannelOrder.fromJson(Map<String, dynamic> j)
    : subOrderNo = '${j['sub_order_no']}',
      date = j['date'] as String?,
      product = j['product'] as String?,
      size = j['size'] as String?,
      state = j['state'] as String?,
      isAd = j['is_ad'] == true,
      status = '${j['status']}',
      payment = '${j['payment']}',
      paymentDate = j['payment_date'] as String?,
      salePrice = _d(j['sale_price']),
      meeshoPays = _dn(j['meesho_pays']),
      // Older servers don't send it: assume it was.
      inOrdersFile = j['in_orders_file'] != false;
}

/// One page of a channel's order list (GET /sales/channels/:channel/orders):
/// [orders] newest first, [total] matching orders, [hasMore] if there's a
/// next page. [counts] are the date tabs' counts (all, today, week, month)
/// after search and filters; [statuses] / [payments] are the filter choices.
/// [empty] = nothing uploaded at all.
class ChannelOrdersPage {
  final bool empty;
  final int total;
  final bool hasMore;
  final Map<String, int> counts;
  final List<String> statuses;
  final List<String> payments;

  /// Every product (for the filter sheet), most orders first.
  final List<ProductOption> products;
  final List<ChannelOrder> orders;
  ChannelOrdersPage.fromJson(Map<String, dynamic> j)
    : empty = j['empty'] == true,
      total = _i(j['total']),
      hasMore = j['has_more'] == true,
      counts = {
        for (final e in ((j['counts'] as Map?) ?? const {}).entries)
          '${e.key}': _i(e.value),
      },
      statuses = [for (final s in (j['statuses'] as List?) ?? const []) '$s'],
      payments = [for (final s in (j['payments'] as List?) ?? const []) '$s'],
      products = [for (final p in _l(j['products'])) ProductOption.fromJson(p)],
      orders = [for (final o in _l(j['orders'])) ChannelOrder.fromJson(o)];
}

/// What to upload next, worked out from what's saved: which file, for which
/// month (null = no month, e.g. the latest Upcoming file), and why.
class UploadSuggestion {
  final String kind;
  final String? month;
  final String title;
  final String reason;

  /// How many orders / charges it's about (0 = not a count).
  final int count;
  UploadSuggestion.fromJson(Map<String, dynamic> j)
    : kind = '${j['kind'] ?? ''}',
      month = j['month'] as String?,
      count = _i(j['count']),
      title = '${j['title'] ?? ''}',
      reason = '${j['reason'] ?? ''}';
}

/// The suggestions (at most 8) and how many there are in all.
class UploadSuggestions {
  final List<UploadSuggestion> items;
  final int total;
  const UploadSuggestions(this.items, this.total);
  UploadSuggestions.fromJson(Map<String, dynamic> j)
    : items = [for (final s in _l(j['items'])) UploadSuggestion.fromJson(s)],
      total = _i(j['total']);

  static const none = UploadSuggestions([], 0);
}

/// A product to filter the order list by: [key] goes back as ?product=.
class ProductOption {
  final String key;
  final String name;
  final int orders;
  ProductOption.fromJson(Map<String, dynamic> j)
    : key = '${j['key'] ?? ''}',
      name = '${j['product'] ?? j['sku'] ?? j['key'] ?? ''}',
      orders = _i(j['orders']);
}

/// One product (SKU) in the report: its orders by status and money.
class ProductRow {
  final String? sku;
  final String name;
  final int orders;
  final int delivered;
  final int shipped;
  final int cancelled;
  final int rto;
  final int returned;
  final int adOrders;
  final double saleValue;
  final double meeshoPays;

  /// Its sizes and their orders, most ordered first.
  final List<(String, int)> sizes;
  ProductRow.fromJson(Map<String, dynamic> j)
    : sku = j['sku'] as String?,
      name = '${j['product'] ?? j['sku'] ?? j['key'] ?? ''}',
      orders = _i(j['orders']),
      delivered = _i(j['delivered']),
      shipped = _i(j['shipped']),
      cancelled = _i(j['cancelled']),
      rto = _i(j['rto']),
      returned = _i(j['returned']),
      adOrders = _i(j['ad_orders']),
      saleValue = _d(j['sale_value']),
      meeshoPays = _d(j['meesho_pays']),
      sizes = [
        for (final s in _l(j['sizes'])) ('${s['size']}', _i(s['orders'])),
      ];
}

/// One size in the report: its orders and how they ended.
class SizeRow {
  final String size;
  final int orders;
  final int delivered;
  final int rto;
  final int returned;
  final int cancelled;
  final double saleValue;
  SizeRow.fromJson(Map<String, dynamic> j)
    : size = '${j['size'] ?? ''}',
      orders = _i(j['orders']),
      delivered = _i(j['delivered']),
      rto = _i(j['rto']),
      returned = _i(j['returned']),
      cancelled = _i(j['cancelled']),
      saleValue = _d(j['sale_value']);
}

class OrderTypeRow {
  final String type;
  final int orders;
  final int delivered;
  final double meeshoPays;
  OrderTypeRow.fromJson(Map<String, dynamic> j)
    : type = '${j['type']}',
      orders = _i(j['orders']),
      delivered = _i(j['delivered']),
      meeshoPays = _d(j['meesho_pays']);
}

/// The Meesho report (GET /sales/channels/meesho/report).
class MeeshoReport {
  final bool empty;
  final int? adsShare;
  final double? leftPerPack;
  final double received;
  final double comingSoon;
  final double afterDelivery;
  final double adsCut;
  final int orders;
  final int delivered;
  final double orderMoney;
  final List<BankDay> bank;

  /// Status → count, in display order (Needs check only when there are any).
  final Map<String, int> statusCounts;

  /// Per day: date and a count per status.
  final List<Map<String, dynamic>> ordersByDate;
  final int rtoOrders;
  final double rtoSalesLost;
  final double rtoCharge;
  final double rtoAdWaste;
  final List<ChannelOrder> rtoList;
  final List<OrderTypeRow> adVsNormal;
  final List<ChannelOrder> allOrders;

  /// From the GST report; null when none is uploaded.
  final MeeshoGst? gst;

  /// One row per product (SKU), most orders first.
  final List<ProductRow> products;

  /// Which sizes sell, most ordered first; [sizesMissing] orders have no
  /// size (they're only in payment files).
  final List<SizeRow> sizes;
  final int sizesMissing;

  MeeshoReport.fromJson(Map<String, dynamic> j)
    : empty = j['empty'] == true,
      adsShare = _m(j['summary'])['ads_share'] == null
          ? null
          : _i(_m(j['summary'])['ads_share']),
      leftPerPack = _dn(_m(j['kpis'])['left_per_pack']),
      received = _d(_m(j['kpis'])['received']),
      comingSoon = _d(_m(j['kpis'])['coming_soon']),
      afterDelivery = _d(_m(j['kpis'])['after_delivery']),
      adsCut = _d(_m(j['kpis'])['ads_cut']),
      orders = _i(_m(j['kpis'])['orders']),
      delivered = _i(_m(j['kpis'])['delivered']),
      orderMoney = _d(_m(j['kpis'])['order_money']),
      bank = [for (final b in _l(j['bank_payments'])) BankDay.fromJson(b)],
      statusCounts = {
        for (final e in _m(j['status_counts']).entries) e.key: _i(e.value),
      },
      ordersByDate = _l(j['orders_by_date']),
      rtoOrders = _i(_m(j['rto'])['orders']),
      rtoSalesLost = _d(_m(j['rto'])['sales_lost']),
      rtoCharge = _d(_m(j['rto'])['meesho_charge']),
      rtoAdWaste = _d(_m(j['rto'])['ad_waste_estimate']),
      rtoList = [
        for (final o in _l(_m(j['rto'])['list'])) ChannelOrder.fromJson(o),
      ],
      adVsNormal = [
        for (final r in _l(j['ad_vs_normal'])) OrderTypeRow.fromJson(r),
      ],
      allOrders = [for (final o in _l(j['orders'])) ChannelOrder.fromJson(o)],
      products = [for (final p in _l(j['products'])) ProductRow.fromJson(p)],
      sizes = [
        for (final s in _l(_m(j['by_size'])['sizes'])) SizeRow.fromJson(s),
      ],
      sizesMissing = _i(_m(j['by_size'])['missing']),
      gst = j['gst'] is Map
          ? MeeshoGst.fromJson((j['gst'] as Map).cast<String, dynamic>())
          : null;
}

/// GST from Meesho's GST report: sales and returns, by rate, by state.
class MeeshoGst {
  final int salesOrders;
  final double taxable;
  final double tax;
  final double invoice;
  final int returnsOrders;
  final double returnsTaxable;
  final double returnsTax;
  final double netTaxable;
  final double netTax;
  final List<GstGroup> byRate;
  final List<GstGroup> byState;
  MeeshoGst.fromJson(Map<String, dynamic> j)
    : salesOrders = _i(_m(j['sales'])['orders']),
      taxable = _d(_m(j['sales'])['taxable']),
      tax = _d(_m(j['sales'])['tax']),
      invoice = _d(_m(j['sales'])['invoice']),
      returnsOrders = _i(_m(j['returns'])['orders']),
      returnsTaxable = _d(_m(j['returns'])['taxable']),
      returnsTax = _d(_m(j['returns'])['tax']),
      netTaxable = _d(j['net_taxable']),
      netTax = _d(j['net_tax']),
      byRate = [
        for (final g in _l(j['by_rate']))
          GstGroup(
            '${_d(g['rate']) % 1 == 0 ? _d(g['rate']).toInt() : _d(g['rate'])}% GST',
            g,
          ),
      ],
      byState = [
        for (final g in _l(j['by_state'])) GstGroup('${g['state']}', g),
      ];
}

/// One GST row: a rate ("5% GST") or a state, with its orders and amounts.
class GstGroup {
  final String label;
  final int orders;
  final double taxable;
  final double tax;
  GstGroup(this.label, Map<String, dynamic> j)
    : orders = _i(j['orders']),
      taxable = _d(j['taxable']),
      tax = _d(j['tax']);
}

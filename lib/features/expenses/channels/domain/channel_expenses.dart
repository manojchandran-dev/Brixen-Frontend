// Expenses per sales channel (`/expenses/channels/:channel`): the costs you
// enter once per product, and each order's costs worked out from them.

double _d(Object? v) => v is num ? v.toDouble() : double.tryParse('$v') ?? 0;
int _i(Object? v) => v is num ? v.toInt() : int.tryParse('$v') ?? 0;
List<Map<String, dynamic>> _list(Object? v) => [
  for (final e in (v as List? ?? const [])) (e as Map).cast<String, dynamic>(),
];

/// One cost of a product, per piece: "T-shirt ₹100". [onReturn] = also
/// lost when the order comes back (RTO or return), like packing and labour;
/// the piece itself comes back, so its cost isn't.
class CostItem {
  final String name;
  final double amount;
  final bool onReturn;
  const CostItem({
    required this.name,
    required this.amount,
    this.onReturn = false,
  });

  factory CostItem.fromJson(Map<String, dynamic> j) => CostItem(
    name: '${j['name'] ?? ''}',
    amount: _d(j['amount']),
    onReturn: j['on_return'] == true,
  );

  Map<String, dynamic> toJson() => {
    'name': name,
    'amount': amount,
    'on_return': onReturn,
  };
}

/// A product to set costs for: from the channel's orders, or added by hand.
class ProductCost {
  /// The SKU (or the name when there is none): what costs are saved by.
  final String key;
  final String name;
  final String? sku;

  /// Orders of it (not cancelled).
  final int orders;
  final List<CostItem> items;

  /// What one delivered piece costs, and one RTO / returned piece.
  final double perPiece;
  final double perReturn;
  const ProductCost({
    required this.key,
    required this.name,
    this.sku,
    this.orders = 0,
    this.items = const [],
    this.perPiece = 0,
    this.perReturn = 0,
  });

  bool get hasCost => items.isNotEmpty;

  factory ProductCost.fromJson(Map<String, dynamic> j) => ProductCost(
    key: '${j['key']}',
    name: '${j['name'] ?? j['key']}',
    sku: j['sku'] as String?,
    orders: _i(j['orders']),
    items: [for (final i in _list(j['items'])) CostItem.fromJson(i)],
    perPiece: _d(j['per_piece']),
    perReturn: _d(j['per_return']),
  );
}

class ChannelProducts {
  /// False for a channel whose orders can't be uploaded yet (Flipkart,
  /// Amazon): its products are added by hand.
  final bool hasOrders;
  final List<ProductCost> products;
  const ChannelProducts({required this.hasOrders, required this.products});

  factory ChannelProducts.fromJson(Map<String, dynamic> j) => ChannelProducts(
    hasOrders: j['has_orders'] == true,
    products: [for (final p in _list(j['products'])) ProductCost.fromJson(p)],
  );
}

/// One order's expenses.
class ExpenseOrder {
  final String subOrderNo;
  final String? date;
  final String? product;
  final String? size;
  final String status;
  final int quantity;

  /// Your product costs for it (name, amount).
  final List<(String, double)> lines;
  final double productCost;
  final bool hasCost;

  /// What the channel kept (shipping, fees, TCS/TDS); null when the order
  /// isn't in a payment file yet.
  final double? charges;
  final double total;
  const ExpenseOrder({
    required this.subOrderNo,
    this.date,
    this.product,
    this.size,
    required this.status,
    this.quantity = 1,
    this.lines = const [],
    this.productCost = 0,
    this.hasCost = false,
    this.charges,
    this.total = 0,
  });

  factory ExpenseOrder.fromJson(Map<String, dynamic> j) => ExpenseOrder(
    subOrderNo: '${j['sub_order_no']}',
    date: j['date'] as String?,
    product: j['product'] as String?,
    size: j['size'] as String?,
    status: '${j['status'] ?? ''}',
    quantity: _i(j['quantity']).clamp(1, 1 << 30),
    lines: [
      for (final l in _list(j['lines'])) ('${l['name']}', _d(l['amount'])),
    ],
    productCost: _d(j['product_cost']),
    hasCost: j['has_cost'] == true,
    charges: j['charges'] == null ? null : _d(j['charges']),
    total: _d(j['total']),
  );
}

class ExpenseMonth {
  /// YYYY-MM.
  final String month;
  final int orders;
  final double productCost;
  final double charges;
  final double ads;
  final double total;
  const ExpenseMonth({
    required this.month,
    this.orders = 0,
    this.productCost = 0,
    this.charges = 0,
    this.ads = 0,
    this.total = 0,
  });

  factory ExpenseMonth.fromJson(Map<String, dynamic> j) => ExpenseMonth(
    month: '${j['month']}',
    orders: _i(j['orders']),
    productCost: _d(j['product_cost']),
    charges: _d(j['charges']),
    ads: _d(j['ads']),
    total: _d(j['total']),
  );
}

/// One slice of where the money goes: a cost name (kind product), the
/// channel's charges, or ads.
class ExpenseSlice {
  final String name;
  final String kind;
  final double amount;
  const ExpenseSlice(this.name, this.kind, this.amount);
}

class ChannelExpenses {
  final bool hasOrders;
  final int orders;
  final double productCost;
  final double charges;
  final double ads;
  final double total;

  /// Orders not in a payment file yet (their charges aren't known).
  final int chargesWaiting;

  /// Products with no costs saved, and their orders (counted as ₹0).
  final int uncostedProducts;
  final int uncostedOrders;
  final int returnedOrders;
  final List<ExpenseSlice> breakdown;
  final List<ExpenseMonth> months;

  /// For the product filter: (key, name, orders).
  final List<(String, String, int)> products;

  /// All orders that match; [items] is one page of them.
  final int count;
  final List<ExpenseOrder> items;
  const ChannelExpenses({
    this.hasOrders = false,
    this.orders = 0,
    this.productCost = 0,
    this.charges = 0,
    this.ads = 0,
    this.total = 0,
    this.chargesWaiting = 0,
    this.uncostedProducts = 0,
    this.uncostedOrders = 0,
    this.returnedOrders = 0,
    this.breakdown = const [],
    this.months = const [],
    this.products = const [],
    this.count = 0,
    this.items = const [],
  });

  factory ChannelExpenses.fromJson(Map<String, dynamic> j) {
    final s = (j['summary'] as Map? ?? const {}).cast<String, dynamic>();
    return ChannelExpenses(
      hasOrders: j['has_orders'] == true,
      orders: _i(s['orders']),
      productCost: _d(s['product_cost']),
      charges: _d(s['charges']),
      ads: _d(s['ads']),
      total: _d(s['total']),
      chargesWaiting: _i(s['charges_waiting']),
      uncostedProducts: _i(s['uncosted_products']),
      uncostedOrders: _i(s['uncosted_orders']),
      returnedOrders: _i(s['returned_orders']),
      breakdown: [
        for (final b in _list(j['breakdown']))
          ExpenseSlice('${b['name']}', '${b['kind']}', _d(b['amount'])),
      ],
      months: [for (final m in _list(j['by_month'])) ExpenseMonth.fromJson(m)],
      products: [
        for (final p in _list(j['products']))
          ('${p['key']}', '${p['product']}', _i(p['orders'])),
      ],
      count: _i(j['total']),
      items: [for (final o in _list(j['items'])) ExpenseOrder.fromJson(o)],
    );
  }
}

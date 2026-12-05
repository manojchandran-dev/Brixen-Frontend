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

  /// What customers paid for the orders that went out, and sales − total.
  final double sales;
  final double profit;
  const ExpenseMonth({
    required this.month,
    this.orders = 0,
    this.productCost = 0,
    this.charges = 0,
    this.ads = 0,
    this.total = 0,
    this.sales = 0,
    this.profit = 0,
  });

  factory ExpenseMonth.fromJson(Map<String, dynamic> j) => ExpenseMonth(
    month: '${j['month']}',
    orders: _i(j['orders']),
    productCost: _d(j['product_cost']),
    charges: _d(j['charges']),
    ads: _d(j['ads']),
    total: _d(j['total']),
    sales: _d(j['sales']),
    profit: _d(j['profit']),
  );
}

/// One product's profit, before ads (ads aren't per product).
class ProductProfit {
  final String key;
  final String product;
  final int orders;
  final int returned;

  /// False when some of its orders have no product costs (counted as ₹0).
  final bool hasCost;
  final double sales;
  final double productCost;
  final double charges;
  final double profit;
  const ProductProfit({
    required this.key,
    required this.product,
    this.orders = 0,
    this.returned = 0,
    this.hasCost = true,
    this.sales = 0,
    this.productCost = 0,
    this.charges = 0,
    this.profit = 0,
  });

  factory ProductProfit.fromJson(Map<String, dynamic> j) => ProductProfit(
    key: '${j['key']}',
    product: '${j['product'] ?? j['key']}',
    orders: _i(j['orders']),
    returned: _i(j['returned']),
    hasCost: j['has_cost'] != false,
    sales: _d(j['sales']),
    productCost: _d(j['product_cost']),
    charges: _d(j['charges']),
    profit: _d(j['profit']),
  );
}

/// One slice of where the money goes: a cost name (kind product), the
/// channel's charges, or ads.
class ExpenseSlice {
  final String name;
  final String kind;
  final double amount;

  /// For a cost name: the products it came from.
  final List<SliceProduct> products;
  const ExpenseSlice(
    this.name,
    this.kind,
    this.amount, {
    this.products = const [],
  });
}

/// One product's part of a cost (e.g. "Printing"): the cost of one piece,
/// pieces sold, pieces RTO / returned (when the cost is lost on a return)
/// and the total.
class SliceProduct {
  final String key;
  final String product;
  final double each;
  final int soldPieces;
  final int returnedPieces;
  final double amount;
  const SliceProduct({
    required this.key,
    required this.product,
    required this.each,
    required this.soldPieces,
    required this.returnedPieces,
    required this.amount,
  });

  int get pieces => soldPieces + returnedPieces;

  factory SliceProduct.fromJson(Map<String, dynamic> j) => SliceProduct(
    key: '${j['key']}',
    product: '${j['product']}',
    each: _d(j['each']),
    soldPieces: _i(j['sold_pieces']),
    returnedPieces: _i(j['returned_pieces']),
    amount: _d(j['amount']),
  );
}

class ChannelExpenses {
  final bool hasOrders;
  final int orders;
  final double productCost;
  final double charges;
  final double ads;
  final double total;

  /// What customers paid for the orders that went out; what the channel
  /// pays you for them (sales − its charges); sales − every expense.
  final double sales;
  final double payout;
  final double profit;
  final List<ProductProfit> byProduct;

  /// Orders not in a payment file yet (their charges aren't known).
  final int chargesWaiting;

  /// Products with no costs saved, and their orders (counted as ₹0).
  final int uncostedProducts;
  final int uncostedOrders;
  final int returnedOrders;

  /// Orders that stayed sold (delivered / shipped), and what the RTOs and
  /// returns would have sold for.
  final int soldOrders;

  /// Orders delivered (sold orders less those still shipping).
  final int deliveredOrders;
  final int shippedOrders;
  final int rtoOrders;
  final int cancelledOrders;

  /// Sales of the orders whose payment is in (their charges are known).
  final double salesPaid;
  final double returnedValue;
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
    this.sales = 0,
    this.payout = 0,
    this.profit = 0,
    this.byProduct = const [],
    this.chargesWaiting = 0,
    this.uncostedProducts = 0,
    this.uncostedOrders = 0,
    this.returnedOrders = 0,
    this.soldOrders = 0,
    this.deliveredOrders = 0,
    this.shippedOrders = 0,
    this.rtoOrders = 0,
    this.cancelledOrders = 0,
    this.salesPaid = 0,
    this.returnedValue = 0,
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
      sales: _d(s['sales']),
      payout: _d(s['payout']),
      profit: _d(s['profit']),
      byProduct: [
        for (final p in _list(j['by_product'])) ProductProfit.fromJson(p),
      ],
      chargesWaiting: _i(s['charges_waiting']),
      uncostedProducts: _i(s['uncosted_products']),
      uncostedOrders: _i(s['uncosted_orders']),
      returnedOrders: _i(s['returned_orders']),
      soldOrders: _i(s['sold_orders']),
      deliveredOrders: s['delivered_orders'] == null
          ? _i(s['sold_orders'])
          : _i(s['delivered_orders']),
      shippedOrders: _i(s['shipped_orders']),
      rtoOrders: _i(s['rto_orders']),
      cancelledOrders: _i(s['cancelled_orders']),
      salesPaid: _d(s['sales_paid']),
      returnedValue: _d(s['returned_value']),
      breakdown: [
        for (final b in _list(j['breakdown']))
          ExpenseSlice(
            '${b['name']}',
            '${b['kind']}',
            _d(b['amount']),
            products: [
              for (final p in _list(b['products'])) SliceProduct.fromJson(p),
            ],
          ),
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

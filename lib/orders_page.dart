import 'package:flutter/cupertino.dart';
import 'package:hive/hive.dart';
import 'order_tracking_page.dart';

class OrdersPage extends StatefulWidget {
  final List<Map<String, dynamic>> orders;
  final bool isDark;

  const OrdersPage({
    super.key,
    required this.orders,
    required this.isDark,
  });

  @override
  State<OrdersPage> createState() => _OrdersPageState();
}

class _OrdersPageState extends State<OrdersPage> {
  final box = Hive.box("shoestore_db");

  bool _isOrderReceived(String orderId) {
    return box.get('order_received_$orderId', defaultValue: false);
  }

  String _getOrderStatus(String orderId, String defaultStatus) {
    final savedStatus = box.get('order_status_$orderId');
    return savedStatus ?? defaultStatus;
  }

  void _markOrderReceived(String orderId) {
    showCupertinoDialog(
      context: context,
      builder: (context) => CupertinoAlertDialog(
        title: Text('Confirm Order Received'),
        content: Text('Have you received your order?'),
        actions: [
          CupertinoDialogAction(
            child: Text('Cancel'),
            onPressed: () => Navigator.pop(context),
          ),
          CupertinoDialogAction(
            isDefaultAction: true,
            child: Text('Yes, Received'),
            onPressed: () {
              Navigator.pop(context);
              setState(() {
                box.put('order_received_$orderId', true);
              });

              showCupertinoDialog(
                context: context,
                builder: (context) => CupertinoAlertDialog(
                  title: Text('Thank You! 🎉'),
                  content: Text('Your order has been marked as received. We hope you enjoy your purchase!'),
                  actions: [
                    CupertinoDialogAction(
                      child: Text('OK'),
                      onPressed: () => Navigator.pop(context),
                    ),
                  ],
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  String _formatDate(DateTime date) {
    final months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
    final hour = date.hour > 12 ? date.hour - 12 : (date.hour == 0 ? 12 : date.hour);
    final period = date.hour >= 12 ? 'PM' : 'AM';
    return '${months[date.month - 1]} ${date.day}, ${date.year} • ${hour.toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')} $period';
  }

  String _formatDateShort(DateTime date) {
    final months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
    return '${months[date.month - 1]} ${date.day}, ${date.year}';
  }

  String _getStatusIcon(String status, bool isReceived) {
    if (isReceived) return '✅';
    switch (status) {
      case 'Processing':
        return '⏳';
      case 'Shipped':
        return '🚚';
      case 'Delivered':
      case 'Delivered ✅':
        return '📦';
      default:
        return '📦';
    }
  }

  Color _getStatusColor(String status, bool isReceived) {
    if (isReceived) return Color(0xFF34C759);

    if (status.contains('Delivered')) return Color(0xFF34C759);

    switch (status) {
      case 'Processing':
        return Color(0xFFFF9500);
      case 'Shipped':
        return Color(0xFF007AFF);
      default:
        return CupertinoColors.systemGrey;
    }
  }

  String _getDisplayStatus(String status, bool isReceived) {
    if (isReceived) return 'Received';
    if (status.contains('Delivered')) return 'Delivered';
    return status;
  }

  // ✅ FIXED: Load actual order from Hive and ensure orderId is preserved exactly
  Map<String, dynamic> _getOrderFromHive(String orderId) {
    print('🔍 _getOrderFromHive called with orderId: $orderId');

    final orderHistory = box.get("orderHistory", defaultValue: []);
    final orders = (orderHistory as List).map((o) => Map<String, dynamic>.from(o as Map)).toList();

    final order = orders.firstWhere(
          (o) => o['orderId'] == orderId,
      orElse: () => {}, // Return empty if not found
    );

    if (order.isEmpty) {
      print('⚠️ Order not found in Hive for orderId: $orderId');
      return {};
    }

    print('✅ Found order in Hive: ${order['orderId']}');
    print('✅ Checking for assigned rider: assigned_rider_${order['orderId']}');

    // Verify rider assignment exists
    final savedRiderId = box.get('assigned_rider_${order['orderId']}');
    if (savedRiderId != null) {
      print('✅ Rider already assigned: $savedRiderId');
    } else {
      print('⚠️ No rider assigned yet for this order');
    }

    // Convert date strings back to DateTime objects for tracking page
    if (order['date'] is String) {
      order['date'] = DateTime.parse(order['date'] as String);
    }
    if (order['estimatedDelivery'] is String) {
      order['estimatedDelivery'] = DateTime.parse(order['estimatedDelivery'] as String);
    }

    return order;
  }

  @override
  Widget build(BuildContext context) {
    return CupertinoPageScaffold(
      backgroundColor: widget.isDark ? Color(0xFF000000) : CupertinoColors.white,
      child: Container(
        decoration: widget.isDark
            ? BoxDecoration(
          gradient: LinearGradient(
            colors: [
              Color(0xFF000000),
              Color(0xFF1C1C1E),
              Color(0xFF000000),
            ],
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
          ),
        )
            : null,
        child: SafeArea(
          child: widget.orders.isEmpty
              ? Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  '📦',
                  style: TextStyle(fontSize: 80),
                ),
                SizedBox(height: 20),
                Text(
                  'No Orders Yet',
                  style: TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.w700,
                    color: widget.isDark ? CupertinoColors.white : CupertinoColors.black,
                  ),
                ),
                SizedBox(height: 10),
                Text(
                  'Your order history will appear here',
                  style: TextStyle(
                    fontSize: 14,
                    color: CupertinoColors.systemGrey2,
                  ),
                ),
              ],
            ),
          )
              : CustomScrollView(
            slivers: [
              SliverToBoxAdapter(
                child: Padding(
                  padding: EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      ShaderMask(
                        shaderCallback: (bounds) => LinearGradient(
                          colors: widget.isDark
                              ? [CupertinoColors.white, Color(0xFFAAAAAA)]
                              : [CupertinoColors.black, Color(0xFF555555)],
                        ).createShader(bounds),
                        child: Text(
                          'MY ORDERS',
                          style: TextStyle(
                            fontSize: 36,
                            fontWeight: FontWeight.w900,
                            color: CupertinoColors.white,
                            letterSpacing: 2,
                          ),
                        ),
                      ),
                      SizedBox(height: 5),
                      Text(
                        '${widget.orders.length} ${widget.orders.length == 1 ? 'order' : 'orders'}',
                        style: TextStyle(
                          fontSize: 14,
                          color: CupertinoColors.systemGrey,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              SliverList(
                delegate: SliverChildBuilderDelegate(
                      (context, index) {
                    final order = widget.orders[index];
                    return Padding(
                      padding: EdgeInsets.fromLTRB(20, 0, 20, 20),
                      child: _buildOrderCard(context, order),
                    );
                  },
                  childCount: widget.orders.length,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildOrderCard(BuildContext context, Map<String, dynamic> order) {
    final orderId = order['orderId'];
    final isReceived = _isOrderReceived(orderId);
    final currentStatus = _getOrderStatus(orderId, order['status']);
    final isDelivered = currentStatus.contains('Delivered');

    return GestureDetector(
      onTap: () => _showOrderDetails(context, order),
      child: Container(
        padding: EdgeInsets.all(20),
        decoration: BoxDecoration(
          gradient: widget.isDark
              ? LinearGradient(
            colors: [Color(0xFF1C1C1E), Color(0xFF2C2C2E)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          )
              : null,
          color: widget.isDark ? null : CupertinoColors.systemGrey6,
          borderRadius: BorderRadius.circular(20),
          boxShadow: widget.isDark
              ? [BoxShadow(color: CupertinoColors.black.withOpacity(0.5), blurRadius: 15, offset: Offset(0, 8))]
              : null,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(order['orderId'],
                        style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            color: widget.isDark ? CupertinoColors.white : CupertinoColors.black)),
                    SizedBox(height: 4),
                    Text(_formatDate(order['date']),
                        style: TextStyle(fontSize: 12, color: CupertinoColors.systemGrey)),
                  ],
                ),
                Container(
                  padding: EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(colors: [
                      _getStatusColor(currentStatus, isReceived),
                      _getStatusColor(currentStatus, isReceived).withOpacity(0.7),
                    ]),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    children: [
                      Text(_getStatusIcon(currentStatus, isReceived), style: TextStyle(fontSize: 14)),
                      SizedBox(width: 4),
                      Text(_getDisplayStatus(currentStatus, isReceived),
                          style: TextStyle(
                              fontSize: 12, fontWeight: FontWeight.w600, color: CupertinoColors.white)),
                    ],
                  ),
                ),
              ],
            ),

            SizedBox(height: 16),
            Container(
              height: 1,
              decoration: BoxDecoration(
                gradient: LinearGradient(colors: [
                  CupertinoColors.systemGrey.withOpacity(0.2),
                  CupertinoColors.systemGrey.withOpacity(0.05),
                ]),
              ),
            ),
            SizedBox(height: 16),

            Text(
              '${order['items'].length} ${order['items'].length == 1 ? 'item' : 'items'}',
              style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: CupertinoColors.systemGrey),
            ),
            SizedBox(height: 12),

            ...order['items'].take(2).map<Widget>((item) {
              return Padding(
                padding: EdgeInsets.only(bottom: 8),
                child: Row(
                  children: [
                    Container(
                      width: 50,
                      height: 50,
                      decoration: BoxDecoration(
                        gradient: widget.isDark ? LinearGradient(colors: [Color(0xFF2C2C2E), Color(0xFF3C3C3E)]) : null,
                        color: widget.isDark ? null : CupertinoColors.white,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Center(
                        child: Image.network(
                          item['image'],
                          height: 40,
                          fit: BoxFit.contain,
                          errorBuilder: (context, error, stackTrace) =>
                              Icon(CupertinoIcons.photo, size: 25, color: CupertinoColors.systemGrey),
                        ),
                      ),
                    ),
                    SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(item['name'],
                              style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w600,
                                  color: widget.isDark ? CupertinoColors.white : CupertinoColors.black),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis),
                          Text('Size ${item['selectedSize']} • ${item['selectedColor']} • Qty ${item['quantity']}',
                              style: TextStyle(fontSize: 12, color: CupertinoColors.systemGrey)),
                        ],
                      ),
                    ),
                  ],
                ),
              );
            }).toList(),

            if (order['items'].length > 2)
              Padding(
                padding: EdgeInsets.only(top: 8),
                child: Text('+${order['items'].length - 2} more items',
                    style: TextStyle(fontSize: 12, color: CupertinoColors.systemGrey)),
              ),

            SizedBox(height: 16),
            Container(
              height: 1,
              decoration: BoxDecoration(
                gradient: LinearGradient(colors: [
                  CupertinoColors.systemGrey.withOpacity(0.2),
                  CupertinoColors.systemGrey.withOpacity(0.05),
                ]),
              ),
            ),
            SizedBox(height: 16),

            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('TOTAL',
                        style: TextStyle(
                            fontSize: 10, fontWeight: FontWeight.w700, letterSpacing: 1, color: CupertinoColors.systemGrey)),
                    SizedBox(height: 4),
                    Text('₱${order['total']}',
                        style: TextStyle(
                            fontSize: 24,
                            fontWeight: FontWeight.w900,
                            color: widget.isDark ? CupertinoColors.white : CupertinoColors.black)),
                  ],
                ),
                // Show Order Received button if delivered but not received
                if (isDelivered && !isReceived)
                  CupertinoButton(
                    padding: EdgeInsets.zero,
                    onPressed: () => _markOrderReceived(orderId),
                    child: Container(
                      padding: EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: [Color(0xFF34C759), Color(0xFF30D158)],
                        ),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Row(
                        children: [
                          Icon(CupertinoIcons.check_mark_circled,
                              size: 14,
                              color: CupertinoColors.white),
                          SizedBox(width: 6),
                          Text('Received',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                color: CupertinoColors.white,
                              )),
                        ],
                      ),
                    ),
                  )
                else
                // Track Order button for non-delivered or received orders
                  CupertinoButton(
                    padding: EdgeInsets.zero,
                    onPressed: () {
                      // ✅ FIX: Use the orderId from THIS order object directly
                      // Don't reload from Hive here, just pass the existing order
                      print('');
                      print('🔍 ORDERS PAGE (Card): Track button pressed');
                      print('🔍 Using orderId from current order: ${order['orderId']}');
                      print('');

                      Navigator.push(
                        context,
                        CupertinoPageRoute(
                          builder: (context) => OrderTrackingPage(
                            order: order,  // ✅ Use the order directly from widget.orders
                            isDark: widget.isDark,
                          ),
                        ),
                      ).then((_) {
                        // Refresh the page when returning from tracking
                        setState(() {});
                      });
                    },
                    child: Container(
                      padding: EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: widget.isDark
                              ? [CupertinoColors.white, Color(0xFFDDDDDD)]
                              : [CupertinoColors.black, Color(0xFF333333)],
                        ),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Row(
                        children: [
                          Icon(CupertinoIcons.location_fill,
                              size: 14,
                              color: widget.isDark ? CupertinoColors.black : CupertinoColors.white),
                          SizedBox(width: 6),
                          Text('Track',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                color: widget.isDark ? CupertinoColors.black : CupertinoColors.white,
                              )),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  void _showOrderDetails(BuildContext context, Map<String, dynamic> order) {
    final orderId = order['orderId'];
    final isReceived = _isOrderReceived(orderId);
    final currentStatus = _getOrderStatus(orderId, order['status']);
    final isDelivered = currentStatus.contains('Delivered');

    showCupertinoModalPopup(
      context: context,
      builder: (context) => Container(
        height: MediaQuery.of(context).size.height * 0.85,
        decoration: BoxDecoration(
          gradient: widget.isDark
              ? LinearGradient(
            colors: [Color(0xFF1C1C1E), Color(0xFF2C2C2E)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          )
              : null,
          color: widget.isDark ? null : CupertinoColors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(30)),
        ),
        child: SafeArea(
          child: Column(
            children: [
              Container(
                margin: EdgeInsets.only(top: 12, bottom: 20),
                width: 40,
                height: 4,
                decoration: BoxDecoration(color: CupertinoColors.systemGrey, borderRadius: BorderRadius.circular(2)),
              ),
              Expanded(
                child: ListView(
                  padding: EdgeInsets.symmetric(horizontal: 24),
                  children: [
                    Text('Order Details',
                        style: TextStyle(
                            fontSize: 28,
                            fontWeight: FontWeight.w900,
                            color: widget.isDark ? CupertinoColors.white : CupertinoColors.black)),
                    SizedBox(height: 8),
                    Text(order['orderId'],
                        style: TextStyle(fontSize: 14, color: CupertinoColors.systemGrey)),
                    SizedBox(height: 24),

                    // Track Order prominent button
                    CupertinoButton(
                      padding: EdgeInsets.zero,
                      onPressed: () {
                        // ✅ FIX: Use the order directly, don't reload from Hive
                        print('');
                        print('🔍 ORDER DETAILS: Track My Order button pressed');
                        print('🔍 Using orderId from current order: ${order['orderId']}');
                        print('');

                        Navigator.pop(context);
                        Navigator.push(
                          context,
                          CupertinoPageRoute(
                            builder: (context) => OrderTrackingPage(
                              order: order,  // ✅ Use order directly from the modal
                              isDark: widget.isDark,
                            ),
                          ),
                        ).then((_) {
                          setState(() {});
                        });
                      },
                      child: Container(
                        width: double.infinity,
                        padding: EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            colors: [Color(0xFF34C759), Color(0xFF30D158)],
                          ),
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(CupertinoIcons.location_fill,
                                color: CupertinoColors.white, size: 20),
                            SizedBox(width: 10),
                            Text('Track My Order',
                                style: TextStyle(
                                    color: CupertinoColors.white,
                                    fontSize: 16,
                                    fontWeight: FontWeight.w900,
                                    letterSpacing: 1)),
                          ],
                        ),
                      ),
                    ),
                    SizedBox(height: 24),

                    Container(
                      padding: EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: [
                            _getStatusColor(currentStatus, isReceived).withOpacity(0.2),
                            _getStatusColor(currentStatus, isReceived).withOpacity(0.05),
                          ],
                        ),
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Text(_getStatusIcon(currentStatus, isReceived),
                                  style: TextStyle(fontSize: 24)),
                              SizedBox(width: 12),
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(_getDisplayStatus(currentStatus, isReceived),
                                      style: TextStyle(
                                          fontSize: 18,
                                          fontWeight: FontWeight.w700,
                                          color: _getStatusColor(currentStatus, isReceived))),
                                  Text(
                                      isReceived ? 'Confirmed by you' : 'Expected: ${_formatDateShort(order['estimatedDelivery'])}',
                                      style: TextStyle(
                                          fontSize: 12, color: CupertinoColors.systemGrey)),
                                ],
                              ),
                            ],
                          ),
                          SizedBox(height: 16),
                          Text('Tracking Number',
                              style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: CupertinoColors.systemGrey)),
                          SizedBox(height: 4),
                          Text(order['trackingNumber'],
                              style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w700,
                                  color: widget.isDark ? CupertinoColors.white : CupertinoColors.black)),
                        ],
                      ),
                    ),

                    // Order Received button in details modal
                    if (isDelivered && !isReceived) ...[
                      SizedBox(height: 20),
                      CupertinoButton(
                        padding: EdgeInsets.zero,
                        onPressed: () {
                          Navigator.pop(context);
                          _markOrderReceived(orderId);
                        },
                        child: Container(
                          width: double.infinity,
                          padding: EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              colors: [Color(0xFF34C759), Color(0xFF30D158)],
                            ),
                            borderRadius: BorderRadius.circular(16),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(CupertinoIcons.check_mark_circled_solid,
                                  color: CupertinoColors.white, size: 20),
                              SizedBox(width: 10),
                              Text('Confirm Order Received',
                                  style: TextStyle(
                                      color: CupertinoColors.white,
                                      fontSize: 16,
                                      fontWeight: FontWeight.w900,
                                      letterSpacing: 1)),
                            ],
                          ),
                        ),
                      ),
                    ],

                    SizedBox(height: 24),

                    Text('SHIPPING ADDRESS',
                        style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 1,
                            color: CupertinoColors.systemGrey)),
                    SizedBox(height: 12),
                    Container(
                      padding: EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        gradient: widget.isDark
                            ? LinearGradient(colors: [Color(0xFF2C2C2E), Color(0xFF3C3C3E)])
                            : null,
                        color: widget.isDark ? null : CupertinoColors.systemGrey6,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Row(
                        children: [
                          Icon(CupertinoIcons.location_fill,
                              color: Color(0xFF34C759), size: 20),
                          SizedBox(width: 12),
                          Expanded(
                            child: Text(order['shippingAddress'],
                                style: TextStyle(
                                    fontSize: 14,
                                    color: widget.isDark ? CupertinoColors.white : CupertinoColors.black)),
                          ),
                        ],
                      ),
                    ),
                    SizedBox(height: 24),

                    Text('ITEMS (${order['items'].length})',
                        style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 1,
                            color: CupertinoColors.systemGrey)),
                    SizedBox(height: 12),

                    ...order['items'].map<Widget>((item) {
                      return Container(
                        margin: EdgeInsets.only(bottom: 12),
                        padding: EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          gradient: widget.isDark
                              ? LinearGradient(colors: [Color(0xFF2C2C2E), Color(0xFF3C3C3E)])
                              : null,
                          color: widget.isDark ? null : CupertinoColors.systemGrey6,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: 60,
                              height: 60,
                              decoration: BoxDecoration(
                                gradient: widget.isDark
                                    ? LinearGradient(colors: [Color(0xFF3C3C3E), Color(0xFF4C4C4E)])
                                    : null,
                                color: widget.isDark ? null : CupertinoColors.white,
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Center(
                                child: Image.network(item['image'],
                                    height: 50,
                                    fit: BoxFit.contain,
                                    errorBuilder: (_, __, ___) =>
                                        Icon(CupertinoIcons.photo, size: 30, color: CupertinoColors.systemGrey)),
                              ),
                            ),
                            SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(item['name'],
                                      style: TextStyle(
                                          fontSize: 14,
                                          fontWeight: FontWeight.w700,
                                          color: widget.isDark ? CupertinoColors.white : CupertinoColors.black)),
                                  SizedBox(height: 4),
                                  Text('Size ${item['selectedSize']} • ${item['selectedColor']}',
                                      style: TextStyle(fontSize: 12, color: CupertinoColors.systemGrey)),
                                  SizedBox(height: 4),
                                  Text('₱${item['price']} × ${item['quantity']}',
                                      style: TextStyle(
                                          fontSize: 14,
                                          fontWeight: FontWeight.w600,
                                          color: widget.isDark ? CupertinoColors.white : CupertinoColors.black)),
                                ],
                              ),
                            ),
                          ],
                        ),
                      );
                    }).toList(),

                    SizedBox(height: 24),
                    Container(
                      padding: EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        gradient: widget.isDark
                            ? LinearGradient(colors: [Color(0xFF2C2C2E), Color(0xFF3C3C3E)])
                            : null,
                        color: widget.isDark ? null : CupertinoColors.systemGrey6,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text('TOTAL',
                              style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: 1,
                                  color: CupertinoColors.systemGrey)),
                          Text('₱${order['total']}',
                              style: TextStyle(
                                  fontSize: 28,
                                  fontWeight: FontWeight.w900,
                                  color: widget.isDark ? CupertinoColors.white : CupertinoColors.black)),
                        ],
                      ),
                    ),
                    SizedBox(height: 40),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
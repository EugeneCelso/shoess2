import 'dart:async';
import 'dart:convert';
import 'package:flutter/cupertino.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:http/http.dart' as http;
import 'package:hive/hive.dart';

// ─────────────────────────────────────────────────────────────────
// Rider Model with JPG Asset Support
// ─────────────────────────────────────────────────────────────────
class DeliveryRider {
  final String id;
  final String name;
  final String photoAsset;
  final String phone;
  final String vehicleType;
  final String vehiclePlate;
  final double rating;
  final int deliveries;

  DeliveryRider({
    required this.id,
    required this.name,
    required this.photoAsset,
    required this.phone,
    required this.vehicleType,
    required this.vehiclePlate,
    required this.rating,
    required this.deliveries,
  });
}

// ─────────────────────────────────────────────────────────────────
// Multiple Different Riders Database with JPG Assets
// ─────────────────────────────────────────────────────────────────
class RiderDatabase {
  static final List<DeliveryRider> riders = [
    DeliveryRider(
      id: 'rider_001',
      name: 'Jhonllyod Cobre',
      photoAsset: 'assets/llyod.jpg',
      phone: '+63 917 123 4567',
      vehicleType: 'Motorcycle',
      vehiclePlate: 'ABC-1234',
      rating: 4.9,
      deliveries: 1247,
    ),
    DeliveryRider(
      id: 'rider_002',
      name: 'Justhin Lee Payawal',
      photoAsset: 'assets/lee.jpg',
      phone: '+63 917 234 5678',
      vehicleType: 'Motorcycle',
      vehiclePlate: 'XYZ-5678',
      rating: 4.8,
      deliveries: 892,
    ),
    DeliveryRider(
      id: 'rider_003',
      name: 'Aaron Marin',
      photoAsset: 'assets/ron.jpg',
      phone: '+63 917 345 6789',
      vehicleType: 'Motorcycle',
      vehiclePlate: 'DEF-9012',
      rating: 4.7,
      deliveries: 756,
    ),
    DeliveryRider(
      id: 'rider_004',
      name: 'Eugene Celso',
      photoAsset: 'assets/jin.jpg',
      phone: '+63 917 456 7890',
      vehicleType: 'Motorcycle',
      vehiclePlate: 'GHI-3456',
      rating: 4.6,
      deliveries: 634,
    ),
    DeliveryRider(
      id: 'rider_005',
      name: 'Andrei Dela Cruz',
      photoAsset: 'assets/img.png',
      phone: '+63 917 567 8901',
      vehicleType: 'Motorcycle',
      vehiclePlate: 'JKL-7890',
      rating: 4.9,
      deliveries: 1156,
    ),
    DeliveryRider(
      id: 'rider_006',
      name: 'Franco Florence',
      photoAsset: 'assets/img_1.png',
      phone: '+63 917 567 8901',
      vehicleType: 'Motorcycle',
      vehiclePlate: 'JKL-7890',
      rating: 4.9,
      deliveries: 1156,
    ),
  ];

  // Use orderId as seed for consistent rider assignment
  static DeliveryRider getRandomRider({String? orderId}) {
    if (orderId != null) {
      // Use orderId hash as seed for consistent selection
      final seed = orderId.hashCode.abs();
      return riders[seed % riders.length];
    }
    final random = DateTime.now().millisecondsSinceEpoch;
    return riders[random % riders.length];
  }

  static DeliveryRider getRiderById(String id) {
    return riders.firstWhere(
          (rider) => rider.id == id,
      orElse: () => riders.first,
    );
  }
}

// ─────────────────────────────────────────────────────────────────
// Background Delivery Service (Singleton)
// ─────────────────────────────────────────────────────────────────
class DeliveryService {
  static final DeliveryService _instance = DeliveryService._internal();
  factory DeliveryService() => _instance;
  DeliveryService._internal();

  final Map<String, Timer> _activeDeliveries = {};
  final box = Hive.box("shoestore_db");

  void startDelivery(String orderId, List<LatLng> routePoints) {
    // Don't start if already running
    if (_activeDeliveries.containsKey(orderId)) {
      print('⚠️ Delivery already running for $orderId');
      return;
    }

    // Load current progress
    int currentIndex = box.get('rider_path_index_$orderId', defaultValue: 0);

    // Check if delivery is already complete
    if (currentIndex >= routePoints.length - 1) {
      print('✅ Delivery already complete for $orderId');
      return;
    }

    print('🚀 Starting background delivery for $orderId at index $currentIndex');

    _activeDeliveries[orderId] = Timer.periodic(
      const Duration(milliseconds: 200),
          (timer) {
        currentIndex = box.get('rider_path_index_$orderId', defaultValue: 0);

        if (currentIndex >= routePoints.length - 1) {
          timer.cancel();
          _activeDeliveries.remove(orderId);

          // Mark as delivered
          box.put('order_status_$orderId', 'Delivered ✅');
          final history = box.get('status_history_$orderId', defaultValue: <String>[]);
          if (!history.contains('Delivered ✅')) {
            history.add('Delivered ✅');
            box.put('status_history_$orderId', history);
          }

          // Update order history
          _updateOrderHistory(orderId, 'Delivered ✅');

          print('✅ Delivery complete for $orderId');
          return;
        }

        // Increment position
        currentIndex++;
        final newPosition = routePoints[currentIndex];
        final travelledPoints = routePoints.sublist(0, currentIndex + 1);

        // Save progress
        box.put('rider_path_index_$orderId', currentIndex);

        final riderPosJson = jsonEncode({
          'lat': newPosition.latitude,
          'lng': newPosition.longitude,
        });
        box.put('rider_position_$orderId', riderPosJson);

        final travelledJson = jsonEncode(
          travelledPoints.map((p) => {'lat': p.latitude, 'lng': p.longitude}).toList(),
        );
        box.put('travelled_points_$orderId', travelledJson);
      },
    );
  }

  void stopDelivery(String orderId) {
    _activeDeliveries[orderId]?.cancel();
    _activeDeliveries.remove(orderId);
    print('🛑 Stopped delivery for $orderId');
  }

  void _updateOrderHistory(String orderId, String status) {
    final orderHistory = box.get("orderHistory");
    if (orderHistory != null) {
      final orders = (orderHistory as List)
          .map((order) => Map<String, dynamic>.from(order as Map))
          .toList();

      final orderIndex = orders.indexWhere((o) => o['orderId'] == orderId);
      if (orderIndex != -1) {
        orders[orderIndex]['status'] = status;
        box.put("orderHistory", orders);
      }
    }
  }

  bool isDeliveryActive(String orderId) {
    return _activeDeliveries.containsKey(orderId);
  }
}

// ─────────────────────────────────────────────────────────────────
// Order Tracking Page
// ─────────────────────────────────────────────────────────────────
class OrderTrackingPage extends StatefulWidget {
  final Map<String, dynamic> order;
  final bool isDark;

  const OrderTrackingPage({
    super.key,
    required this.order,
    required this.isDark,
  });

  @override
  State<OrderTrackingPage> createState() => _OrderTrackingPageState();
}

class _OrderTrackingPageState extends State<OrderTrackingPage> {
  final MapController _mapController = MapController();
  final box = Hive.box("shoestore_db");
  final _deliveryService = DeliveryService();

  static const LatLng _storeLocation = LatLng(15.0939, 120.7696);

  LatLng _deliveryLocation = const LatLng(15.0850, 120.7720);
  bool _locationPinned = false;

  LatLng _riderPosition = _storeLocation;
  List<LatLng> _routePoints = [];
  List<LatLng> _travelledPoints = [];
  int _riderPathIndex = 0;
  Timer? _uiUpdateTimer;
  Timer? _statusTimer;
  bool _isComputingRoute = false;

  late DeliveryRider _assignedRider;

  String _deliveryStatus = 'Order Confirmed';
  List<String> _statusHistory = [];
  bool _orderReceived = false;

  @override
  void initState() {
    super.initState();
    print('📍 TRACKING PAGE INIT: orderId = ${widget.order['orderId']}');
    _loadOrAssignRider();
    _loadOrderData();
    if (_deliveryStatus == 'Order Confirmed') {
      _startStatusTimer();
    }

    // Start UI update timer to refresh the page with latest data
    _uiUpdateTimer = Timer.periodic(const Duration(milliseconds: 500), (_) {
      if (mounted) {
        _refreshUIFromHive();
      }
    });
  }

  @override
  void dispose() {
    _uiUpdateTimer?.cancel();
    _statusTimer?.cancel();
    // DON'T stop the background delivery service on dispose
    super.dispose();
  }

  // Refresh UI with latest data from Hive (for background updates)
  void _refreshUIFromHive() {
    final orderId = widget.order['orderId'];

    final savedPathIndex = box.get('rider_path_index_$orderId');
    final savedRiderPosJson = box.get('rider_position_$orderId');
    final savedTravelledJson = box.get('travelled_points_$orderId');
    final savedStatus = box.get('order_status_$orderId');

    bool needsUpdate = false;

    if (savedPathIndex != null && savedPathIndex != _riderPathIndex) {
      _riderPathIndex = savedPathIndex;
      needsUpdate = true;
    }

    if (savedRiderPosJson != null) {
      try {
        final posMap = jsonDecode(savedRiderPosJson);
        final newPos = LatLng(posMap['lat'], posMap['lng']);
        if (newPos.latitude != _riderPosition.latitude ||
            newPos.longitude != _riderPosition.longitude) {
          _riderPosition = newPos;
          needsUpdate = true;
        }
      } catch (_) {}
    }

    if (savedTravelledJson != null) {
      try {
        final travelledList = jsonDecode(savedTravelledJson) as List;
        final newTravelled = travelledList
            .map((point) => LatLng(point['lat'], point['lng']))
            .toList();
        if (newTravelled.length != _travelledPoints.length) {
          _travelledPoints = newTravelled;
          needsUpdate = true;
        }
      } catch (_) {}
    }

    if (savedStatus != null && savedStatus != _deliveryStatus) {
      _deliveryStatus = savedStatus;
      needsUpdate = true;
    }

    if (needsUpdate) {
      setState(() {});
    }
  }

  // ✅ FIXED: Load rider ONLY - never assign here
  void _loadOrAssignRider() {
    final orderId = widget.order['orderId'];
    print('🔍 TRACKING PAGE: Looking for rider for orderId = $orderId');

    // Check for saved rider - this MUST exist because cart_page assigns it
    final savedRiderId = box.get('assigned_rider_$orderId');
    print('🔍 TRACKING PAGE: Found savedRiderId in Hive = $savedRiderId');

    if (savedRiderId != null) {
      // Load existing rider
      _assignedRider = RiderDatabase.getRiderById(savedRiderId);
      print('✅ TRACKING PAGE: Loaded assigned rider: ${_assignedRider.name} (${_assignedRider.id}) for order $orderId');
    } else {
      // ⚠️ This should NEVER happen if cart_page did its job
      // But as a fallback, use a consistent rider based on orderId
      print('⚠️ WARNING: No rider assigned for order $orderId - using fallback');
      _assignedRider = RiderDatabase.getRandomRider(orderId: orderId);
      box.put('assigned_rider_$orderId', _assignedRider.id);
      print('⚠️ Fallback rider assigned: ${_assignedRider.name} (${_assignedRider.id})');
    }
  }

  // ── Load all order data from Hive ─────────────────────────────
  void _loadOrderData() {
    final orderId = widget.order['orderId'];

    // Load status
    final savedStatus = box.get('order_status_$orderId');
    if (savedStatus != null) {
      _deliveryStatus = savedStatus;
    }

    // Load status history
    final savedHistory = box.get('status_history_$orderId');
    if (savedHistory != null && savedHistory is List) {
      _statusHistory = savedHistory.cast<String>();
    } else {
      // Initialize with single "Order Confirmed" only if no history exists
      _statusHistory = ['Order Confirmed'];
      box.put('status_history_$orderId', _statusHistory);
    }

    // Load order received flag
    if (_deliveryStatus == 'Delivered ✅') {
      _orderReceived = box.get('order_received_$orderId', defaultValue: false);
    }

    // Load delivery location
    final savedLocationJson = box.get('delivery_location_$orderId');
    if (savedLocationJson != null) {
      try {
        final locationMap = jsonDecode(savedLocationJson);
        setState(() {
          _deliveryLocation = LatLng(
            locationMap['latitude'],
            locationMap['longitude'],
          );
          _locationPinned = true;
        });
      } catch (e) {
        print('Error loading saved location: $e');
      }
    }

    // Load route points
    final savedRouteJson = box.get('route_points_$orderId');
    if (savedRouteJson != null) {
      try {
        final routeList = jsonDecode(savedRouteJson) as List;
        setState(() {
          _routePoints = routeList
              .map((point) => LatLng(point['lat'], point['lng']))
              .toList();
        });

        // Resume background delivery if route exists and not complete
        if (_routePoints.isNotEmpty &&
            _deliveryStatus == 'Delivery is on the way' &&
            !_deliveryService.isDeliveryActive(orderId)) {
          print('🔄 Resuming background delivery for $orderId');
          _deliveryService.startDelivery(orderId, _routePoints);
        }
      } catch (e) {
        print('Error loading saved route: $e');
      }
    }

    // Load travelled points
    final savedTravelledJson = box.get('travelled_points_$orderId');
    if (savedTravelledJson != null) {
      try {
        final travelledList = jsonDecode(savedTravelledJson) as List;
        setState(() {
          _travelledPoints = travelledList
              .map((point) => LatLng(point['lat'], point['lng']))
              .toList();
        });
      } catch (e) {
        print('Error loading travelled points: $e');
      }
    }

    // Load rider path index
    final savedPathIndex = box.get('rider_path_index_$orderId');
    if (savedPathIndex != null) {
      setState(() {
        _riderPathIndex = savedPathIndex;
      });
    }

    // Load rider position
    final savedRiderPosJson = box.get('rider_position_$orderId');
    if (savedRiderPosJson != null) {
      try {
        final posMap = jsonDecode(savedRiderPosJson);
        setState(() {
          _riderPosition = LatLng(posMap['lat'], posMap['lng']);
        });
      } catch (e) {
        print('Error loading rider position: $e');
      }
    }

    // If already delivered and received, show 100% progress
    if (_deliveryStatus == 'Delivered ✅' && _orderReceived) {
      if (_routePoints.isNotEmpty) {
        setState(() {
          _riderPathIndex = _routePoints.length - 1;
          _riderPosition = _routePoints.last;
          _travelledPoints = _routePoints;
        });
      }
    }
  }

  // ── Save all data to Hive ─────────────────────────────────────
  void _saveAllData() {
    final orderId = widget.order['orderId'];

    // Save status and history
    box.put('order_status_$orderId', _deliveryStatus);
    box.put('status_history_$orderId', _statusHistory);

    // Save delivery location
    _saveDeliveryLocation(_deliveryLocation);

    // Save route points
    if (_routePoints.isNotEmpty) {
      final routeJson = jsonEncode(
        _routePoints.map((p) => {'lat': p.latitude, 'lng': p.longitude}).toList(),
      );
      box.put('route_points_$orderId', routeJson);
    }

    // Update order history
    final orderHistory = box.get("orderHistory");
    if (orderHistory != null) {
      final orders = (orderHistory as List)
          .map((order) => Map<String, dynamic>.from(order as Map))
          .toList();

      final orderIndex = orders.indexWhere((o) => o['orderId'] == orderId);
      if (orderIndex != -1) {
        orders[orderIndex]['status'] = _deliveryStatus;
        box.put("orderHistory", orders);
      }
    }
  }

  void _saveDeliveryLocation(LatLng location) {
    final orderId = widget.order['orderId'];
    final locationJson = jsonEncode({
      'latitude': location.latitude,
      'longitude': location.longitude,
    });
    box.put('delivery_location_$orderId', locationJson);
  }

  void _markOrderReceived() {
    showCupertinoDialog(
      context: context,
      builder: (context) => CupertinoAlertDialog(
        title: const Text('Confirm Order Received'),
        content: const Text('Have you received your order?'),
        actions: [
          CupertinoDialogAction(
            child: const Text('Cancel'),
            onPressed: () => Navigator.pop(context),
          ),
          CupertinoDialogAction(
            isDefaultAction: true,
            child: const Text('Yes, Received'),
            onPressed: () {
              Navigator.pop(context);
              setState(() {
                _orderReceived = true;
              });
              final orderId = widget.order['orderId'];
              box.put('order_received_$orderId', true);
              _saveAllData();

              // Stop background delivery
              _deliveryService.stopDelivery(orderId);

              showCupertinoDialog(
                context: context,
                builder: (context) => CupertinoAlertDialog(
                  title: const Text('Thank You! 🎉'),
                  content: const Text('Your order has been marked as received.'),
                  actions: [
                    CupertinoDialogAction(
                      child: const Text('OK'),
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

  void _startStatusTimer() {
    _statusTimer = Timer(const Duration(minutes: 1), () {
      if (!mounted) return;
      setState(() {
        _deliveryStatus = 'Delivery is on the way';
        if (!_statusHistory.contains('Delivery is on the way')) {
          _statusHistory.add('Delivery is on the way');
        }
      });
      _saveAllData();

      if (_locationPinned) _startRiderMovement();
    });
  }

  Future<List<LatLng>> _fetchRoadRoute(LatLng from, LatLng to) async {
    try {
      final url = 'https://router.project-osrm.org/route/v1/driving/'
          '${from.longitude},${from.latitude};${to.longitude},${to.latitude}'
          '?overview=full&geometries=polyline';

      final response = await http.get(Uri.parse(url)).timeout(
        const Duration(seconds: 10),
        onTimeout: () => throw TimeoutException('OSRM API request timed out'),
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        if (data['code'] == 'Ok' && data['routes'].isNotEmpty) {
          final polyline = data['routes'][0]['geometry'];
          return _decodePolyline(polyline);
        }
      }
    } catch (e) {
      print('Route fetch error: $e');
    }

    return [from, to];
  }

  List<LatLng> _decodePolyline(String encoded) {
    List<LatLng> points = [];
    int index = 0, lat = 0, lng = 0;

    while (index < encoded.length) {
      int result = 0, shift = 0;
      int b;
      do {
        b = encoded.codeUnitAt(index++) - 63;
        result |= (b & 0x1f) << shift;
        shift += 5;
      } while (b >= 0x20);
      int dlat = ((result & 1) != 0 ? ~(result >> 1) : (result >> 1));
      lat += dlat;

      result = 0;
      shift = 0;
      do {
        b = encoded.codeUnitAt(index++) - 63;
        result |= (b & 0x1f) << shift;
        shift += 5;
      } while (b >= 0x20);
      int dlng = ((result & 1) != 0 ? ~(result >> 1) : (result >> 1));
      lng += dlng;

      points.add(LatLng(lat / 1e5, lng / 1e5));
    }

    return points;
  }

  List<LatLng> _densifyPath(List<LatLng> path, {double stepDistance = 15.0}) {
    final result = <LatLng>[];
    const distance = Distance();

    for (int i = 0; i < path.length - 1; i++) {
      final a = path[i];
      final b = path[i + 1];
      result.add(a);

      final dist = distance.as(LengthUnit.Meter, a, b);
      final steps = (dist / stepDistance).ceil();

      for (int s = 1; s < steps; s++) {
        final t = s / steps;
        result.add(LatLng(
          a.latitude + (b.latitude - a.latitude) * t,
          a.longitude + (b.longitude - a.longitude) * t,
        ));
      }
    }
    result.add(path.last);

    return result;
  }

  Future<void> _computeRoute() async {
    if (_isComputingRoute) return;

    _isComputingRoute = true;

    if (mounted) {
      showCupertinoDialog(
        context: context,
        builder: (context) => Center(
          child: Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: widget.isDark ? const Color(0xFF1C1C1E) : CupertinoColors.white,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const CupertinoActivityIndicator(),
                const SizedBox(height: 12),
                Text('Calculating route...',
                    style: TextStyle(
                        color: widget.isDark ? CupertinoColors.white : CupertinoColors.black
                    )),
              ],
            ),
          ),
        ),
      );
    }

    try {
      final roadPath = await _fetchRoadRoute(_storeLocation, _deliveryLocation);

      if (mounted) {
        Navigator.pop(context);

        setState(() {
          _routePoints = _densifyPath(roadPath, stepDistance: 15.0);
          _travelledPoints = [_storeLocation];
          _riderPathIndex = 0;
          _riderPosition = _storeLocation;
        });

        // Save route immediately
        _saveAllData();
      }
    } catch (e) {
      print('Error computing route: $e');
      if (mounted) {
        try {
          Navigator.pop(context);
        } catch (_) {}
      }
    } finally {
      _isComputingRoute = false;
    }
  }

  void _startRiderMovement() {
    final orderId = widget.order['orderId'];

    _computeRoute().then((_) {
      if (!mounted) return;

      // Start background delivery service
      if (_routePoints.isNotEmpty) {
        print('🚀 Starting background delivery service for $orderId');
        _deliveryService.startDelivery(orderId, _routePoints);
      }
    }).catchError((e) {
      print('Error in rider movement: $e');
    });
  }

  // ✅ Show fullscreen map
  void _showFullscreenMap() {
    Navigator.push(
      context,
      CupertinoPageRoute(
        builder: (context) => _FullscreenMapPage(
          orderId: widget.order['orderId'],
          isDark: widget.isDark,
          onMapTap: (_orderReceived || _locationPinned) ? null : (LatLng latLng) {
            // ✅ Save location when tapped in fullscreen
            setState(() {
              _deliveryLocation = latLng;
              _locationPinned = true;
            });
            _saveDeliveryLocation(latLng);
            _saveAllData();

            if (_deliveryStatus.contains('on the way')) {
              _startRiderMovement();
            }

            // Close fullscreen and return to main page
            Navigator.pop(context);
          },
        ),
      ),
    );
  }

  String _formatDate(dynamic date) {
    DateTime d;
    if (date is DateTime) {
      d = date;
    } else {
      d = DateTime.tryParse(date.toString()) ?? DateTime.now();
    }
    final months = ['Jan','Feb','Mar','Apr','May','Jun','Jul','Aug','Sep','Oct','Nov','Dec'];
    final h = d.hour > 12 ? d.hour - 12 : (d.hour == 0 ? 12 : d.hour);
    final period = d.hour >= 12 ? 'PM' : 'AM';
    return '${months[d.month - 1]} ${d.day}, ${d.year} • ${h.toString().padLeft(2,'0')}:${d.minute.toString().padLeft(2,'0')} $period';
  }

  Color _statusColor(String s) {
    if (s.contains('Confirmed')) return const Color(0xFFFF9500);
    if (s.contains('on the way')) return const Color(0xFF007AFF);
    if (s.contains('Delivered')) return const Color(0xFF34C759);
    return CupertinoColors.systemGrey;
  }

  @override
  Widget build(BuildContext context) {
    return WillPopScope(
      onWillPop: () async {
        // When back is pressed, go all the way to home/root instead
        Navigator.of(context).popUntil((route) => route.isFirst);
        return false;
      },
      child: CupertinoPageScaffold(
        backgroundColor: widget.isDark ? const Color(0xFF000000) : CupertinoColors.white,
        navigationBar: CupertinoNavigationBar(
          backgroundColor: widget.isDark
              ? const Color(0xFF1C1C1E).withOpacity(0.9)
              : CupertinoColors.white.withOpacity(0.9),
          border: null,
          leading: CupertinoButton(
            padding: EdgeInsets.zero,
            child: Icon(CupertinoIcons.back,
                color: widget.isDark ? CupertinoColors.white : CupertinoColors.black),
            onPressed: () => Navigator.pop(context),
          ),
          middle: Text(
            'TRACK ORDER',
            style: TextStyle(
              fontWeight: FontWeight.w900,
              letterSpacing: 2,
              color: widget.isDark ? CupertinoColors.white : CupertinoColors.black,
            ),
          ),
        ),
        child: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildStatusCard(),
                const SizedBox(height: 20),
                _buildOrderInfo(),
                const SizedBox(height: 20),
                _buildMapSection(),
                const SizedBox(height: 20),
                _buildStatusTimeline(),
                const SizedBox(height: 20),
                _buildRiderInfo(),
                if (_deliveryStatus == 'Delivered ✅' && !_orderReceived) ...[
                  const SizedBox(height: 20),
                  _buildOrderReceivedButton(),
                ],
                const SizedBox(height: 40),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildStatusCard() {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            _statusColor(_deliveryStatus).withOpacity(0.3),
            _statusColor(_deliveryStatus).withOpacity(0.1),
          ],
        ),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: _statusColor(_deliveryStatus).withOpacity(0.5)),
      ),
      child: Row(
        children: [
          Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              color: _statusColor(_deliveryStatus).withOpacity(0.2),
              shape: BoxShape.circle,
            ),
            child: Center(
              child: Text(
                _deliveryStatus.contains('Confirmed')
                    ? '⏳'
                    : _deliveryStatus.contains('on the way')
                    ? '🛵'
                    : _orderReceived ? '✅' : '📦',
                style: const TextStyle(fontSize: 28),
              ),
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _orderReceived ? 'Order Received' : _deliveryStatus,
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w900,
                    color: _statusColor(_deliveryStatus),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  _orderReceived
                      ? 'Thank you for confirming!'
                      : _deliveryStatus.contains('Confirmed')
                      ? 'Your order is being prepared'
                      : _deliveryStatus.contains('on the way')
                      ? 'Rider is heading to your location'
                      : 'Your order has arrived!',
                  style: const TextStyle(
                    fontSize: 13,
                    color: CupertinoColors.systemGrey,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildOrderInfo() {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: widget.isDark ? const Color(0xFF1C1C1E) : CupertinoColors.systemGrey6,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('ORDER DETAILS',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                letterSpacing: 1.2,
                color: CupertinoColors.systemGrey,
              )),
          const SizedBox(height: 14),
          _infoRow(CupertinoIcons.number, 'Order ID', widget.order['orderId'] ?? '—'),
          const SizedBox(height: 10),
          _infoRow(CupertinoIcons.clock, 'Placed', _formatDate(widget.order['date'])),
          const SizedBox(height: 10),
          _infoRow(CupertinoIcons.tag, 'Tracking', widget.order['trackingNumber'] ?? '—'),
          const SizedBox(height: 10),
          _infoRow(CupertinoIcons.money_dollar_circle, 'Total',
              '₱${widget.order['total']}'),
        ],
      ),
    );
  }

  Widget _infoRow(IconData icon, String label, String value) {
    return Row(
      children: [
        Icon(icon, size: 16, color: CupertinoColors.systemGrey),
        const SizedBox(width: 10),
        Text('$label: ',
            style: const TextStyle(
                fontSize: 13, color: CupertinoColors.systemGrey)),
        Expanded(
          child: Text(value,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: widget.isDark ? CupertinoColors.white : CupertinoColors.black,
              ),
              overflow: TextOverflow.ellipsis),
        ),
      ],
    );
  }

  Widget _buildMapSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text('DELIVERY LOCATION',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 1.2,
                  color: CupertinoColors.systemGrey,
                )),
            Row(
              children: [
                // ✅ Fullscreen button
                CupertinoButton(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  child: const Icon(CupertinoIcons.fullscreen,
                      size: 18, color: Color(0xFF007AFF)),
                  onPressed: _showFullscreenMap,
                ),
                if (_locationPinned && !_orderReceived)
                  CupertinoButton(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    child: const Text('Change',
                        style: TextStyle(fontSize: 11, color: Color(0xFF007AFF))),
                    onPressed: () {
                      final orderId = widget.order['orderId'];

                      setState(() {
                        _locationPinned = false;
                        _routePoints = [];
                        _travelledPoints = [];
                        _riderPosition = _storeLocation;
                        _riderPathIndex = 0;
                      });

                      // Stop background delivery
                      _deliveryService.stopDelivery(orderId);

                      // Clear saved route data
                      box.delete('route_points_$orderId');
                      box.delete('travelled_points_$orderId');
                      box.delete('rider_path_index_$orderId');
                      box.delete('rider_position_$orderId');
                    },
                  ),
              ],
            ),
          ],
        ),
        const SizedBox(height: 10),
        if (!_locationPinned && !_orderReceived)
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: const Color(0xFF007AFF).withOpacity(0.15),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: const Color(0xFF007AFF).withOpacity(0.4)),
            ),
            child: Row(
              children: [
                const Icon(CupertinoIcons.info_circle,
                    size: 16, color: Color(0xFF007AFF)),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Tap on the map to pin your delivery location.',
                    style: TextStyle(
                        fontSize: 12,
                        color: widget.isDark
                            ? CupertinoColors.white
                            : CupertinoColors.black),
                  ),
                ),
              ],
            ),
          )
        else if (_orderReceived)
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: const Color(0xFF34C759).withOpacity(0.15),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: const Color(0xFF34C759).withOpacity(0.4)),
            ),
            child: Row(
              children: [
                const Icon(CupertinoIcons.checkmark_circle_fill,
                    size: 16, color: Color(0xFF34C759)),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Delivery completed & confirmed.',
                    style: TextStyle(
                        fontSize: 12,
                        color: widget.isDark
                            ? CupertinoColors.white
                            : CupertinoColors.black),
                  ),
                ),
              ],
            ),
          ),
        const SizedBox(height: 12),

        // ✅ Map widget (fixed height)
        ClipRRect(
          borderRadius: BorderRadius.circular(20),
          child: SizedBox(
            height: 280,
            child: _buildMapWidget(),
          ),
        ),

        const SizedBox(height: 10),
        if (_locationPinned)
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: widget.isDark ? const Color(0xFF1C1C1E) : CupertinoColors.systemGrey6,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              children: [
                const Icon(CupertinoIcons.location_fill,
                    size: 14, color: Color(0xFF34C759)),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    '${_deliveryLocation.latitude.toStringAsFixed(5)}, ${_deliveryLocation.longitude.toStringAsFixed(5)}',
                    style: const TextStyle(
                        fontSize: 12, color: CupertinoColors.systemGrey),
                  ),
                ),
              ],
            ),
          )
      ],
    );
  }

  // ✅ Extract map widget for reusability
  Widget _buildMapWidget() {
    return FlutterMap(
      mapController: _mapController,
      options: MapOptions(
        initialCenter: _storeLocation,
        initialZoom: 14,
        onTap: (!_orderReceived && !_locationPinned) ? (tapPos, latLng) => _onMapTap(latLng) : null,
      ),
      children: [
        TileLayer(
          urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
          userAgentPackageName: 'com.realest.app',
        ),
        if (_travelledPoints.length > 1)
          PolylineLayer(polylines: [
            Polyline(
              points: _travelledPoints,
              color: const Color(0xFF34C759),
              strokeWidth: 5,
            ),
          ]),
        if (_routePoints.isNotEmpty && _riderPathIndex < _routePoints.length - 1)
          PolylineLayer(polylines: [
            Polyline(
              points: _routePoints.sublist(_riderPathIndex),
              color: CupertinoColors.systemGrey.withOpacity(0.5),
              strokeWidth: 3,
              pattern: const StrokePattern.dotted(),
            ),
          ]),
        MarkerLayer(markers: [
          Marker(
            point: _storeLocation,
            width: 44,
            height: 44,
            child: const _MapMarker(
              emoji: '🏪',
              label: 'Store',
              color: Color(0xFFFF9500),
            ),
          ),
          if (_locationPinned)
            Marker(
              point: _deliveryLocation,
              width: 44,
              height: 44,
              child: const _MapMarker(
                emoji: '📍',
                label: 'You',
                color: Color(0xFFFF3B30),
              ),
            ),
          if (_routePoints.isNotEmpty)
            Marker(
              point: _riderPosition,
              width: 44,
              height: 44,
              child: const _MapMarker(
                emoji: '🛵',
                label: 'Rider',
                color: Color(0xFF34C759),
              ),
            ),
        ]),
      ],
    );
  }

  void _onMapTap(LatLng latLng) {
    setState(() {
      _deliveryLocation = latLng;
      _locationPinned = true;
    });

    // Save delivery location to Hive
    _saveDeliveryLocation(latLng);
    // Also save all other data
    _saveAllData();

    if (_deliveryStatus.contains('on the way')) {
      _startRiderMovement();
    }

    try {
      _mapController.move(
        LatLng(
          (_storeLocation.latitude + latLng.latitude) / 2,
          (_storeLocation.longitude + latLng.longitude) / 2,
        ),
        13,
      );
    } catch (_) {}
  }

  Widget _buildStatusTimeline() {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: widget.isDark ? const Color(0xFF1C1C1E) : CupertinoColors.systemGrey6,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('STATUS TIMELINE',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                letterSpacing: 1.2,
                color: CupertinoColors.systemGrey,
              )),
          const SizedBox(height: 16),
          ...List.generate(_statusHistory.length, (i) {
            final isLast = i == _statusHistory.length - 1;
            return Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Column(
                  children: [
                    Container(
                      width: 14,
                      height: 14,
                      decoration: BoxDecoration(
                        color: _statusColor(_statusHistory[i]),
                        shape: BoxShape.circle,
                      ),
                    ),
                    if (!isLast || _orderReceived)
                      Container(
                          width: 2, height: 28, color: CupertinoColors.systemGrey4),
                  ],
                ),
                const SizedBox(width: 14),
                Padding(
                  padding: const EdgeInsets.only(bottom: 20),
                  child: Text(
                    _statusHistory[i],
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: isLast && !_orderReceived ? FontWeight.w700 : FontWeight.w400,
                      color: isLast && !_orderReceived
                          ? _statusColor(_statusHistory[i])
                          : CupertinoColors.systemGrey,
                    ),
                  ),
                ),
              ],
            );
          }),
          if (_orderReceived)
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 14,
                  height: 14,
                  decoration: BoxDecoration(
                    color: const Color(0xFF34C759),
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 14),
                const Text(
                  'Order Received (Confirmed by You)',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF34C759),
                  ),
                ),
              ],
            ),
        ],
      ),
    );
  }

  Widget _buildRiderInfo() {
    final progress = _routePoints.isEmpty
        ? 0.0
        : _routePoints.length <= 1
        ? 100.0
        : (_riderPathIndex / (_routePoints.length - 1) * 100).clamp(0.0, 100.0);

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: widget.isDark ? const Color(0xFF1C1C1E) : CupertinoColors.systemGrey6,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('ASSIGNED RIDER',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                letterSpacing: 1.2,
                color: CupertinoColors.systemGrey,
              )),
          const SizedBox(height: 16),
          Row(
            children: [
              Container(
                width: 60,
                height: 60,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: const Color(0xFF34C759),
                    width: 2,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFF34C759).withOpacity(0.3),
                      blurRadius: 8,
                      spreadRadius: 0,
                    ),
                  ],
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(30),
                  child: Image.asset(
                    _assignedRider.photoAsset,
                    fit: BoxFit.cover,
                    errorBuilder: (context, error, stackTrace) => Container(
                      color: const Color(0xFF34C759).withOpacity(0.2),
                      child: const Center(
                        child: Text('👤', style: TextStyle(fontSize: 28)),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(_assignedRider.name,
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: widget.isDark
                              ? CupertinoColors.white
                              : CupertinoColors.black,
                        )),
                    const SizedBox(height: 2),
                    Text('${_assignedRider.vehicleType} • ${_assignedRider.vehiclePlate}',
                        style: const TextStyle(
                            fontSize: 12, color: CupertinoColors.systemGrey)),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        const Text('⭐ ',
                            style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                        Text('${_assignedRider.rating}',
                            style: const TextStyle(
                                fontSize: 12, fontWeight: FontWeight.w700, color: Color(0xFFFF9500))),
                        const Text(' • ',
                            style: TextStyle(fontSize: 12, color: CupertinoColors.systemGrey)),
                        Text('${_assignedRider.deliveries} deliveries',
                            style: const TextStyle(
                                fontSize: 12, color: CupertinoColors.systemGrey)),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text('Route progress',
                      style: TextStyle(
                          fontSize: 12, color: CupertinoColors.systemGrey)),
                  Text('${progress.toStringAsFixed(0)}%',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: widget.isDark
                            ? CupertinoColors.white
                            : CupertinoColors.black,
                      )),
                ],
              ),
              const SizedBox(height: 8),
              LayoutBuilder(
                builder: (context, constraints) {
                  return Container(
                    height: 8,
                    width: constraints.maxWidth,
                    decoration: BoxDecoration(
                      color: CupertinoColors.systemGrey4,
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: FractionallySizedBox(
                      alignment: Alignment.centerLeft,
                      widthFactor: (progress / 100).clamp(0.0, 1.0),
                      child: Container(
                        decoration: BoxDecoration(
                          color: const Color(0xFF34C759),
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ),
                    ),
                  );
                },
              ),
            ],
          ),
          const SizedBox(height: 14),
          Text(
            _routePoints.isEmpty
                ? 'Rider route will appear once delivery is on the way.'
                : 'Rider following real roads. Delivery continues in background.',
            style: const TextStyle(
                fontSize: 12,
                color: CupertinoColors.systemGrey,
                height: 1.5),
          ),
        ],
      ),
    );
  }

  Widget _buildOrderReceivedButton() {
    return CupertinoButton(
      padding: EdgeInsets.zero,
      onPressed: _markOrderReceived,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            colors: [Color(0xFF34C759), Color(0xFF30D158)],
          ),
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFF34C759).withOpacity(0.3),
              blurRadius: 15,
              offset: const Offset(0, 5),
            ),
          ],
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(CupertinoIcons.check_mark_circled_solid,
                color: CupertinoColors.white, size: 24),
            const SizedBox(width: 12),
            const Text('CONFIRM ORDER RECEIVED',
                style: TextStyle(
                    color: CupertinoColors.white,
                    fontSize: 16,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 1)),
          ],
        ),
      ),
    );
  }
}

// ✅ FIXED: Fullscreen Map Page - Now updates in real-time!
class _FullscreenMapPage extends StatefulWidget {
  final String orderId;
  final bool isDark;
  final Function(LatLng)? onMapTap;

  const _FullscreenMapPage({
    required this.orderId,
    required this.isDark,
    this.onMapTap,
  });

  @override
  State<_FullscreenMapPage> createState() => _FullscreenMapPageState();
}

class _FullscreenMapPageState extends State<_FullscreenMapPage> {
  final box = Hive.box("shoestore_db");
  Timer? _updateTimer;

  // ✅ Initialize with default values instead of using 'late' to avoid LateInitializationError
  LatLng _storeLocation = const LatLng(15.0939, 120.7696);
  LatLng _deliveryLocation = const LatLng(15.0850, 120.7720);
  bool _locationPinned = false;
  LatLng _riderPosition = const LatLng(15.0939, 120.7696);
  List<LatLng> _routePoints = [];
  List<LatLng> _travelledPoints = [];
  int _riderPathIndex = 0;

  @override
  void initState() {
    super.initState();
    _loadMapData();

    // ✅ Start timer to refresh map data from Hive
    _updateTimer = Timer.periodic(const Duration(milliseconds: 500), (_) {
      if (mounted) {
        _loadMapData();
      }
    });
  }

  @override
  void dispose() {
    _updateTimer?.cancel();
    super.dispose();
  }

  // ✅ Load latest data from Hive
  void _loadMapData() {
    bool needsUpdate = false;

    // Load delivery location
    final savedLocationJson = box.get('delivery_location_${widget.orderId}');
    if (savedLocationJson != null) {
      try {
        final locationMap = jsonDecode(savedLocationJson);
        final newLocation = LatLng(locationMap['latitude'], locationMap['longitude']);
        if (_deliveryLocation.latitude != newLocation.latitude ||
            _deliveryLocation.longitude != newLocation.longitude) {
          _deliveryLocation = newLocation;
          _locationPinned = true;
          needsUpdate = true;
        }
      } catch (_) {
        _deliveryLocation = const LatLng(15.0850, 120.7720);
        _locationPinned = false;
      }
    } else {
      _deliveryLocation = const LatLng(15.0850, 120.7720);
      _locationPinned = false;
    }

    // Load rider position
    final savedRiderPosJson = box.get('rider_position_${widget.orderId}');
    if (savedRiderPosJson != null) {
      try {
        final posMap = jsonDecode(savedRiderPosJson);
        final newPos = LatLng(posMap['lat'], posMap['lng']);
        if (_riderPosition.latitude != newPos.latitude ||
            _riderPosition.longitude != newPos.longitude) {
          _riderPosition = newPos;
          needsUpdate = true;
        }
      } catch (_) {
        _riderPosition = _storeLocation;
      }
    } else {
      _riderPosition = _storeLocation;
    }

    // Load route points
    final savedRouteJson = box.get('route_points_${widget.orderId}');
    if (savedRouteJson != null) {
      try {
        final routeList = jsonDecode(savedRouteJson) as List;
        final newRoute = routeList
            .map((point) => LatLng(point['lat'], point['lng']))
            .toList();
        if (_routePoints.length != newRoute.length) {
          _routePoints = newRoute;
          needsUpdate = true;
        }
      } catch (_) {
        _routePoints = [];
      }
    } else {
      _routePoints = [];
    }

    // Load travelled points
    final savedTravelledJson = box.get('travelled_points_${widget.orderId}');
    if (savedTravelledJson != null) {
      try {
        final travelledList = jsonDecode(savedTravelledJson) as List;
        final newTravelled = travelledList
            .map((point) => LatLng(point['lat'], point['lng']))
            .toList();
        if (_travelledPoints.length != newTravelled.length) {
          _travelledPoints = newTravelled;
          needsUpdate = true;
        }
      } catch (_) {
        _travelledPoints = [];
      }
    } else {
      _travelledPoints = [];
    }

    // Load rider path index
    final savedPathIndex = box.get('rider_path_index_${widget.orderId}');
    if (savedPathIndex != null && savedPathIndex != _riderPathIndex) {
      _riderPathIndex = savedPathIndex;
      needsUpdate = true;
    }

    if (needsUpdate) {
      setState(() {});
    }
  }

  @override
  Widget build(BuildContext context) {
    return CupertinoPageScaffold(
      backgroundColor: widget.isDark ? const Color(0xFF000000) : CupertinoColors.white,
      navigationBar: CupertinoNavigationBar(
        backgroundColor: widget.isDark
            ? const Color(0xFF1C1C1E).withOpacity(0.9)
            : CupertinoColors.white.withOpacity(0.9),
        border: null,
        leading: CupertinoButton(
          padding: EdgeInsets.zero,
          child: Icon(CupertinoIcons.back,
              color: widget.isDark ? CupertinoColors.white : CupertinoColors.black),
          onPressed: () => Navigator.pop(context),
        ),
        middle: Text(
          'DELIVERY MAP',
          style: TextStyle(
            fontWeight: FontWeight.w900,
            letterSpacing: 2,
            color: widget.isDark ? CupertinoColors.white : CupertinoColors.black,
          ),
        ),
      ),
      child: SafeArea(
        child: FlutterMap(
          options: MapOptions(
            initialCenter: _storeLocation,
            initialZoom: 14,
            onTap: widget.onMapTap != null ? (tapPos, latLng) => widget.onMapTap!(latLng) : null,
          ),
          children: [
            TileLayer(
              urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
              userAgentPackageName: 'com.realest.app',
            ),
            if (_travelledPoints.length > 1)
              PolylineLayer(polylines: [
                Polyline(
                  points: _travelledPoints,
                  color: const Color(0xFF34C759),
                  strokeWidth: 5,
                ),
              ]),
            if (_routePoints.isNotEmpty && _riderPathIndex < _routePoints.length - 1)
              PolylineLayer(polylines: [
                Polyline(
                  points: _routePoints.sublist(_riderPathIndex),
                  color: CupertinoColors.systemGrey.withOpacity(0.5),
                  strokeWidth: 3,
                  pattern: const StrokePattern.dotted(),
                ),
              ]),
            MarkerLayer(markers: [
              Marker(
                point: _storeLocation,
                width: 44,
                height: 44,
                child: const _MapMarker(
                  emoji: '🏪',
                  label: 'Store',
                  color: Color(0xFFFF9500),
                ),
              ),
              if (_locationPinned)
                Marker(
                  point: _deliveryLocation,
                  width: 44,
                  height: 44,
                  child: const _MapMarker(
                    emoji: '📍',
                    label: 'You',
                    color: Color(0xFFFF3B30),
                  ),
                ),
              if (_routePoints.isNotEmpty)
                Marker(
                  point: _riderPosition,
                  width: 44,
                  height: 44,
                  child: const _MapMarker(
                    emoji: '🛵',
                    label: 'Rider',
                    color: Color(0xFF34C759),
                  ),
                ),
            ]),
          ],
        ),
      ),
    );
  }
}

class _MapMarker extends StatelessWidget {
  final String emoji;
  final String label;
  final Color color;

  const _MapMarker({
    required this.emoji,
    required this.label,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          padding: const EdgeInsets.all(4),
          decoration: BoxDecoration(
            color: color.withOpacity(0.15),
            shape: BoxShape.circle,
            border: Border.all(color: color, width: 2),
          ),
          child: Text(emoji, style: const TextStyle(fontSize: 16)),
        ),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(4),
          ),
          child: Text(label,
              style: const TextStyle(
                  fontSize: 8,
                  fontWeight: FontWeight.w700,
                  color: CupertinoColors.white)),
        ),
      ],
    );
  }
}
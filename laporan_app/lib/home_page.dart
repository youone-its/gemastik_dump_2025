// file: lib/home_page.dart
import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:http/http.dart' as http;
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import 'article_page.dart';
import 'utils/file_saver.dart'; // <- util saver cross-platform (web/mobile)

// ======================= CONFIG ======================= //
// Ganti ke IP/host FastAPI kamu
const String kBaseUrl = "http://10.4.71.37/:8000";

// Interval refresh otomatis
const Duration kAutoRefresh = Duration(seconds: 10);

// Nama file default saat simpan hasil kamera
const String kDefaultPhotoName = "camera.jpg";

// ======================= PAGE ========================= //
class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> with AutomaticKeepAliveClientMixin {
  // data status dari /status
  Map<String, dynamic>? systemData;

  // loading flags
  bool loadingStatus = false;
  bool loadingCapture = false;

  // error message (jika ada)
  String? lastError;

  // image preview dari /capture
  Uint8List? cameraPreview;

  // auto refresh timer
  Timer? timer;

  // map controller
  final MapController _mapController = MapController();

  // zoom awal peta
  static const double _initialZoom = 13.0;

  // center default kalau belum ada data
  static final LatLng _fallbackCenter = LatLng(-6.200000, 106.816666); // Jakarta

  @override
  void initState() {
    super.initState();
    _fetchStatus(); // initial fetch
    timer = Timer.periodic(kAutoRefresh, (_) => _fetchStatus(silent: true));
  }

  @override
  void dispose() {
    timer?.cancel();
    super.dispose();
  }

  // agar state tetap hidup di tab/navigation lain
  @override
  bool get wantKeepAlive => true;

  // =================== NETWORK =================== //

  Future<void> _fetchStatus({bool silent = false}) async {
    if (!silent) {
      setState(() {
        loadingStatus = true;
        lastError = null;
      });
    }

    try {
      final uri = Uri.parse("$kBaseUrl/status");
      final resp = await http.get(uri).timeout(const Duration(seconds: 8));

      if (resp.statusCode == 200) {
        final jsonData = json.decode(resp.body) as Map<String, dynamic>;
        setState(() {
          systemData = jsonData;
          lastError = null;
        });

        // update peta
        final lat = _getDouble(jsonData['latitude'], defaultValue: _fallbackCenter.latitude);
        final lon = _getDouble(jsonData['longitude'], defaultValue: _fallbackCenter.longitude);

        final current = _mapController.camera.center;
        if (current.latitude != lat || current.longitude != lon) {
          _mapController.move(LatLng(lat, lon), _mapController.camera.zoom);
        }
      } else {
        _setError("Gagal ambil status: HTTP ${resp.statusCode}");
      }
    } on TimeoutException {
      _setError("Timeout menghubungi server");
    } catch (e) {
      _setError("Error ambil status: $e");
    } finally {
      if (mounted && !silent) {
        setState(() => loadingStatus = false);
      }
    }
  }

  Future<void> _captureAndSave() async {
    setState(() {
      loadingCapture = true;
      lastError = null;
    });

    try {
      final uri = Uri.parse("$kBaseUrl/capture");
      final resp = await http.get(uri).timeout(const Duration(seconds: 12));

      if (resp.statusCode == 200) {
        final bytes = resp.bodyBytes;

        // preview di UI
        setState(() {
          cameraPreview = bytes;
        });

        // simpan file (web: download, mobile: write to app dir)
        await saveFile(bytes, kDefaultPhotoName);

        if (mounted) {
          _showSnack("Foto disimpan sebagai $kDefaultPhotoName");
        }
      } else {
        _setError("Gagal ambil foto: HTTP ${resp.statusCode}");
      }
    } on TimeoutException {
      _setError("Timeout saat ambil foto");
    } catch (e) {
      _setError("Error ambil foto: $e");
    } finally {
      if (mounted) setState(() => loadingCapture = false);
    }
  }

  void _setError(String msg) {
    if (!mounted) return;
    setState(() => lastError = msg);
    _showSnack(msg, isError: true);
  }

  void _showSnack(String msg, {bool isError = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg),
        behavior: SnackBarBehavior.floating,
        backgroundColor: isError ? Colors.redAccent : Colors.black87,
      ),
    );
  }

  // ================ UTIL GETTERS ================= //

  double _getDouble(dynamic v, {double defaultValue = 0.0}) {
    if (v == null) return defaultValue;
    if (v is num) return v.toDouble();
    if (v is String) {
      final p = double.tryParse(v);
      return p ?? defaultValue;
    }
    return defaultValue;
    }

  int _getIntPercent(dynamic v) {
    final d = _getDouble(v, defaultValue: 0.0);
    final clamped = d.clamp(0.0, 100.0);
    return clamped.round();
  }

  bool _getBool(dynamic v, {bool defaultValue = false}) {
    if (v == null) return defaultValue;
    if (v is bool) return v;
    if (v is num) return v != 0;
    if (v is String) {
      final s = v.toLowerCase().trim();
      return s == 'true' || s == '1' || s == 'yes' || s == 'on';
    }
    return defaultValue;
  }

  String _string(dynamic v, {String fallback = "-"}) {
    if (v == null) return fallback;
    return v.toString();
  }

  String _weatherIconPath(String weatherText) {
    final w = weatherText.toLowerCase();
    if (w.contains("thunder")) return "assets/thunderstorm.svg";
    if (w.contains("drizzle")) return "assets/drizzle.svg";
    if (w.contains("rain")) return "assets/rain.svg";
    if (w.contains("cloud")) return "assets/cloudy.svg";
    if (w.contains("clear")) return "assets/clear.svg";
    return "assets/cloud_cross.svg";
  }

  // ================ BUILD UI ===================== //

  @override
  Widget build(BuildContext context) {
    super.build(context);

    // data yang aman dibaca (dengan fallback)
    final lat = _getDouble(systemData?['latitude'], defaultValue: _fallbackCenter.latitude);
    final lon = _getDouble(systemData?['longitude'], defaultValue: _fallbackCenter.longitude);
    final city = _string(systemData?['city'], fallback: "-");
    final country = _string(systemData?['country'], fallback: "-");

    final batteryPercent = _getIntPercent(systemData?['battery_percent']); // dari python
    final charging = _getBool(systemData?['charging']);
    final wifi = _getBool(systemData?['wifi']);
    final bluetooth = _getBool(systemData?['bluetooth']);

    final temp = _getDouble(systemData?['temperature'], defaultValue: 0);
    final hum = _getDouble(systemData?['humidity'], defaultValue: 0);
    final weatherText = _string(systemData?['weather'], fallback: "N/A");
    final weatherIcon = _weatherIconPath(weatherText);

    final mapCenter = LatLng(lat, lon);

    return Scaffold(
      backgroundColor: const Color(0xFFEFEFEF),
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: () => _fetchStatus(silent: false),
          child: CustomScrollView(
            slivers: [
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
                sliver: SliverToBoxAdapter(
                  child: _buildHeader(),
                ),
              ),

              // Map
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
                sliver: SliverToBoxAdapter(
                  child: _Card(
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(16),
                      child: SizedBox(
                        height: 360,
                        child: FlutterMap(
                          mapController: _mapController,
                          options: MapOptions(
                            initialCenter: mapCenter,
                            initialZoom: _initialZoom,
                            interactionOptions: const InteractionOptions(
                              flags: InteractiveFlag.pinchZoom |
                                  InteractiveFlag.drag |
                                  InteractiveFlag.flingAnimation,
                            ),
                          ),
                          children: [
                            TileLayer(
                              urlTemplate:
                                  'https://{s}.tile.openstreetmap.org/{z}/{x}/{y}.png',
                              subdomains: const ['a', 'b', 'c'],
                            ),
                            MarkerLayer(
                              markers: [
                                Marker(
                                  point: mapCenter,
                                  width: 60,
                                  height: 60,
                                  child: const Icon(
                                    Icons.location_on,
                                    color: Colors.red,
                                    size: 40,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),

              // Lokasi teks
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                sliver: SliverToBoxAdapter(
                  child: Text(
                    "Lat: ${lat.toStringAsFixed(5)}, Lon: ${lon.toStringAsFixed(5)} • $city, $country",
                    style: const TextStyle(color: Color(0xFF3E3E3E)),
                  ),
                ),
              ),

              // Weather + Camera buttons
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
                sliver: SliverToBoxAdapter(
                  child: Row(
                    children: [
                      Expanded(
                        child: _Card(
                          padding: const EdgeInsets.all(16),
                          child: Row(
                            children: [
                              SvgPicture.asset(weatherIcon, width: 40),
                              const SizedBox(width: 12),
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    "${temp.round()}°C",
                                    style: const TextStyle(
                                      fontSize: 20,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                  Text("Humidity ${hum.round()}% • ${weatherText.toUpperCase()}"),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _Card(
                          child: InkWell(
                            borderRadius: BorderRadius.circular(16),
                            onTap: loadingCapture ? null : _captureAndSave,
                            child: Padding(
                              padding: const EdgeInsets.all(16),
                              child: Row(
                                children: [
                                  if (loadingCapture)
                                    const SizedBox(
                                      width: 24,
                                      height: 24,
                                      child: CircularProgressIndicator(strokeWidth: 2),
                                    )
                                  else
                                    SvgPicture.asset("assets/camera.svg", width: 30),
                                  const SizedBox(width: 10),
                                  const Text(
                                    "View Camera",
                                    style: TextStyle(fontWeight: FontWeight.w600),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              // Preview foto kamera (kalau ada)
              if (cameraPreview != null)
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                  sliver: SliverToBoxAdapter(
                    child: _Card(
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(12),
                        child: Image.memory(
                          cameraPreview!,
                          height: 220,
                          width: double.infinity,
                          fit: BoxFit.cover,
                        ),
                      ),
                    ),
                  ),
                ),

              // Device Status
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 20, 16, 0),
                sliver: SliverToBoxAdapter(
                  child: const Text(
                    "Device Status",
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF3E3E3E),
                    ),
                  ),
                ),
              ),

              // Bluetooth + WiFi
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
                sliver: SliverToBoxAdapter(
                  child: Row(
                    children: [
                      Expanded(
                        child: _Card(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  SvgPicture.asset("assets/bluetooth.svg", width: 24),
                                  const SizedBox(width: 8),
                                  const Text(
                                    "Bluetooth",
                                    style: TextStyle(fontWeight: FontWeight.w600),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 8),
                              Text(bluetooth ? "On" : "Off"),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _Card(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  SvgPicture.asset("assets/wifi.svg", width: 24),
                                  const SizedBox(width: 8),
                                  const Text(
                                    "Wi-Fi",
                                    style: TextStyle(fontWeight: FontWeight.w600),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 8),
                              Text(wifi ? "Connected" : "Not Connected"),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              // Battery
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                sliver: SliverToBoxAdapter(
                  child: _Card(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text("Battery $batteryPercent% ${charging ? '(Charging)' : ''}"),
                        const SizedBox(height: 8),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(4),
                          child: LinearProgressIndicator(
                            value: (batteryPercent / 100).clamp(0.0, 1.0),
                            minHeight: 10,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),

              // Error banner (opsional)
              if (lastError != null)
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                  sliver: SliverToBoxAdapter(
                    child: _ErrorBanner(
                      message: lastError!,
                      onRetry: () => _fetchStatus(silent: false),
                    ),
                  ),
                ),

              // Button ke ArticlePage
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 20, 16, 24),
                sliver: SliverToBoxAdapter(
                  child: SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF3E3E3E),
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      onPressed: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(builder: (_) => const ArticlePage()),
                        );
                      },
                      child: const Text(
                        "Go to Articles",
                        style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
      floatingActionButton: _RefreshFab(
        busy: loadingStatus,
        onTap: () => _fetchStatus(silent: false),
      ),
    );
  }

  // header dengan back button opsional
  Widget _buildHeader() {
    return Row(
      children: [
        IconButton(
          icon: SvgPicture.asset("assets/back.svg", width: 24),
          onPressed: Navigator.canPop(context) ? () => Navigator.pop(context) : null,
        ),
        const SizedBox(width: 8),
        const Text(
          "Rahmat’s Jetson",
          style: TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.bold,
            color: Color(0xFF3E3E3E),
          ),
        ),
        const Spacer(),
        if (kIsWeb)
          const _Pill(text: "WEB")
        else
          const _Pill(text: "MOBILE"),
      ],
    );
  }
}

// ================== REUSABLE WIDGETS ================== //

class _Card extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry? padding;

  const _Card({required this.child, this.padding});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: padding ?? const EdgeInsets.all(0),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
      ),
      child: child,
    );
  }
}

class _ErrorBanner extends StatelessWidget {
  final String message;
  final VoidCallback? onRetry;

  const _ErrorBanner({required this.message, this.onRetry});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.red.shade50,
      borderRadius: BorderRadius.circular(12),
      child: ListTile(
        leading: const Icon(Icons.error_outline, color: Colors.red),
        title: Text(
          message,
          style: const TextStyle(color: Colors.red),
        ),
        trailing: onRetry != null
            ? TextButton(
                onPressed: onRetry,
                child: const Text("Retry"),
              )
            : null,
      ),
    );
  }
}

class _RefreshFab extends StatelessWidget {
  final bool busy;
  final VoidCallback onTap;

  const _RefreshFab({required this.busy, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return FloatingActionButton.extended(
      onPressed: busy ? null : onTap,
      label: Row(
        children: [
          if (busy)
            const SizedBox(
              height: 18,
              width: 18,
              child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
            )
          else
            const Icon(Icons.refresh),
          const SizedBox(width: 8),
          const Text("Refresh"),
        ],
      ),
    );
  }
}

class _Pill extends StatelessWidget {
  final String text;
  const _Pill({required this.text});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: const Color(0xFF3E3E3E),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        text,
        style: const TextStyle(color: Colors.white, fontSize: 12),
      ),
    );
  }
}

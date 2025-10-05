import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:http/http.dart' as http;
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import 'article_page.dart'; // Import page tujuan

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  Map<String, dynamic>? systemData;
  Timer? timer;

  final MapController _mapController = MapController();

  @override
  void initState() {
    super.initState();
    fetchData();
    timer = Timer.periodic(const Duration(seconds: 10), (t) => fetchData());
  }

  @override
  void dispose() {
    timer?.cancel();
    super.dispose();
  }

  Future<void> fetchData() async {
    try {
      final response = await http.get(
        Uri.parse("http://10.130.254.23:8000/status"),
      );
      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        setState(() {
          systemData = data;
        });

        final lat = data["latitude"] ?? 0.0;
        final lon = data["longitude"] ?? 0.0;

        // Geser peta ke titik baru
        if (_mapController.camera.center.latitude != lat ||
            _mapController.camera.center.longitude != lon) {
          _mapController.move(LatLng(lat, lon), _mapController.camera.zoom);
        }
      }
    } catch (e) {
      print("Error: $e");
    }
  }

  // Fungsi mapping weather -> svg
  String getWeatherIcon(String weather) {
    switch (weather.toLowerCase()) {
      case "clear":
        return "assets/clear.svg";
      case "cloudy":
        return "assets/cloudy.svg";
      case "drizzle":
        return "assets/drizzle.svg";
      case "rain":
        return "assets/rain.svg";
      case "thunderstorm":
        return "assets/thunderstorm.svg";
      default:
        return "assets/cloud_cross.svg"; // fallback
    }
  }

  @override
  Widget build(BuildContext context) {
    final batteryLevel = systemData?["batteryLevel"] ?? 0.0;
    final wifiConnected = systemData?["wifiConnected"] ?? false;
    final wifiSSID = systemData?["wifiSSID"] ?? "-";
    final bluetoothDevices = systemData?["bluetoothDevices"] ?? [];

    final latitude = systemData?["latitude"] ?? 0.0;
    final longitude = systemData?["longitude"] ?? 0.0;

    // Weather data
    final rawTemp = systemData?["temperature"];
    final rawHum = systemData?["humidity"];
    final rawWeather = systemData?["weather"] ?? "N/A";

    final temperature = rawTemp == null ? 0.0 : rawTemp.toDouble();
    final humidity = rawHum == null ? 0.0 : rawHum.toDouble();
    final weather = rawWeather.toString();
    final weatherIcon = getWeatherIcon(weather);

    return Scaffold(
      backgroundColor: const Color(0xFFE5E5E5), // abu muda
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Header
              Row(
                children: [
                  IconButton(
                    icon: SvgPicture.asset("assets/back.svg", width: 24),
                    onPressed: () => Navigator.pop(context),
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
                ],
              ),

              const SizedBox(height: 20),

              // Map dengan lat/lon dari API
              Container(
                height: 400, // diperbesar 2x lipat
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(16),
                  child: FlutterMap(
                    mapController: _mapController,
                    options: MapOptions(
                      initialCenter: LatLng(latitude, longitude),
                      initialZoom: 13,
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
                            point: LatLng(latitude, longitude),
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

              const SizedBox(height: 8),
              Text(
                "Lat: $latitude, Lon: $longitude",
                style: const TextStyle(color: Color(0xFF3E3E3E)),
              ),

              const SizedBox(height: 20),

              // Weather + Camera
              Row(
                children: [
                  Expanded(
                    child: Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Row(
                        children: [
                          SvgPicture.asset(weatherIcon, width: 40),
                          const SizedBox(width: 10),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                "${temperature.toStringAsFixed(0)}°C",
                                style: const TextStyle(
                                    fontSize: 20,
                                    fontWeight: FontWeight.bold),
                              ),
                              Text("Humidity ${humidity.toStringAsFixed(0)}%"),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Row(
                        children: [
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
                ],
              ),

              const SizedBox(height: 20),

              const Text(
                "Device Status",
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF3E3E3E),
                ),
              ),

              const SizedBox(height: 10),

              // Bluetooth + WiFi
              Row(
                children: [
                  Expanded(
                    child: Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(16),
                      ),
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
                          Text(bluetoothDevices.isEmpty
                              ? "No device connected"
                              : "Connected: ${bluetoothDevices.join(", ")}"),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              SvgPicture.asset("assets/wifi.svg", width: 24),
                              const SizedBox(width: 8),
                              const Text(
                                "WiFi",
                                style: TextStyle(fontWeight: FontWeight.w600),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Text(wifiConnected
                              ? "Connected: $wifiSSID"
                              : "Not Connected"),
                        ],
                      ),
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 20),

              // Battery
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text("Battery ${batteryLevel.toStringAsFixed(0)}%"),
                    const SizedBox(height: 8),
                    LinearProgressIndicator(
                      value: (batteryLevel / 100).clamp(0.0, 1.0),
                      color: const Color(0xFF3E3E3E),
                      backgroundColor: const Color(0xFFE5E5E5),
                      minHeight: 8,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 20),

              // Button ke ArticlePage
              SizedBox(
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
                      MaterialPageRoute(builder: (context) => const ArticlePage()),
                    );
                  },
                  child: const Text(
                    "Go to Articles",
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// lib/main.dart
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(WeatherApp());
}

class WeatherApp extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Weather Forecast (Styled)',
      theme: ThemeData(
        primarySwatch: Colors.blue,
        scaffoldBackgroundColor: Colors.transparent,
        visualDensity: VisualDensity.adaptivePlatformDensity,
      ),
      home: WeatherHomePage(),
      debugShowCheckedModeBanner: false,
    );
  }
}

class WeatherHomePage extends StatefulWidget {
  @override
  _WeatherHomePageState createState() => _WeatherHomePageState();
}

class _WeatherHomePageState extends State<WeatherHomePage> with SingleTickerProviderStateMixin {
  final TextEditingController _cityController = TextEditingController(text: 'Mumbai');
  bool _loading = false;
  String? _error;
  WeatherData? _weather;
  String? _locationName;

  // Animation controller for subtle card animation
  late final AnimationController _aniController;

  @override
  void initState() {
    super.initState();
    _aniController = AnimationController(vsync: this, duration: Duration(milliseconds: 600));
  }

  @override
  void dispose() {
    _cityController.dispose();
    _aniController.dispose();
    super.dispose();
  }

  // Map weather code to an icon and a color theme
  Map<String, dynamic> styleForCode(int code) {
    // returns: { 'icon': IconData, 'colors': [Color, Color], 'label': String }
    if (code == 0) {
      return {'icon': Icons.wb_sunny, 'colors': [Color(0xFFFFD54F), Color(0xFFFF8A65)], 'label': 'Clear'};
    }
    if (code == 1 || code == 2) {
      return {'icon': Icons.wb_cloudy, 'colors': [Color(0xFF64B5F6), Color(0xFF90CAF9)], 'label': 'Partly Cloudy'};
    }
    if (code == 3) {
      return {'icon': Icons.cloud, 'colors': [Color(0xFF90A4AE), Color(0xFF78909C)], 'label': 'Overcast'};
    }
    if (code == 45 || code == 48) {
      return {'icon': Icons.grain, 'colors': [Color(0xFFB0BEC5), Color(0xFF78909C)], 'label': 'Fog'};
    }
    if (code >= 51 && code <= 67) {
      return {'icon': Icons.grain, 'colors': [Color(0xFF4FC3F7), Color(0xFF0288D1)], 'label': 'Drizzle/Rain'};
    }
    if ((code >= 61 && code <= 65) || (code >= 80 && code <= 82)) {
      return {'icon': Icons.umbrella, 'colors': [Color(0xFF4FC3F7), Color(0xFF0288D1)], 'label': 'Rain'};
    }
    if ((code >= 71 && code <= 75) || (code == 85 || code == 86)) {
      return {'icon': Icons.ac_unit, 'colors': [Color(0xFF90CAF9), Color(0xFF64B5F6)], 'label': 'Snow'};
    }
    if (code == 95 || code == 96 || code == 99) {
      return {'icon': Icons.flash_on, 'colors': [Color(0xFFFFF176), Color(0xFFFFB74D)], 'label': 'Storm'};
    }
    return {'icon': Icons.help_outline, 'colors': [Color(0xFFBDBDBD), Color(0xFFE0E0E0)], 'label': 'Unknown'};
  }

  // convert code to friendly text (same as before)
  static String weatherCodeToText(int code) {
    if (code == 0) return 'Clear sky';
    if (code == 1 || code == 2) return 'Partly cloudy';
    if (code == 3) return 'Overcast';
    if (code == 45 || code == 48) return 'Fog';
    if (code == 51 || code == 53 || code == 55) return 'Drizzle';
    if (code == 61 || code == 63 || code == 65) return 'Rain';
    if (code == 66 || code == 67) return 'Freezing rain';
    if (code == 71 || code == 73 || code == 75) return 'Snow';
    if (code == 77) return 'Snow grains';
    if (code == 80 || code == 81 || code == 82) return 'Rain showers';
    if (code == 85 || code == 86) return 'Snow showers';
    if (code == 95) return 'Thunderstorm';
    if (code == 96 || code == 99) return 'Thunderstorm with hail';
    return 'Unknown';
  }

  Future<void> _searchAndFetch(String city) async {
    setState(() {
      _loading = true;
      _error = null;
      _weather = null;
      _locationName = null;
    });

    try {
      final geocodeUrl = Uri.parse(
          'https://geocoding-api.open-meteo.com/v1/search?name=${Uri.encodeComponent(city)}&count=1');
      debugPrint('Geocoding request: $geocodeUrl');
      final geoRes = await http.get(geocodeUrl).timeout(Duration(seconds: 12));
      debugPrint('Geocode status: ${geoRes.statusCode}, body: ${geoRes.body}');
      if (geoRes.statusCode != 200) {
        setState(() => _error = 'Location lookup failed (code ${geoRes.statusCode})');
        return;
      }

      final geoJson = json.decode(geoRes.body) as Map<String, dynamic>;
      final results = geoJson['results'] as List<dynamic>?;
      if (results == null || results.isEmpty) {
        setState(() => _error = 'No location found for "$city"');
        return;
      }

      final first = results.first as Map<String, dynamic>;
      final lat = (first['latitude'] as num).toDouble();
      final lon = (first['longitude'] as num).toDouble();
      final name = first['name'] ?? city;
      final country = first['country'] ?? '';
      final display = country.isNotEmpty ? '$name, $country' : name;
      setState(() => _locationName = display);

      final weatherUrl = Uri.parse(
          'https://api.open-meteo.com/v1/forecast?latitude=$lat&longitude=$lon&current_weather=true&timezone=auto');
      debugPrint('Weather request: $weatherUrl');

      final wRes = await http.get(weatherUrl).timeout(Duration(seconds: 12));
      debugPrint('Weather status: ${wRes.statusCode}, body: ${wRes.body}');
      if (wRes.statusCode != 200) {
        setState(() => _error = 'Weather fetch failed (code ${wRes.statusCode})');
        return;
      }

      final wJson = json.decode(wRes.body) as Map<String, dynamic>;
      final current = wJson['current_weather'] as Map<String, dynamic>?;
      if (current == null) {
        setState(() => _error = 'No current weather available');
        return;
      }

      final temperature = (current['temperature'] as num?)?.toDouble() ?? 0.0;
      final windspeed = (current['windspeed'] as num?)?.toDouble() ?? 0.0;
      final weathercode = (current['weathercode'] as num?)?.toInt() ?? -1;
      final time = current['time'] as String? ?? '';

      // small animation trigger
      _aniController.reset();
      _aniController.forward();

      setState(() {
        _weather = WeatherData(
            temp: temperature,
            windSpeed: windspeed,
            weatherCode: weathercode,
            time: time,
            description: weatherCodeToText(weathercode));
      });
    } catch (e, st) {
      debugPrint('Error: $e\n$st');
      setState(() => _error = 'Request failed: $e');
    } finally {
      setState(() => _loading = false);
    }
  }

  Widget _buildTopSearchBar() {
    return Row(children: [
      Expanded(
        child: Material(
          elevation: 4,
          borderRadius: BorderRadius.circular(12),
          child: TextField(
            controller: _cityController,
            textInputAction: TextInputAction.search,
            onSubmitted: (v) {
              final t = v.trim();
              if (t.isNotEmpty) _searchAndFetch(t);
            },
            decoration: InputDecoration(
              hintText: 'Search city (e.g., Mumbai)',
              contentPadding: EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              border: InputBorder.none,
            ),
          ),
        ),
      ),
      SizedBox(width: 12),
      ElevatedButton(
        style: ElevatedButton.styleFrom(
          padding: EdgeInsets.symmetric(horizontal: 18, vertical: 14),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
        onPressed: () {
          final t = _cityController.text.trim();
          if (t.isNotEmpty) _searchAndFetch(t);
        },
        child: _loading ? SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white)) : Icon(Icons.search),
      )
    ]);
  }

  Widget _buildWeatherCard() {
    if (_weather == null) {
      return Center(child: Text('Search a city to see the weather', style: TextStyle(color: Colors.white70)));
    }

    final style = styleForCode(_weather!.weatherCode);
    final colors = (style['colors'] as List<Color>);
    final icon = style['icon'] as IconData;
    final label = style['label'] as String;

    return ScaleTransition(
      scale: CurvedAnimation(parent: _aniController, curve: Curves.easeOutBack),
      child: Container(
        margin: EdgeInsets.symmetric(horizontal: 8),
        decoration: BoxDecoration(
          gradient: LinearGradient(colors: colors, begin: Alignment.topLeft, end: Alignment.bottomRight),
          borderRadius: BorderRadius.circular(20),
          boxShadow: [BoxShadow(color: colors.last.withOpacity(0.35), blurRadius: 16, offset: Offset(0, 8))],
        ),
        padding: EdgeInsets.all(18),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Row(
            children: [
              Container(
                padding: EdgeInsets.all(12),
                decoration: BoxDecoration(color: Colors.white.withOpacity(0.2), shape: BoxShape.circle),
                child: Icon(icon, size: 44, color: Colors.white),
              ),
              SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(_locationName ?? '', style: TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.bold)),
                  SizedBox(height: 4),
                  Text(label, style: TextStyle(color: Colors.white70)),
                ]),
              ),
              Text('${_weather!.temp.toStringAsFixed(1)}°', style: TextStyle(color: Colors.white, fontSize: 34, fontWeight: FontWeight.bold)),
            ],
          ),
          SizedBox(height: 16),
          Row(mainAxisAlignment: MainAxisAlignment.spaceAround, children: [
            _statColumn(Icons.beach_access, '${_weather!.windSpeed} m/s', 'Wind'),
            _statColumn(Icons.access_time, _weather!.time.split('T').last, 'Time'),
            _statColumn(Icons.thermostat, '${_weather!.temp.toStringAsFixed(1)}°C', 'Temp'),
          ]),
        ]),
      ),
    );
  }

  Widget _statColumn(IconData icon, String value, String label) {
    return Column(children: [
      Icon(icon, color: Colors.white70),
      SizedBox(height: 6),
      Text(value, style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
      SizedBox(height: 4),
      Text(label, style: TextStyle(color: Colors.white70, fontSize: 12)),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    // background tint depends on current weather code (if any)
    List<Color> background = [Color(0xFF0F172A), Color(0xFF0B2545)]; // default night-blue
    if (_weather != null) {
      final s = styleForCode(_weather!.weatherCode);
      final cols = s['colors'] as List<Color>;
      background = [cols.first.withOpacity(0.25), cols.last.withOpacity(0.25)];
    }

    return Scaffold(
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(colors: background, begin: Alignment.topCenter, end: Alignment.bottomCenter),
        ),
        child: SafeArea(
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: 16, vertical: 18),
            child: Column(children: [
              // Title
              Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('Weather Forecast', style: TextStyle(color: Colors.grey, fontSize: 20, fontWeight: FontWeight.bold)),
                  SizedBox(height: 4),
                ]),
                Icon(Icons.cloud, color: Colors.white70),
              ]),
              SizedBox(height: 18),
              _buildTopSearchBar(),
              SizedBox(height: 18),
              if (_error != null) ...[
                Container(
                  padding: EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  decoration: BoxDecoration(color: Colors.red.shade400, borderRadius: BorderRadius.circular(8)),
                  child: Row(children: [Icon(Icons.error_outline, color: Colors.white), SizedBox(width: 8), Expanded(child: Text(_error!, style: TextStyle(color: Colors.white)))]),
                ),
                SizedBox(height: 12),
              ],
              Expanded(
                child: Center(
                  child: SingleChildScrollView(
                    child: ConstrainedBox(
                      constraints: BoxConstraints(maxWidth: 700),
                      child: _buildWeatherCard(),
                    ),
                  ),
                ),
              ),
              SizedBox(height: 12),
              Text('Data from Open-Meteo · No API key required', style: TextStyle(color: Colors.white60, fontSize: 12)),
            ]),
          ),
        ),
      ),
    );
  }
}

// Simple model
class WeatherData {
  final double temp;
  final double windSpeed;
  final int weatherCode;
  final String time;
  final String description;

  WeatherData({
    required this.temp,
    required this.windSpeed,
    required this.weatherCode,
    required this.time,
    required this.description,
  });
}

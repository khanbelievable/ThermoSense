import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:geocoding/geocoding.dart';
import 'package:http/http.dart' as http;
import 'database_helper.dart';

import 'dart:io' show Platform;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  if (Platform.isWindows || Platform.isLinux) {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  }
  runApp(const AkilliKombinApp());
}

class AkilliKombinApp extends StatelessWidget {
  const AkilliKombinApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Akıllı Kombin Önerisi',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        brightness: Brightness.dark,
        scaffoldBackgroundColor: const Color(0xFF0F172A),
        colorScheme: ColorScheme.fromSeed(
          seedColor: Colors.tealAccent,
          brightness: Brightness.dark,
          surface: const Color(0xFF1E293B),
        ),
        useMaterial3: true,
        cardTheme: CardThemeData(
          color: const Color(0xFF1E293B),
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(24),
            side: BorderSide(color: Colors.white.withOpacity(0.05)),
          ),
        ),
      ),
      home: const PlaceListScreen(),
    );
  }
}

class PlaceEntry {
  final String name;
  final double sensorTemperature;
  final double? weatherTemperature;
  final double latitude;
  final double longitude;
  final String locationLabel;
  final String recommendation;
  final bool isIndoor;
  final int comfortScore;
  final List<String> aiInsights;

  PlaceEntry({
    required this.name,
    required this.sensorTemperature,
    this.weatherTemperature,
    required this.latitude,
    required this.longitude,
    required this.locationLabel,
    required this.recommendation,
    required this.isIndoor,
    required this.comfortScore,
    required this.aiInsights,
  });
}

class PlaceListScreen extends StatefulWidget {
  const PlaceListScreen({super.key});

  @override
  State<PlaceListScreen> createState() => _PlaceListScreenState();
}

class _PlaceListScreenState extends State<PlaceListScreen> {
  final List<PlaceEntry> _places = [];
  bool _isLoading = false;
  // Keys are injected at build/run time, e.g.:
  // flutter run --dart-define=THINGSPEAK_READ_KEY=xxx --dart-define=OPENROUTER_API_KEY=xxx
  static const String _channelId =
      String.fromEnvironment('THINGSPEAK_CHANNEL_ID', defaultValue: '3196360');
  static const String _readApiKey =
      String.fromEnvironment('THINGSPEAK_READ_KEY');
  static const int _fieldNumber = 1;
  static const String _openRouterKey =
      String.fromEnvironment('OPENROUTER_API_KEY');
  
  // Turkish month names
  static const List<String> _monthNames = [
    'Ocak', 'Şubat', 'Mart', 'Nisan', 'Mayıs', 'Haziran',
    'Temmuz', 'Ağustos', 'Eylül', 'Ekim', 'Kasım', 'Aralık'
  ];
  
  // Turkish time periods
  static const Map<String, String> _timePeriods = {
    'Sabah': 'Morning',
    'Öğlen': 'Afternoon',
    'Gece': 'Night',
  };

  @override
  void initState() {
    super.initState();
    _loadSavedPlaces();
  }

  Future<void> _loadSavedPlaces() async {
    try {
      final places = await DatabaseHelper().getSavedPlaces();
      debugPrint('Loaded ${places.length} places from DB');
      
      if (places.isEmpty) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Kayıtlı mekan bulunamadı. Lütfen yeni ekleyin.')),
        );
      }

      for (var p in places) {
        await _fetchAndAddPlace(
          p['name'] as String,
          p['latitude'] as double,
          p['longitude'] as double,
        );
      }
      
      if (places.isNotEmpty && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('${places.length} mekan geri yüklendi.')),
        );
      }
    } catch (e) {
      debugPrint('Error loading places: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Kayıtlı mekanlar yüklenemedi: $e')),
        );
      }
    }
  }
  
  // State for in-card dropdowns
  final Map<String, String> _selectedTimes = {};
  final Map<String, int> _selectedMonths = {};

  Future<void> _onCardPredict(PlaceEntry place) async {
    final timeDisplay = _selectedTimes[place.name] ?? 'Öğlen';
    final time = _timePeriods[timeDisplay] ?? 'Afternoon';
    final month = _selectedMonths[place.name] ?? DateTime.now().month;

    try {
      // 1. Get ML Temperature Prediction
      final prediction = await _fetchMLPrediction(
        place.name,
        time,
        month,
      );

      // 2. Get LLM Outfit Recommendation
      final recommendation = await _fetchAIRecommendation(
        place.name,
        prediction,
        time,
      );

      _showPredictionDetails(
        place.name,
        prediction,
        _AIResult(recommendation: recommendation, comfortScore: 0, insights: []),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Tahmin alınamadı: $e')),
      );
    }
  }

  Future<void> _fetchAndAddPlace(
      String name, double lat, double lng) async {
    try {
      final sensorTemp = await _readCurrentTemperature();
      final weatherTemp = await _fetchWeatherTemperature(lat, lng);

      final aiResult = await _runAIInference(
        sensorTemp,
        weatherTemp,
        DateTime.now(),
      );

      final placemark = await _getPlacemark(Position(
        latitude: lat,
        longitude: lng,
        timestamp: DateTime.now(),
        accuracy: 0,
        altitude: 0,
        altitudeAccuracy: 0,
        heading: 0,
        headingAccuracy: 0,
        speed: 0,
        speedAccuracy: 0,
      ));
      final locationLabel = _buildLocationLabel(placemark, Position(
          latitude: lat,
          longitude: lng,
          timestamp: DateTime.now(),
          accuracy: 0,
          altitude: 0,
          altitudeAccuracy: 0,
          heading: 0,
          headingAccuracy: 0,
          speed: 0,
          speedAccuracy: 0,
      ));

      setState(() {
        _places.add(PlaceEntry(
          name: name,
          sensorTemperature: sensorTemp,
          weatherTemperature: weatherTemp,
          latitude: lat,
          longitude: lng,
          locationLabel: locationLabel,
          recommendation: aiResult.recommendation,
          isIndoor: (sensorTemp - (weatherTemp ?? sensorTemp)).abs() > 2.5,
          comfortScore: aiResult.comfortScore,
          aiInsights: aiResult.insights,
        ));
      });
    } catch (e) {
      debugPrint('Error restoring place $name: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.checkroom_rounded, size: 28),
            SizedBox(width: 12),
            Text(
              'Akıllı Kombin',
              style: TextStyle(
                fontWeight: FontWeight.bold,
                letterSpacing: 0.5,
              ),
            ),
          ],
        ),
        centerTitle: true,
        elevation: 0,
        actions: [
          if (_isLoading)
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 16),
              child: Center(
                child: SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
              ),
            )
          else
            IconButton(
              icon: const Icon(Icons.add_location_alt_rounded),
              tooltip: 'Bulunduğum yeri ekle',
              onPressed: _onAddPlacePressed,
            ),
        ],
      ),
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFF0F172A), Color(0xFF1E1B4B)],
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: _places.isEmpty
              ? _buildEmptyState()
              : ListView.separated(
                  padding: const EdgeInsets.only(top: 16, bottom: 80),
                  itemCount: _places.length,
                  separatorBuilder: (context, index) => const SizedBox(height: 16),
                  itemBuilder: (context, index) {
                    final place = _places[index];
                    return _buildPlaceCard(place);
                  },
                ),
        ),
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.03),
              shape: BoxShape.circle,
            ),
            child: Icon(
              Icons.location_on_outlined,
              size: 64,
              color: Colors.tealAccent.withOpacity(0.5),
            ),
          ),
          const SizedBox(height: 24),
          const Text(
            'Henüz bir mekan eklemedin',
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.bold,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Konforunu takip etmek için sağ üstteki\n+ butonuna dokunarak bir mekan ekle.',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 14,
              color: Colors.white.withOpacity(0.6),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPlaceCard(PlaceEntry place) {
    return GestureDetector(
      onTap: () => _showPlaceDetails(place),
      child: Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: const Color(0xFF1E293B),
          borderRadius: BorderRadius.circular(24),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.2),
              blurRadius: 20,
              offset: const Offset(0, 10),
            ),
          ],
          border: Border.all(color: Colors.white.withOpacity(0.05)),
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              const Color(0xFF1E293B),
              const Color(0xFF1E293B).withOpacity(0.8),
            ],
          ),
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Text(
                        place.name,
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Material(
                        color: Colors.transparent,
                        child: InkWell(
                          onTap: () => _onLocationPresencePressed(place),
                          borderRadius: BorderRadius.circular(8),
                          child: Container(
                            padding: const EdgeInsets.all(4),
                            decoration: BoxDecoration(
                              color: Colors.tealAccent.withOpacity(0.1),
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(
                                color: Colors.tealAccent.withOpacity(0.3),
                                width: 1,
                              ),
                            ),
                            child: Icon(
                              Icons.check_circle_outline,
                              size: 18,
                              color: Colors.tealAccent.withOpacity(0.8),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      Icon(
                        Icons.location_on,
                        size: 14,
                        color: Colors.tealAccent.withOpacity(0.7),
                      ),
                      const SizedBox(width: 4),
                      Expanded(
                        child: Text(
                          place.locationLabel,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12,
                            color: Colors.white.withOpacity(0.5),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  if (place.isIndoor)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.tealAccent.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: Colors.tealAccent.withOpacity(0.2),
                        ),
                      ),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.home_outlined,
                            size: 14,
                            color: Colors.tealAccent,
                          ),
                          SizedBox(width: 6),
                          Text(
                            'İÇ MEKAN',
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.bold,
                              color: Colors.tealAccent,
                              letterSpacing: 0.5,
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(width: 16),
             // Prediction Controls
            Row(
              children: [
                Column(
                  children: [
                    // Month Dropdown
                    _buildCompactDropdown<int>(
                      value: _selectedMonths[place.name] ?? DateTime.now().month,
                      items: List.generate(12, (i) => i + 1),
                      labelBuilder: (m) => _monthNames[m - 1],
                      onChanged: (v) => setState(() => _selectedMonths[place.name] = v),
                    ),
                    const SizedBox(height: 4),
                    // Time Dropdown
                    _buildCompactDropdown<String>(
                      value: _selectedTimes[place.name] ?? 'Öğlen',
                      items: _timePeriods.keys.toList(),
                      labelBuilder: (t) => t,
                      onChanged: (v) => setState(() => _selectedTimes[place.name] = v),
                    ),
                  ],
                ),
                const SizedBox(width: 8),
                IconButton(
                  icon: const Icon(Icons.refresh, color: Colors.tealAccent),
                  onPressed: () => _onCardPredict(place),
                  tooltip: 'Tahmin Yap',
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCompactDropdown<T>({
    required T value,
    required List<T> items,
    required String Function(T) labelBuilder,
    required ValueChanged<T> onChanged,
  }) {
    return Container(
      height: 32,
      padding: const EdgeInsets.symmetric(horizontal: 8),
      decoration: BoxDecoration(
        color: Colors.black26,
        borderRadius: BorderRadius.circular(8),
      ),
      child: PopupMenuButton<T>(
        initialValue: value,
        onSelected: onChanged,
        itemBuilder: (context) => items
            .map((item) => PopupMenuItem<T>(
                  value: item,
                  height: 32,
                  child: Text(
                    labelBuilder(item),
                    style: const TextStyle(fontSize: 13, color: Colors.white),
                  ),
                ))
            .toList(),
        color: const Color(0xFF1E293B),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              labelBuilder(value),
              style: const TextStyle(fontSize: 12, color: Colors.white),
            ),
            const SizedBox(width: 4),
            const Icon(Icons.arrow_drop_down, size: 16, color: Colors.white70),
          ],
        ),
      ),
    );
  }

  Future<void> _onAddPlacePressed() async {
    setState(() {
      _isLoading = true;
    });

    try {
      final position = await _getCurrentPosition();
      final placemark = await _getPlacemark(position);
      final defaultName = _buildDefaultName(placemark, position);
      final locationLabel = _buildLocationLabel(placemark, position);

      final sensorTemperature = await _readCurrentTemperature();
      final weatherTemperature = await _fetchWeatherTemperature(
        position.latitude,
        position.longitude,
      );

      final aiResult = await _runAIInference(
        sensorTemperature,
        weatherTemperature,
        DateTime.now(),
      );

      if (!mounted) {
        return;
      }

      final chosenName = await _askForPlaceName(defaultName);

      if (chosenName == null) {
        return;
      }

      setState(() {
        _places.add(
          PlaceEntry(
            name: chosenName,
            sensorTemperature: sensorTemperature,
            weatherTemperature: weatherTemperature,
            latitude: position.latitude,
            longitude: position.longitude,
            locationLabel: locationLabel,
            recommendation: aiResult.recommendation,
            isIndoor: (sensorTemperature - (weatherTemperature ?? sensorTemperature)).abs() > 2.5,
            comfortScore: aiResult.comfortScore,
            aiInsights: aiResult.insights,
          ),
        );
      });

      // Log to SQLite Database
      await _saveTemperatureRecord(chosenName, sensorTemperature);
      await DatabaseHelper().insertPlace(
          chosenName, position.latitude, position.longitude);
    } catch (e) {
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Konum eklenemedi: $e')));
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  Future<void> _onLocationPresencePressed(PlaceEntry place) async {
    try {
      // Show brief loading feedback
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Row(
            children: [
              const SizedBox(
                width: 16,
                height: 16,
                child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
              ),
              const SizedBox(width: 12),
              Text('${place.name} için sıcaklık okunuyor...'),
            ],
          ),
          duration: const Duration(seconds: 2),
          backgroundColor: const Color(0xFF1E293B),
        ),
      );

      // Fetch current temperature from ThingSpeak
      final temperature = await _readCurrentTemperature();

      // Save using existing method
      await _saveTemperatureRecord(place.name, temperature);

      if (!mounted) return;

      // Show success confirmation
      ScaffoldMessenger.of(context).clearSnackBars();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Row(
            children: [
              const Icon(Icons.check_circle, color: Colors.tealAccent, size: 20),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  '✓ Şu an ${place.name}\'desin - ${temperature.toStringAsFixed(1)}°C kaydedildi',
                  style: const TextStyle(color: Colors.white),
                ),
              ),
            ],
          ),
          backgroundColor: Colors.tealAccent.withOpacity(0.2),
          duration: const Duration(seconds: 3),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      
      ScaffoldMessenger.of(context).clearSnackBars();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Sıcaklık okunamadı: $e'),
          backgroundColor: Colors.red.withOpacity(0.8),
        ),
      );
    }
  }


  Future<Position> _getCurrentPosition() async {
    final serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      throw Exception('Konum servisleri kapalı.');
    }

    LocationPermission permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied) {
        throw Exception('Konum izni reddedildi.');
      }
    }

    if (permission == LocationPermission.deniedForever) {
      throw Exception(
        'Konum izni kalıcı olarak reddedildi. '
        'Ayarlar > Uygulamalar > Konumdan el ile açman gerekiyor.',
      );
    }

    return Geolocator.getCurrentPosition(
      desiredAccuracy: LocationAccuracy.high,
    );
  }

  Future<Placemark?> _getPlacemark(Position position) async {
    try {
      final placemarks = await placemarkFromCoordinates(
        position.latitude,
        position.longitude,
      );
      if (placemarks.isEmpty) {
        return null;
      }
      return placemarks.first;
    } catch (_) {
      return null;
    }
  }

  String _buildDefaultName(Placemark? p, Position pos) {
    if (p == null) {
      return 'Konum (${pos.latitude.toStringAsFixed(4)}, '
          '${pos.longitude.toStringAsFixed(4)})';
    }

    final parts = <String>[];

    if (p.name != null && p.name!.isNotEmpty) {
      parts.add(p.name!);
    }
    if (p.locality != null && p.locality!.isNotEmpty) {
      parts.add(p.locality!);
    }

    if (parts.isEmpty) {
      return 'Konum (${pos.latitude.toStringAsFixed(4)}, '
          '${pos.longitude.toStringAsFixed(4)})';
    }

    return parts.join(', ');
  }

  String _buildLocationLabel(Placemark? p, Position pos) {
    if (p == null) {
      return 'Lat: ${pos.latitude.toStringAsFixed(4)}, '
          'Lon: ${pos.longitude.toStringAsFixed(4)}';
    }

    final parts = <String>[];

    if (p.street != null && p.street!.isNotEmpty) {
      parts.add(p.street!);
    }
    if (p.subLocality != null && p.subLocality!.isNotEmpty) {
      parts.add(p.subLocality!);
    }
    if (p.locality != null && p.locality!.isNotEmpty) {
      parts.add(p.locality!);
    }
    if (p.country != null && p.country!.isNotEmpty) {
      parts.add(p.country!);
    }

    if (parts.isEmpty) {
      return 'Lat: ${pos.latitude.toStringAsFixed(4)}, '
          'Lon: ${pos.longitude.toStringAsFixed(4)}';
    }

    return parts.join(', ');
  }

  Future<double> _readCurrentTemperature() async {
    // ThingSpeak örnek endpoint:
    // https://api.thingspeak.com/channels/{channelId}/fields/{fieldNumber}.json?api_key={readApiKey}&results=1

    final uri = Uri.https(
      'api.thingspeak.com',
      '/channels/$_channelId/fields/$_fieldNumber.json',
      {'api_key': _readApiKey, 'results': '1'},
    );

    final response = await http.get(uri).timeout(const Duration(seconds: 5));

    if (response.statusCode != 200) {
      throw Exception('ThingSpeak HTTP hatası: ${response.statusCode}');
    }

    final Map<String, dynamic> data =
        jsonDecode(response.body) as Map<String, dynamic>;

    final feeds = data['feeds'] as List<dynamic>?;
    if (feeds == null || feeds.isEmpty) {
      throw Exception('ThingSpeak: feed boş geldi.');
    }

    final lastFeed = feeds.last as Map<String, dynamic>;

    final String? rawValue = lastFeed['field$_fieldNumber'] as String?;

    if (rawValue == null || rawValue.isEmpty) {
      throw Exception('ThingSpeak: field$_fieldNumber boş.');
    }

    final value = double.tryParse(rawValue.replaceAll(',', '.'));
    if (value == null) {
      throw Exception('Sıcaklık değeri parse edilemedi: $rawValue');
    }

    return value;
  }

  Future<double?> _fetchWeatherTemperature(double lat, double lon) async {
    try {
      final uri = Uri.parse(
        'https://api.open-meteo.com/v1/forecast?latitude=$lat&longitude=$lon&current_weather=true',
      );
      final response = await http.get(uri).timeout(const Duration(seconds: 5));

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        return (data['current_weather']['temperature'] as num).toDouble();
      }
    } catch (e) {
      debugPrint('Hava durumu hatası: $e');
    }
    return null;
  }

  Future<_AIResult> _runAIInference(
      double sensor, double? weather, DateTime time) async {
    final isIndoor = (sensor - (weather ?? sensor)).abs() > 2.5;

    final prompt = """
Sen bir moda ve konfor asistanısın. Kullanıcının bulunduğu ortamın verileri şunlar:
- Sensör Sıcaklığı: $sensor°C
- Dış Hava Sıcaklığı: ${weather ?? 'Bilinmiyor'}°C
- Ortam: ${isIndoor ? 'İç Mekan' : 'Dış Mekan'}
- Zaman: ${time.hour}:${time.minute}

Bu verilere dayanarak kullanıcıya şık ve konforlu bir kıyafet kombin önerisi ver. 
Önerin kısa, öz ve samimi olsun. Maksimum 2-3 cümle.
Ayrıca bu ortam için 1 ile 100 arasında bir konfor skoru belirle.
Son olarak, bu durumla ilgili 2 adet kısa 'AI Insight' (içgörü) ekle.

Yanıtını şu JSON formatında ver:
{
  "comfortScore": 85,
  "insights": ["İçerisi dışarıya göre çok daha sıcak.", "Nem oranı ideal görünüyor."],
  "recommendation": "Hafif bir triko ve kot pantolon harika olur!"
}
""";

    try {
      final response = await http.post(
        Uri.parse('https://openrouter.ai/api/v1/chat/completions'),
        headers: {
          'Authorization': 'Bearer $_openRouterKey',
          'Content-Type': 'application/json',
          'HTTP-Referer': 'https://github.com/akilli-kombin',
        },
        body: jsonEncode({
          'model': 'deepseek/deepseek-chat',
          'messages': [
            {'role': 'user', 'content': prompt}
          ],
        }),
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(utf8.decode(response.bodyBytes));
        final content = data['choices'][0]['message']['content'];

        // Extract JSON from potential markdown blocks
        final jsonStr = content.contains('```json')
            ? content.split('```json')[1].split('```')[0]
            : content;

        final result = jsonDecode(jsonStr);

        return _AIResult(
          comfortScore: (result['comfortScore'] as num).toInt(),
          insights: List<String>.from(result['insights']),
          recommendation: result['recommendation'],
        );
      } else {
        debugPrint('OpenRouter Error: ${response.body}');
      }
    } catch (e) {
      debugPrint('AI Request Failed: $e');
    }

    // Fallback logic
    return _AIResult(
      comfortScore: 50,
      insights: ["AI bağlantısı kurulamadı.", "Yerel tahminler kullanılıyor."],
      recommendation:
          "Hava $sensor°C. ${sensor < 15 ? 'Kalın giyinmeyi unutma.' : 'Hafif bir şeyler tercih edebilirsin.'}",
    );
  }

  Future<String?> _askForPlaceName(String defaultName) async {
    final controller = TextEditingController();

    return showDialog<String>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('Mekan Adı Ekle'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'Bu konumu nasıl adlandırmak istersin?\n'
                'İstersen kendi adını yazabilir ya da GPS adını kullanabilirsin.',
              ),
              const SizedBox(height: 12),
              TextField(
                controller: controller,
                decoration: const InputDecoration(
                  labelText: 'Mekan adı',
                  hintText: 'Örn: Orta kafe, Fakülte kantin, Ev',
                  border: OutlineInputBorder(),
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.of(context).pop(defaultName);
              },
              child: Text('GPS Adını Kullan\n($defaultName)'),
            ),
            ElevatedButton(
              onPressed: () {
                final text = controller.text.trim();
                if (text.isEmpty) {
                  Navigator.of(context).pop(defaultName);
                } else {
                  Navigator.of(context).pop(text);
                }
              },
              child: const Text('Kaydet'),
            ),
          ],
        );
      },
    );
  }

  void _showPlaceDetails(PlaceEntry place) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) {
        return Container(
          height: MediaQuery.of(context).size.height * 0.75,
          decoration: const BoxDecoration(
            color: Color(0xFF1E293B),
            borderRadius: BorderRadius.vertical(top: Radius.circular(32)),
          ),
          child: Stack(
            children: [
              // Background Gradient Decoration
              Positioned(
                top: -100,
                right: -100,
                child: Container(
                  width: 300,
                  height: 300,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: Colors.tealAccent.withOpacity(0.05),
                  ),
                ),
              ),
              Column(
                children: [
                  const SizedBox(height: 12),
                  Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                  const SizedBox(height: 32),
                  Expanded(
                    child: ListView(
                      padding: const EdgeInsets.symmetric(horizontal: 24),
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    place.name,
                                    style: const TextStyle(
                                      fontSize: 28,
                                      fontWeight: FontWeight.bold,
                                      color: Colors.white,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    place.locationLabel,
                                    style: TextStyle(
                                      fontSize: 14,
                                      color: Colors.white.withOpacity(0.5),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            if (place.isIndoor)
                              Icon(
                                Icons.home_rounded,
                                color: Colors.tealAccent.withOpacity(0.5),
                                size: 32,
                              ),
                          ],
                        ),
                        const SizedBox(height: 40),
                        Row(
                          children: [
                            _buildLargeStat(
                              'SENSÖR',
                              '${place.sensorTemperature.toStringAsFixed(1)}°',
                              Colors.tealAccent,
                            ),
                            const SizedBox(width: 16),
                            if (place.weatherTemperature != null)
                              _buildLargeStat(
                                'HAVA DURUMU',
                                '${place.weatherTemperature!.toStringAsFixed(1)}°',
                                Colors.white.withOpacity(0.7),
                              ),
                          ],
                        ),
                        const SizedBox(height: 40),
                        const Text(
                          'AI KONFOR ANALİZİ',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                            letterSpacing: 2,
                            color: Colors.tealAccent,
                          ),
                        ),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 12,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.tealAccent.withOpacity(0.1),
                                borderRadius: BorderRadius.circular(16),
                              ),
                              child: Column(
                                children: [
                                  Text(
                                    '${place.comfortScore}%',
                                    style: const TextStyle(
                                      fontSize: 24,
                                      fontWeight: FontWeight.bold,
                                      color: Colors.tealAccent,
                                    ),
                                  ),
                                  const Text(
                                    'SKOR',
                                    style: TextStyle(
                                      fontSize: 8,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 16),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: place.aiInsights
                                    .map(
                                      (insight) => Padding(
                                        padding: const EdgeInsets.only(bottom: 4),
                                        child: Row(
                                          children: [
                                            Icon(
                                              Icons.auto_awesome,
                                              size: 10,
                                              color: Colors.tealAccent
                                                  .withOpacity(0.7),
                                            ),
                                            const SizedBox(width: 8),
                                            Expanded(
                                              child: Text(
                                                insight,
                                                style: TextStyle(
                                                  fontSize: 11,
                                                  color: Colors.white
                                                      .withOpacity(0.6),
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    )
                                    .toList(),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 32),
                        const Text(
                          'AI TAVSİYESİ',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                            letterSpacing: 2,
                            color: Colors.tealAccent,
                          ),
                        ),
                        const SizedBox(height: 12),
                        Container(
                          padding: const EdgeInsets.all(24),
                          decoration: BoxDecoration(
                            color: Colors.white.withOpacity(0.03),
                            borderRadius: BorderRadius.circular(24),
                            border: Border.all(
                              color: Colors.white.withOpacity(0.05),
                            ),
                          ),
                          child: Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: Colors.tealAccent.withOpacity(0.1),
                                  borderRadius: BorderRadius.circular(16),
                                ),
                                child: const Icon(
                                  Icons.checkroom_rounded,
                                  color: Colors.tealAccent,
                                  size: 24,
                                ),
                              ),
                              const SizedBox(width: 20),
                              Expanded(
                                child: Text(
                                  place.recommendation,
                                  style: const TextStyle(
                                    fontSize: 16,
                                    height: 1.5,
                                    color: Colors.white,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 32),
                        if (place.isIndoor)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 12,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.orangeAccent.withOpacity(0.1),
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(
                                color: Colors.orangeAccent.withOpacity(0.2),
                              ),
                            ),
                            child: const Row(
                              children: [
                                Icon(
                                  Icons.info_outline,
                                  color: Colors.orangeAccent,
                                  size: 18,
                                ),
                                SizedBox(width: 12),
                                Expanded(
                                  child: Text(
                                    'Bu konumun bir iç mekan olduğu tahmin ediliyor.',
                                    style: TextStyle(
                                      color: Colors.orangeAccent,
                                      fontSize: 12,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        const SizedBox(height: 40),
                      ],
                    ),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildLargeStat(String label, String value, Color color,
      {bool isExpanded = true}) {
    final content = Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.03),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: Colors.white.withOpacity(0.05)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.bold,
              letterSpacing: 1,
              color: Colors.white.withOpacity(0.3),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            value,
            style: TextStyle(
              fontSize: 32,
              fontWeight: FontWeight.bold,
              color: color,
            ),
          ),
        ],
      ),
    );

    if (isExpanded) {
      return Expanded(child: content);
    }
    return content;
  }

  Future<void> _saveTemperatureRecord(String locationName, double temp) async {
    final now = DateTime.now();
    final month = now.month;
    final hour = now.hour;

    String timeCategory;
    if (hour >= 6 && hour < 12) {
      timeCategory = 'Morning';
    } else if (hour >= 12 && hour < 18) {
      timeCategory = 'Afternoon';
    } else {
      timeCategory = 'Night';
    }

    final record = TemperatureRecord(
      locationName: locationName,
      temperature: temp,
      timeCategory: timeCategory,
      month: month,
      timestamp: now.toIso8601String(),
    );

    try {
      await DatabaseHelper().insertRecord(record);
      debugPrint('Saved record: ${record.toMap()}');
    } catch (e) {
      debugPrint('Error saving record: $e');
    }
  }

  Future<void> _onPredictPressed() async {
    final List<String> uniqueLocations =
        _places.map((p) => p.name).toSet().toList();

    if (uniqueLocations.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Tahmin için önce bir mekan eklemelisin.')),
      );
      return;
    }

    final result = await _showPredictionDialog(uniqueLocations);
    if (result == null) return;

    setState(() => _isLoading = true);

    try {
      final prediction = await _fetchMLPrediction(
        result['location'] as String,
        result['time_category'] as String,
        result['month'] as int,
      );

      final aiResult = await _runAIInference(
        prediction,
        null, // No outdoor weather for future prediction
        DateTime(2025, result['month'] as int, 1, 12, 0), // Use mid-day for AI
      );

      if (!mounted) return;

      _showPredictionDetails(
        result['location'] as String,
        prediction,
        aiResult,
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Tahmin alınamadı: $e')),
      );
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<Map<String, dynamic>?> _showPredictionDialog(
      List<String> locations) async {
    String selectedLocation = locations.first;
    String selectedTime = 'Afternoon';
    int selectedMonth = DateTime.now().month;

    return showDialog<Map<String, dynamic>>(
      context: context,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              title: const Text('Gelecek Tahmini'),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  DropdownButtonFormField<String>(
                    value: selectedLocation,
                    decoration: const InputDecoration(labelText: 'Mekan'),
                    items: locations
                        .map((l) =>
                            DropdownMenuItem(value: l, child: Text(l)))
                        .toList(),
                    onChanged: (v) =>
                        setDialogState(() => selectedLocation = v!),
                  ),
                  DropdownButtonFormField<String>(
                    value: selectedTime,
                    decoration: const InputDecoration(labelText: 'Vakit'),
                    items: ['Morning', 'Afternoon', 'Night']
                        .map((t) =>
                            DropdownMenuItem(value: t, child: Text(t)))
                        .toList(),
                    onChanged: (v) => setDialogState(() => selectedTime = v!),
                  ),
                  DropdownButtonFormField<int>(
                    value: selectedMonth,
                    decoration: const InputDecoration(labelText: 'Ay (1-12)'),
                    items: List.generate(
                        12,
                        (i) => DropdownMenuItem(
                            value: i + 1, child: Text('${i + 1}'))),
                    onChanged: (v) => setDialogState(() => selectedMonth = v!),
                  ),
                ],
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('İptal'),
                ),
                ElevatedButton(
                  onPressed: () => Navigator.pop(context, {
                    'location': selectedLocation,
                    'time_category': selectedTime,
                    'month': selectedMonth,
                  }),
                  child: const Text('Tahmin Al'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  Future<double> _fetchMLPrediction(
      String location, String timeCat, int month) async {
    final response = await http
        .post(
          Uri.parse('http://127.0.0.1:5000/predict'), // Use 127.0.0.1 for Windows/Simulator
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode({
            'location': location,
            'time_category': timeCat,
            'month': month,
          }),
        )
        .timeout(const Duration(seconds: 10));

    if (response.statusCode == 200) {
      final data = jsonDecode(response.body);
      return (data['prediction'] as num).toDouble();
    } else {
      final data = jsonDecode(response.body);
      throw Exception(data['error'] ?? 'Tahmin servisi hatası');
    }
  }

  Future<String> _fetchAIRecommendation(
      String location, double temp, String time) async {
    const promptTemplate = """
Sen bir stil danışmanısın. Aşağıdaki duruma göre kullanıcıya 1-2 cümlelik kısa, samimi ve net bir kıyafet önerisi ver.
Sadece öneriyi yaz, başlık veya ek açıklama koyma.

Konum: {LOCATION}
Tahmin Edilen Sıcaklık: {TEMP}°C
Zaman Dilimi: {TIME}

Öneri:
""";

    final prompt = promptTemplate
        .replaceAll('{LOCATION}', location)
        .replaceAll('{TEMP}', temp.toStringAsFixed(1))
        .replaceAll('{TIME}', time);

    try {
      final response = await http.post(
        Uri.parse('https://openrouter.ai/api/v1/chat/completions'),
        headers: {
          'Authorization': 'Bearer $_openRouterKey',
          'Content-Type': 'application/json',
          'HTTP-Referer': 'https://github.com/akilli-kombin',
        },
        body: jsonEncode({
          'model': 'deepseek/deepseek-chat',
          'messages': [
            {'role': 'user', 'content': prompt}
          ],
        }),
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(utf8.decode(response.bodyBytes));
        return data['choices'][0]['message']['content'].toString().trim();
      } else {
        debugPrint('OpenRouter Error: ${response.body}');
      }
    } catch (e) {
      debugPrint('AI Request Failed: $e');
    }

    // Fallback if AI fails
    if (temp < 10) return "Hava soğuk görünüyor, sıkı giyinmeyi unutma.";
    if (temp < 20) return "Mevsimlik bir şeyler giymek iyi olabilir.";
    return "Hava güzel, rahat kıyafetlerin tadını çıkar!";
  }

  void _showPredictionDetails(
      String location, double temp, _AIResult aiResult) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) {
        return Container(
          height: MediaQuery.of(context).size.height * 0.6,
          decoration: const BoxDecoration(
            color: Color(0xFF1E293B),
            borderRadius: BorderRadius.vertical(top: Radius.circular(32)),
          ),
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Center(
                    child: Text(
                      'Tahminime göre...',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 2,
                        color: Colors.tealAccent,
                      ),
                    ),
                  ),
                  const SizedBox(height: 32),
                  Text(
                    location,
                    style: const TextStyle(
                        fontSize: 24, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 16),
                  _buildLargeStat('TAHMİNİ SICAKLIK',
                      '${temp.toStringAsFixed(1)}°', Colors.tealAccent,
                      isExpanded: false),
                  const SizedBox(height: 32),
                  const Text('AI KOMBİN ÖNERİSİ',
                      style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
                  const SizedBox(height: 8),
                  Text(aiResult.recommendation),
                  const SizedBox(height: 24),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      onPressed: () => Navigator.pop(context),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.white.withOpacity(0.1),
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                      ),
                      child: const Text('Kapat'),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _AIResult {
  final int comfortScore;
  final List<String> insights;
  final String recommendation;

  _AIResult({
    required this.comfortScore,
    required this.insights,
    required this.recommendation,
  });
}

import 'dart:convert';
import 'dart:math' as math;
import 'package:http/http.dart' as http;
import '../core/config/app_config.dart';
import '../models/route_stop.dart';

class StopInsight {
  final String city;
  final double? latitude;
  final double? longitude;
  final List<String> placesToVisit;
  final List<String> localFood;
  final String travelTip;

  const StopInsight({
    required this.city,
    this.latitude,
    this.longitude,
    required this.placesToVisit,
    required this.localFood,
    required this.travelTip,
  });
}

/// Provides destination insights (places to visit, local food, coordinates)
/// and deterministic travel-time estimates between consecutive stops.
/// Falls back gracefully if network geocoding is unavailable.
class DestinationGuideService {
  DestinationGuideService._();

  static final Map<String, StopInsight> _curated = {
    'delhi': const StopInsight(
      city: 'New Delhi',
      latitude: 28.6139,
      longitude: 77.2090,
      placesToVisit: ['Humayun’s Tomb', 'India Gate & Kartavya Path', 'Lodhi Art District', 'Qutub Minar'],
      localFood: ['Chole Bhature in Paharganj', 'Paranthe Wali Gali', 'Kebabs at Jama Masjid'],
      travelTip: 'Use Delhi Metro Airport/Yellow Line to bypass morning traffic before trains.',
    ),
    'jaipur': const StopInsight(
      city: 'Jaipur',
      latitude: 26.9124,
      longitude: 75.7873,
      placesToVisit: ['Amber Fort', 'Hawa Mahal', 'Nahargarh Sunset Point', 'City Palace & Jantar Mantar'],
      localFood: ['Pyaz Kachori at Rawat', 'Dal Baati Churma', 'Lassi at Lassiwala MI Road'],
      travelTip: 'Book Amber Fort entry early (08:00) to avoid midday heat and tour bus crowds.',
    ),
    'ajmer': const StopInsight(
      city: 'Ajmer',
      latitude: 26.4499,
      longitude: 74.6399,
      placesToVisit: ['Ajmer Sharif Dargah', 'Ana Sagar Lake', 'Adhai Din Ka Jhonpra'],
      localFood: ['Sohan Halwa', 'Kadhi Kachori', 'Mawa Misri'],
      travelTip: 'Great 2–3 hour stopover on the Jaipur–Pushkar corridor; keep shoes in a small bag.',
    ),
    'pushkar': const StopInsight(
      city: 'Pushkar',
      latitude: 26.4897,
      longitude: 74.5511,
      placesToVisit: ['Pushkar Lake Ghats', 'Brahma Temple', 'Savitri Mata Ropeway Sunset'],
      localFood: ['Malpua at Sarafa Bazar', 'Falafel & Laffa wraps', 'Rose Gulkand shakes'],
      travelTip: 'Rent two-wheelers to explore the desert ridges; footwear isn’t allowed near the ghats.',
    ),
    'udaipur': const StopInsight(
      city: 'Udaipur',
      latitude: 24.5854,
      longitude: 73.7125,
      placesToVisit: ['City Palace', 'Lake Pichola Boat Ride', 'Ambrai Ghat', 'Monsoon Palace'],
      localFood: ['Dal Baati at Krishna Dal Bati', 'Mirchi Bada', 'Rooftop thali overlooking Pichola'],
      travelTip: 'Old City lanes are narrow—prefer walking or auto-rickshaws over cabs near Lal Ghat.',
    ),
    'jodhpur': const StopInsight(
      city: 'Jodhpur',
      latitude: 26.2389,
      longitude: 73.0243,
      placesToVisit: ['Mehrangarh Fort', 'Jaswant Thada', 'Toorji Ka Jhalra Stepwell'],
      localFood: ['Mirchi Vada at Janata Sweet Home', 'Makhaniya Lassi', 'Mawa Kachori'],
      travelTip: 'Sunrise from Pachetia Hill gives the best blue-city view.',
    ),
    'goa': const StopInsight(
      city: 'Goa',
      latitude: 15.2993,
      longitude: 74.1240,
      placesToVisit: ['Fontainhas Latin Quarter', 'Chapora Fort', 'Palolem & Agonda Beaches'],
      localFood: ['Fish Thali & Xacuti', 'Bebinca', 'Poee & Cafreal'],
      travelTip: 'Rent scooters with valid licenses; taxis do not run on meters across North–South Goa.',
    ),
    'manali': const StopInsight(
      city: 'Manali',
      latitude: 32.2432,
      longitude: 77.1892,
      placesToVisit: ['Old Manali', 'Solang Valley', 'Atal Tunnel & Sissu', 'Hadimba Temple'],
      localFood: ['Siddu with walnut chutney', 'River trout', 'Tibetan Thukpa'],
      travelTip: 'Keep buffer hours for mountain weather delays on NH-3.',
    ),
    'mumbai': const StopInsight(
      city: 'Mumbai',
      latitude: 19.0760,
      longitude: 72.8777,
      placesToVisit: ['Marine Drive', 'Kala Ghoda Art Precinct', 'Gateway of India & Elephanta'],
      localFood: ['Vada Pav', 'Pav Bhaji', 'Irani Cafe Bun Maska & Chai'],
      travelTip: 'Local trains & Aqua Line Metro beat South Mumbai rush-hour cabs.',
    ),
    'bengaluru': const StopInsight(
      city: 'Bengaluru',
      latitude: 12.9716,
      longitude: 77.5946,
      placesToVisit: ['Cubbon Park', 'Lalbagh Botanical Garden', 'Church Street & Indiranagar'],
      localFood: ['Benne Masala Dosa', 'Filter Kaapi', 'Bisi Bele Bath'],
      travelTip: 'Allow extra airport transfer time via Hebbal flyover.',
    ),
  };

  static StopInsight getInsight(String stopName) {
    final normalized = stopName.trim().toLowerCase();
    for (final entry in _curated.entries) {
      if (normalized.contains(entry.key)) {
        return entry.value;
      }
    }
    return StopInsight(
      city: stopName,
      placesToVisit: [
        'Historic Old Quarter & Central Market',
        'Sunset viewpoint or waterfront promenade',
        'Local museum or heritage landmark',
      ],
      localFood: [
        'Regional thali / street food market',
        'Local morning bakery & chai/coffee spot',
      ],
      travelTip: 'Pin offline maps and verify first/last transit timings before arrival.',
    );
  }

  /// Live coordinate lookup: uses Google Maps Geocoding API when configured,
  /// falling back gracefully to OpenStreetMap Nominatim and curated coordinates.
  static Future<(double, double)?> geocodeCity(String name) async {
    final curated = getInsight(name);
    if (curated.latitude != null && curated.longitude != null) {
      return (curated.latitude!, curated.longitude!);
    }

    if (AppConfig.hasGoogleMaps) {
      try {
        final uri = Uri.https('maps.googleapis.com', '/maps/api/geocode/json', {
          'address': name,
          'key': AppConfig.googleMapsApiKey,
        });
        final resp = await http.get(uri).timeout(const Duration(seconds: 4));
        if (resp.statusCode == 200) {
          final data = jsonDecode(resp.body) as Map<String, dynamic>;
          final results = data['results'] as List<dynamic>?;
          if (results != null && results.isNotEmpty) {
            final loc = (results.first as Map<String, dynamic>)['geometry']?['location']
                as Map<String, dynamic>?;
            final lat = (loc?['lat'] as num?)?.toDouble();
            final lon = (loc?['lng'] as num?)?.toDouble();
            if (lat != null && lon != null) return (lat, lon);
          }
        }
      } catch (_) {
        // Fall through gracefully to Nominatim
      }
    }

    try {
      final uri = Uri.https('nominatim.openstreetmap.org', '/search', {
        'q': name,
        'format': 'json',
        'limit': '1',
      });
      final resp = await http.get(uri, headers: {'User-Agent': 'TripSplitApp/1.0'}).timeout(
        const Duration(seconds: 4),
      );
      if (resp.statusCode == 200) {
        final list = jsonDecode(resp.body) as List<dynamic>;
        if (list.isNotEmpty) {
          final first = list.first as Map<String, dynamic>;
          final lat = double.tryParse(first['lat']?.toString() ?? '');
          final lon = double.tryParse(first['lon']?.toString() ?? '');
          if (lat != null && lon != null) return (lat, lon);
        }
      }
    } catch (_) {
      // Graceful fallback when offline or rate-limited
    }
    return null;
  }

  /// Builds a Google Maps Embed Directions URL for multi-stop routes.
  static String? buildGoogleEmbedUrl(List<RouteStop> stops) {
    if (!AppConfig.hasGoogleMaps || stops.isEmpty) return null;
    if (stops.length == 1) {
      return Uri.https('www.google.com', '/maps/embed/v1/place', {
        'key': AppConfig.googleMapsApiKey,
        'q': stops.first.name,
      }).toString();
    }

    final origin = _stopQuery(stops.first);
    final destination = _stopQuery(stops.last);
    final waypoints = stops.length > 2
        ? stops.sublist(1, stops.length - 1).map(_stopQuery).join('|')
        : '';

    final mode = _googleMode(stops[1].travelModeFromPrev);
    final params = <String, String>{
      'key': AppConfig.googleMapsApiKey,
      'origin': origin,
      'destination': destination,
      'mode': mode,
    };
    if (waypoints.isNotEmpty) {
      params['waypoints'] = waypoints;
    }

    return Uri.https('www.google.com', '/maps/embed/v1/directions', params).toString();
  }

  /// Builds a shareable Google Maps web URL for opening the multi-stop route externally.
  static String buildExternalGoogleMapsUrl(List<RouteStop> stops) {
    if (stops.isEmpty) return 'https://www.google.com/maps';
    if (stops.length == 1) {
      return Uri.https('www.google.com', '/maps/search/', {
        'api': '1',
        'query': stops.first.name,
      }).toString();
    }
    final params = <String, String>{
      'api': '1',
      'origin': _stopQuery(stops.first),
      'destination': _stopQuery(stops.last),
      'travelmode': _googleMode(stops[1].travelModeFromPrev),
    };
    if (stops.length > 2) {
      params['waypoints'] = stops.sublist(1, stops.length - 1).map(_stopQuery).join('|');
    }
    return Uri.https('www.google.com', '/maps/dir/', params).toString();
  }

  static String _stopQuery(RouteStop s) {
    if (s.latitude != null && s.longitude != null) {
      return '${s.latitude},${s.longitude}';
    }
    return s.name;
  }

  static String _googleMode(TravelMode? mode) {
    switch (mode) {
      case TravelMode.walking:
        return 'walking';
      case TravelMode.bike:
        return 'bicycling';
      case TravelMode.bus:
      case TravelMode.train:
        return 'transit';
      case TravelMode.car:
      case TravelMode.flight:
      case null:
        return 'driving';
    }
  }

  /// Estimates distance in km between two stops if coordinates exist.
  static double? distanceKm(RouteStop a, RouteStop b) {
    final lat1 = a.latitude ?? getInsight(a.name).latitude;
    final lon1 = a.longitude ?? getInsight(a.name).longitude;
    final lat2 = b.latitude ?? getInsight(b.name).latitude;
    final lon2 = b.longitude ?? getInsight(b.name).longitude;
    if (lat1 == null || lon1 == null || lat2 == null || lon2 == null) return null;

    const r = 6371.0;
    final dLat = _deg2rad(lat2 - lat1);
    final dLon = _deg2rad(lon2 - lon1);
    final h = math.sin(dLat / 2) * math.sin(dLat / 2) +
        math.cos(_deg2rad(lat1)) * math.cos(_deg2rad(lat2)) * math.sin(dLon / 2) * math.sin(dLon / 2);
    return 2 * r * math.atan2(math.sqrt(h), math.sqrt(1 - h));
  }

  /// Estimates realistic leg travel time label based on distance & travel mode.
  static String estimateLegDuration(RouteStop from, RouteStop to, TravelMode mode) {
    final km = distanceKm(from, to);
    if (km == null) {
      switch (mode) {
        case TravelMode.flight:
          return '~1.5–2h flight';
        case TravelMode.train:
          return '~4–6h rail';
        case TravelMode.car:
          return '~2–4h drive';
        case TravelMode.bus:
          return '~3–5h coach';
        case TravelMode.bike:
          return '~1–2h ride';
        case TravelMode.walking:
          return '~30–60m walk';
      }
    }

    final speedKmh = switch (mode) {
      TravelMode.flight => 650.0,
      TravelMode.train => 68.0,
      TravelMode.car => 54.0,
      TravelMode.bus => 45.0,
      TravelMode.bike => 38.0,
      TravelMode.walking => 4.5,
    };
    final hours = (km / speedKmh) + (mode == TravelMode.flight ? 1.0 : 0.0);
    final totalMins = (hours * 60).round();
    final h = totalMins ~/ 60;
    final m = totalMins % 60;
    final distLabel = '${km.round()} km';
    if (h == 0) return '$distLabel • ~${m}m';
    if (m < 10) return '$distLabel • ~${h}h';
    return '$distLabel • ~${h}h ${m}m';
  }

  static double _deg2rad(double deg) => deg * (math.pi / 180.0);
}

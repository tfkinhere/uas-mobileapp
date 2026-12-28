import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

class INatPhoto {
  const INatPhoto({required this.url});

  final String url;
}

class _Job {
  _Job(this.query);

  final String query;
  final Completer<INatPhoto?> completer = Completer<INatPhoto?>();
}

/// Reads taxon photos from iNaturalist. Public taxon data does not require login.
///
/// - Found photo URLs are saved on disk, so they appear instantly next launch.
/// - Network requests are rate limited (1 per [_gap]) as iNaturalist asks.
/// - Pending requests are served newest-first (LIFO), so the cards the user
///   is looking at right now are loaded before ones they scrolled past.
class INatPhotoService {
  INatPhotoService({http.Client? client}) : _client = client ?? http.Client();

  static const _prefsKey = 'inat_photo_cache_v1';
  static const _gap = Duration(milliseconds: 1100);

  final http.Client _client;
  final Map<String, INatPhoto> _memory = {};
  final Map<String, Future<INatPhoto?>> _inFlight = {};
  final List<_Job> _stack = [];
  Future<void>? _diskLoad;
  SharedPreferences? _prefs;
  bool _working = false;
  bool _closed = false;
  DateTime? _lastRequestAt;
  Timer? _saveTimer;

  Future<void> _loadDisk() => _diskLoad ??= () async {
        try {
          _prefs = await SharedPreferences.getInstance();
          final raw = _prefs!.getString(_prefsKey);
          if (raw == null) return;
          final decoded = jsonDecode(raw);
          if (decoded is Map) {
            decoded.forEach((key, value) {
              if (value is String && value.isNotEmpty) {
                _memory[key.toString()] = INatPhoto(url: value);
              }
            });
          }
        } catch (_) {
          // Corrupt cache is simply ignored.
        }
      }();

  /// Synchronous lookup; returns null if the photo is not loaded yet.
  INatPhoto? cached(String scientificName, {String? commonName}) {
    final query = _queryFor(scientificName, commonName);
    return query.isEmpty ? null : _memory[query.toLowerCase()];
  }

  String _queryFor(String scientificName, String? commonName) =>
      scientificName.trim().isNotEmpty
          ? scientificName.trim()
          : (commonName ?? '').trim();

  Future<INatPhoto?> photoFor(String scientificName, {String? commonName}) {
    final query = _queryFor(scientificName, commonName);
    if (query.isEmpty) return Future.value(null);
    final key = query.toLowerCase();

    final hit = _memory[key];
    if (hit != null) return Future.value(hit);

    return _inFlight.putIfAbsent(key, () {
      final job = _Job(query);
      _loadDisk().then((_) {
        final saved = _memory[key];
        if (saved != null) {
          job.completer.complete(saved);
        } else {
          _stack.add(job); // newest request is served first
          _work();
        }
      });
      return job.completer.future.whenComplete(() => _inFlight.remove(key));
    });
  }

  Future<void> _work() async {
    if (_working) return;
    _working = true;
    try {
      while (_stack.isNotEmpty && !_closed) {
        final job = _stack.removeLast();
        final last = _lastRequestAt;
        if (last != null) {
          final wait = _gap - DateTime.now().difference(last);
          if (wait > Duration.zero) await Future<void>.delayed(wait);
        }
        _lastRequestAt = DateTime.now();
        final photo = await _fetchPhoto(job.query);
        if (photo != null) {
          _memory[job.query.toLowerCase()] = photo;
          _scheduleSave();
        }
        job.completer.complete(photo);
      }
    } finally {
      _working = false;
    }
  }

  void _scheduleSave() {
    _saveTimer?.cancel();
    _saveTimer = Timer(const Duration(seconds: 2), () {
      final data = {for (final e in _memory.entries) e.key: e.value.url};
      _prefs?.setString(_prefsKey, jsonEncode(data));
    });
  }

  Future<INatPhoto?> _fetchPhoto(String query) async {
    try {
      final uri = Uri.https('api.inaturalist.org', '/v1/taxa', {
        'q': query,
        'per_page': '5',
      });
      final response = await _client.get(uri, headers: const {
        'Accept': 'application/json',
      });
      if (response.statusCode < 200 || response.statusCode >= 300) return null;

      final decoded = jsonDecode(response.body);
      if (decoded is! Map || decoded['results'] is! List) return null;
      final results = decoded['results'] as List;
      for (final result in results.whereType<Map>()) {
        final photo = result['default_photo'];
        if (photo is! Map) continue;
        final url = (photo['medium_url'] ?? photo['square_url'] ?? '').toString();
        if (url.isEmpty) continue;
        return INatPhoto(url: url);
      }
    } catch (_) {
      // Keep animal profiles usable when iNaturalist is unavailable.
    }
    return null;
  }

  void close() {
    _closed = true;
    _saveTimer?.cancel();
    // Flush any unsaved photos before shutting down.
    if (_memory.isNotEmpty) {
      _prefs?.setString(
          _prefsKey, jsonEncode({for (final e in _memory.entries) e.key: e.value.url}));
    }
    for (final job in _stack) {
      job.completer.complete(null);
    }
    _stack.clear();
    _client.close();
  }
}

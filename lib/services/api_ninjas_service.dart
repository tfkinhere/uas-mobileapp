import 'dart:convert';

import 'package:http/http.dart' as http;

import '../models/animal.dart';

class ApiNinjasService {
  ApiNinjasService({http.Client? client}) : _client = client ?? http.Client();

  static const _baseUrl = 'api.api-ninjas.com';

  // For a class project. Replace with a newly rotated key if the current key
  // has been exposed. Do not use a client-side key for a public production app.
  static const apiKey = 'UnC15iy2oxQThMuwB3J8ueLg1IVNUV7IP8YazaTm';

  static const featuredSearches = <String, List<String>>{
    'Mammals': [
      'lion', 'elephant', 'hippopotamus', 'zebra', 'bear',
      'monkey', 'whale', 'kangaroo', 'deer', 'bat',
    ],
    'Birds': [
      'eagle', 'owl', 'penguin', 'parrot', 'flamingo',
      'duck', 'hawk', 'crow', 'pigeon', 'woodpecker',
    ],
    'Reptiles': [
      'crocodile', 'turtle', 'snake', 'lizard', 'gecko',
      'iguana', 'chameleon', 'alligator', 'monitor lizard', 'tortoise',
    ],
    'Amphibians': [
      'frog', 'toad', 'salamander', 'newt', 'axolotl',
      'tree frog', 'bullfrog', 'poison dart frog', 'caecilian', 'glass frog',
    ],
    'Fish & Marine': [
      'shark', 'dolphin', 'octopus', 'tuna', 'salmon',
      'ray', 'seahorse', 'eel', 'jellyfish', 'clownfish',
      'trout', 'catfish', 'carp', 'piranha', 'cod', 'swordfish',
      'manta ray', 'stingray', 'anglerfish',
    ],
    'Insects': [
      'butterfly', 'bee', 'ant', 'beetle', 'dragonfly',
      'moth', 'mosquito', 'mantis', 'grasshopper', 'wasp',
    ],
    'Other Wildlife': [
      'spider', 'scorpion', 'crab', 'lobster', 'snail',
      'starfish', 'centipede', 'millipede', 'jellyfish', 'earthworm',
    ],
  };

  final http.Client _client;

  Future<List<Animal>> searchAnimals(String name) async {
    if (name.trim().isEmpty) return const [];
    final uri = Uri.https(_baseUrl, '/v1/animals', {'name': name.trim()});
    final response = await _client.get(
      uri,
      headers: {
        'Accept': 'application/json',
        'X-Api-Key': apiKey,
      },
    );
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw ApiNinjasException(_errorMessage(response));
    }

    final decoded = jsonDecode(response.body);
    if (decoded is! List) {
      throw const ApiNinjasException('Unexpected response from Animals API.');
    }
    return decoded
        .whereType<Map<String, dynamic>>()
        .map(Animal.fromJson)
        .toList();
  }

  Future<Map<String, List<Animal>>> loadFeatured() async {
    final entries = await Future.wait(
      featuredSearches.entries.map(
        (entry) async => MapEntry(
          entry.key,
          await loadCategoryAnimals(entry.key, entry.value),
        ),
      ),
    );
    final result = <String, List<Animal>>{};
    for (final entry in entries) {
      result[entry.key] = _unique(entry.value);
    }
    return result;
  }

  /// Searches several representative names, collecting unique profiles for
  /// one taxonomy group until [limit] is reached or the query list is exhausted.
  Future<List<Animal>> loadCategoryAnimals(
    String category,
    List<String> queries, {
    int limit = 50,
  }) async {
    final found = <String, Animal>{};
    Object? lastError;
    for (final query in queries) {
      try {
        final matches = await searchAnimals(query);
        for (final animal in matches) {
          if (animal.category == category) {
            found.putIfAbsent(animal.id.toLowerCase(), () => animal);
          }
        }
      } catch (error) {
        lastError = error;
      }
      if (found.length >= limit) break;
    }
    if (found.isEmpty && lastError != null) throw lastError;
    return found.values.take(limit).toList();
  }

  String _errorMessage(http.Response response) {
    if (response.statusCode == 401 || response.statusCode == 403) {
      return 'API key is invalid or unauthorized. Check the API Ninjas key.';
    }
    if (response.statusCode == 429) {
      return 'API quota or rate limit reached. Try again later.';
    }
    try {
      final decoded = jsonDecode(response.body);
      if (decoded is Map && decoded['error'] != null) {
        return decoded['error'].toString();
      }
    } catch (_) {
      // Use a generic status message when the response is not JSON.
    }
    return 'Animals API returned HTTP ${response.statusCode}.';
  }

  List<Animal> _unique(List<Animal> animals) {
    final seen = <String>{};
    return animals.where((animal) => seen.add(animal.id.toLowerCase())).toList();
  }

  void close() => _client.close();
}

class ApiNinjasException implements Exception {
  const ApiNinjasException(this.message);
  final String message;

  @override
  String toString() => message;
}

class Animal {
  const Animal({
    required this.name,
    required this.scientificName,
    required this.taxonomy,
    required this.locations,
    required this.characteristics,
  });

  final String name;
  final String scientificName;
  final Map<String, dynamic> taxonomy;
  final List<String> locations;
  final Map<String, dynamic> characteristics;

  String get id => scientificName.isNotEmpty ? scientificName : name;
  String get category => groupForClass(taxonomy['class']?.toString() ?? '');
  String get className => taxonomy['class']?.toString() ?? 'Unknown class';
  String get habitat => characteristics['habitat']?.toString() ?? '';
  String get diet => characteristics['diet']?.toString() ?? '';

  factory Animal.fromJson(Map<String, dynamic> json) {
    final rawTaxonomy = json['taxonomy'];
    final rawCharacteristics = json['characteristics'];
    return Animal(
      name: (json['name'] ?? 'Unknown animal').toString(),
      scientificName:
          (rawTaxonomy is Map ? rawTaxonomy['scientific_name'] : null)
                  ?.toString() ??
              '',
      taxonomy: rawTaxonomy is Map
          ? Map<String, dynamic>.from(rawTaxonomy)
          : const {},
      locations: (json['locations'] as List<dynamic>? ?? const [])
          .map((item) => item.toString())
          .toList(),
      characteristics: rawCharacteristics is Map
          ? Map<String, dynamic>.from(rawCharacteristics)
          : const {},
    );
  }

  factory Animal.fromStoredJson(Map<String, dynamic> json) => Animal(
        name: (json['name'] ?? 'Unknown animal').toString(),
        scientificName: (json['scientificName'] ?? '').toString(),
        taxonomy: Map<String, dynamic>.from(
            json['taxonomy'] as Map? ?? const {}),
        locations: (json['locations'] as List<dynamic>? ?? const [])
            .map((item) => item.toString())
            .toList(),
        characteristics: Map<String, dynamic>.from(
            json['characteristics'] as Map? ?? const {}),
      );

  Map<String, dynamic> toJson() => {
        'name': name,
        'scientificName': scientificName,
        'taxonomy': taxonomy,
        'locations': locations,
        'characteristics': characteristics,
      };

  static String groupForClass(String value) {
    final normalized = value.toLowerCase();
    if (normalized == 'mammalia' || normalized.contains('mammal')) {
      return 'Mammals';
    }
    if (normalized == 'aves' || normalized.contains('bird')) return 'Birds';
    if (normalized == 'reptilia' || normalized.contains('reptile')) {
      return 'Reptiles';
    }
    if (normalized == 'amphibia' || normalized.contains('amphib')) {
      return 'Amphibians';
    }
    if (normalized == 'insecta' || normalized.contains('insect')) {
      return 'Insects';
    }
    if (normalized.contains('fish') ||
        normalized.contains('actinopterygii') ||
        normalized.contains('chondrichthyes') ||
        normalized.contains('myxini') ||
        normalized.contains('cephalaspidomorphi')) {
      return 'Fish & Marine';
    }
    return 'Other Wildlife';
  }
}

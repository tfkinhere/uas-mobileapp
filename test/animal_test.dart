import 'package:flutter_test/flutter_test.dart';
import 'package:uas_hewan/models/animal.dart';

void main() {
  test('parses API Ninjas taxonomy and characteristics', () {
    final animal = Animal.fromJson({
      'name': 'Cheetah',
      'taxonomy': {
        'class': 'Mammalia',
        'scientific_name': 'Acinonyx jubatus',
      },
      'locations': ['Africa', 'Asia'],
      'characteristics': {
        'habitat': 'Open grassland',
        'diet': 'Carnivore',
      },
    });

    expect(animal.name, 'Cheetah');
    expect(animal.scientificName, 'Acinonyx jubatus');
    expect(animal.category, 'Mammals');
    expect(animal.habitat, 'Open grassland');
    expect(animal.locations, ['Africa', 'Asia']);
  });

  test('maps API class values to dashboard groups', () {
    expect(Animal.groupForClass('Aves'), 'Birds');
    expect(Animal.groupForClass('Reptilia'), 'Reptiles');
    expect(Animal.groupForClass('Actinopterygii'), 'Fish & Marine');
  });
}

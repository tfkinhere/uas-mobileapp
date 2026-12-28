import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'models/animal.dart';
import 'services/api_ninjas_service.dart';
import 'services/inat_photo_service.dart';

void main() => runApp(const WildlifeAtlasApp());

const _ink = Color(0xFF111111);
const _purple = Color(0xFF111111);
const _canvas = Color(0xFFF7F7F7);
const _muted = Color(0xFF737373);

const _categories = <String>[
  'Mammals',
  'Birds',
  'Reptiles',
  'Amphibians',
  'Fish & Marine',
  'Insects',
  'Other Wildlife',
];

const _categoryImageQueries = <String, String>{
  'Mammals': 'Mammalia',
  'Birds': 'Aves',
  'Reptiles': 'Crocodylus niloticus',
  'Amphibians': 'Amphibia',
  'Fish & Marine': 'Actinopterygii',
  'Insects': 'Insecta',
  'Other Wildlife': 'Animalia',
};

const _categoryColors = <String, Color>{
  'Mammals': _purple,
  'Birds': _purple,
  'Reptiles': _purple,
  'Amphibians': _purple,
  'Fish & Marine': _purple,
  'Insects': _purple,
  'Other Wildlife': _purple,
};

class WildlifeAtlasApp extends StatelessWidget {
  const WildlifeAtlasApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'Wildlife Atlas',
        debugShowCheckedModeBanner: false,
        theme: ThemeData(
          useMaterial3: true,
          scaffoldBackgroundColor: _canvas,
          colorScheme: ColorScheme.fromSeed(seedColor: _purple),
          fontFamily: 'Arial',
        ),
        home: const AnimalDashboard(),
      );
}

class AnimalDashboard extends StatefulWidget {
  const AnimalDashboard({super.key, this.autoLoad = true});

  /// Allows the dashboard UI to be tested without making network requests.
  final bool autoLoad;

  @override
  State<AnimalDashboard> createState() => _AnimalDashboardState();
}

class _AnimalDashboardState extends State<AnimalDashboard> {
  static const _categoryTarget = 50;
  static const _animalCacheKey = 'animal_category_cache_v1';

  final _api = ApiNinjasService();
  final _inat = INatPhotoService();
  final _searchController = TextEditingController();
  final _searchFocus = FocusNode();
  final Map<String, List<Animal>> _animalsByCategory = {};
  final Map<String, String> _categoryErrors = {};
  final Map<String, Animal> _favorites = {};
  final Map<String, INatPhoto> _animalPhotos = {};
  final Map<String, INatPhoto> _categoryPhotos = {};
  List<Animal> _searchResults = [];
  bool _loading = false;
  bool _searching = false;
  bool _showFavorites = false;
  bool _sidebarExpanded = true;
  String _searchText = '';
  String _selectedCategory = 'All animals';
  String? _searchError;

  @override
  void initState() {
    super.initState();
    _loadFavorites();
    if (widget.autoLoad) _prepareCollection();
  }

  @override
  void dispose() {
    _api.close();
    _inat.close();
    _searchController.dispose();
    _searchFocus.dispose();
    super.dispose();
  }

  List<Animal> get _allAnimals {
    final unique = <String, Animal>{};
    for (final group in _animalsByCategory.values) {
      for (final animal in group) {
        unique[animal.id.toLowerCase()] = animal;
      }
    }
    return unique.values.toList();
  }

  bool get _hasTargetCollection => ApiNinjasService.featuredSearches.keys.every(
        (category) =>
            (_animalsByCategory[category]?.length ?? 0) >= _categoryTarget,
      );

  Future<void> _loadFavorites() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() {
      for (final encoded in prefs.getStringList('animal_favorites') ?? []) {
        try {
          final animal =
              Animal.fromStoredJson(jsonDecode(encoded) as Map<String, dynamic>);
          _favorites[animal.id.toLowerCase()] = animal;
        } catch (_) {
          // Ignore old or malformed saved items.
        }
      }
    });
  }

  Future<void> _prepareCollection() async {
    await _loadCachedAnimals();
    if (mounted && !_hasTargetCollection) await _loadFeatured();
  }

  Future<void> _loadCachedAnimals() async {
    final prefs = await SharedPreferences.getInstance();
    final encoded = prefs.getString(_animalCacheKey);
    if (encoded == null) return;
    try {
      final decoded = jsonDecode(encoded);
      if (decoded is! Map || !mounted) return;
      final grouped = <String, List<Animal>>{};
      for (final value in decoded.values) {
        if (value is! List) continue;
        for (final item in value.whereType<Map>()) {
          final animal = Animal.fromStoredJson(Map<String, dynamic>.from(item));
          final list = grouped.putIfAbsent(animal.category, () => []);
          if (!list.any((saved) => saved.id.toLowerCase() == animal.id.toLowerCase())) {
            list.add(animal);
          }
        }
      }
      if (grouped.isNotEmpty) {
        setState(() {
          _animalsByCategory
            ..clear()
            ..addAll(grouped);
        });
        unawaited(_loadCategoryPhotos());
      }
    } catch (_) {
      // Ignore malformed local cache and fetch a fresh collection.
    }
  }

  Future<void> _saveAnimalCollection() async {
    final prefs = await SharedPreferences.getInstance();
    final data = <String, List<Map<String, dynamic>>>{
      for (final entry in _animalsByCategory.entries)
        entry.key: entry.value.map((animal) => animal.toJson()).toList(),
    };
    await prefs.setString(_animalCacheKey, jsonEncode(data));
  }

  Future<void> _loadFeatured() async {
    setState(() {
      _loading = true;
      _categoryErrors.clear();
    });
    final jobs = ApiNinjasService.featuredSearches.entries.map((entry) async {
      try {
        return (
          category: entry.key,
          animals: await _api.loadCategoryAnimals(
            entry.key,
            entry.value,
            limit: _categoryTarget,
          ),
          error: null as String?,
        );
      } catch (error) {
        return (
          category: entry.key,
          animals: <Animal>[],
          error: error.toString(),
        );
      }
    });
    final results = await Future.wait(jobs);
    if (!mounted) return;

    final grouped = <String, List<Animal>>{};
    final errors = <String, String>{};
    for (final result in results) {
      final bucket = grouped.putIfAbsent(result.category, () => <Animal>[]);
      for (final animal in _animalsByCategory[result.category] ?? <Animal>[]) {
        if (!bucket.any((item) =>
            item.id.toLowerCase() == animal.id.toLowerCase())) {
          bucket.add(animal);
        }
      }
      if (result.error != null) {
        errors[result.category] = result.error!;
      }
      for (final animal in result.animals) {
        if (!bucket.any((item) =>
            item.id.toLowerCase() == animal.id.toLowerCase())) {
          bucket.add(animal);
        }
      }
    }
    setState(() {
      _animalsByCategory
        ..clear()
        ..addAll(grouped);
      _categoryErrors
        ..clear()
        ..addAll(errors);
      _loading = false;
      _searchText = '';
      _searchController.clear();
      _searchResults = [];
      _searchError = null;
      _showFavorites = false;
      _selectedCategory = 'All animals';
    });
    await _saveAnimalCollection();
    unawaited(_loadCategoryPhotos());
  }

  Future<void> _searchAnimals() async {
    final query = _searchController.text.trim();
    if (query.isEmpty) {
      _clearSearch();
      return;
    }
    setState(() {
      _searchText = query;
      _searching = true;
      _searchError = null;
      _searchResults = [];
      _showFavorites = false;
      _selectedCategory = 'All animals';
    });
    try {
      final results = await _api.searchAnimals(query);
      if (mounted) {
        setState(() => _searchResults = results);
        _mergeSearchResults(results);
        unawaited(_loadPhotosFor(results));
      }
    } catch (error) {
      if (mounted) setState(() => _searchError = error.toString());
    } finally {
      if (mounted) setState(() => _searching = false);
    }
  }

  void _mergeSearchResults(List<Animal> animals) {
    if (animals.isEmpty) return;
    setState(() {
      for (final animal in animals) {
        final category = animal.category;
        final bucket = _animalsByCategory.putIfAbsent(category, () => []);
        if (!bucket.any((item) =>
            item.id.toLowerCase() == animal.id.toLowerCase())) {
          bucket.add(animal);
        }
      }
    });
    unawaited(_saveAnimalCollection());
  }

  void _clearSearch() {
    setState(() {
      _searchText = '';
      _searchController.clear();
      _searchResults = [];
      _searchError = null;
      _selectedCategory = 'All animals';
    });
  }

  Future<void> _toggleFavorite(Animal animal) async {
    final key = animal.id.toLowerCase();
    setState(() {
      if (_favorites.containsKey(key)) {
        _favorites.remove(key);
      } else {
        _favorites[key] = animal;
      }
    });
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(
      'animal_favorites',
      _favorites.values.map((item) => jsonEncode(item.toJson())).toList(),
    );
  }

  void _openFavorites() {
    setState(() {
      _showFavorites = true;
      _searchText = '';
      _searchResults = [];
      _searchError = null;
      _searchController.clear();
      _selectedCategory = 'All animals';
    });
    unawaited(_loadPhotosFor(_favorites.values));
    Navigator.maybePop(context);
  }

  void _openAnimals() {
    setState(() {
      _showFavorites = false;
      _searchText = '';
      _searchResults = [];
      _searchError = null;
      _searchController.clear();
      _selectedCategory = 'All animals';
    });
    unawaited(_loadCategoryPhotos());
    Navigator.maybePop(context);
  }

  void _selectCategory(String category) {
    setState(() {
      _selectedCategory = category;
      _showFavorites = false;
      _searchText = '';
      _searchResults = [];
      _searchError = null;
      _searchController.clear();
    });
    if (category == 'All animals') {
      unawaited(_loadCategoryPhotos());
    } else {
      unawaited(_loadPhotosFor(
          _allAnimals.where((animal) => animal.category == category)));
    }
    Navigator.maybePop(context);
  }

  Future<void> _loadPhotosFor(Iterable<Animal> animals) async {
    for (final animal in animals) {
      final key = animal.id.toLowerCase();
      if (_animalPhotos.containsKey(key)) continue;
      final photo = await _inat.photoFor(animal.scientificName,
          commonName: animal.name);
      if (!mounted || photo == null) continue;
      setState(() => _animalPhotos[key] = photo);
    }
  }

  Future<void> _loadCategoryPhotos() async {
    for (final entry in _categoryImageQueries.entries) {
      if (_categoryPhotos.containsKey(entry.key)) continue;
      final photo = await _inat.photoFor(entry.value);
      if (!mounted || photo == null) continue;
      setState(() => _categoryPhotos[entry.key] = photo);
    }
  }

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= 1050;
    return Scaffold(
      drawer: wide ? null : Drawer(backgroundColor: Colors.white, child: _sidebar()),
      body: SafeArea(
        child: Row(
          children: [
            if (wide)
              // Sidebar slides closed with a single implicit animation.
              AnimatedContainer(
                duration: const Duration(milliseconds: 220),
                curve: Curves.easeOutCubic,
                width: _sidebarExpanded ? 260 : 0,
                clipBehavior: Clip.hardEdge,
                decoration: const BoxDecoration(),
                child: OverflowBox(
                  alignment: Alignment.topLeft,
                  minWidth: 260,
                  maxWidth: 260,
                  child: _sidebar(),
                ),
              ),
            Expanded(
              child: LayoutBuilder(builder: (context, constraints) {
                final width = constraints.maxWidth;
                // Horizontal gutter keeps list content centered, max 1050 wide.
                final gutter = width > 1114 ? (width - 1050) / 2 : 32.0;
                return CustomScrollView(
                  slivers: [
                    SliverToBoxAdapter(child: _topBar(wide)),
                    SliverToBoxAdapter(child: _projectTitle()),
                    SliverToBoxAdapter(child: _boardToolbar()),
                    ..._contentSlivers(gutter),
                    SliverToBoxAdapter(child: _footer()),
                  ],
                );
              }),
            ),
          ],
        ),
      ),
    );
  }

  Widget _sidebar() => Container(
        width: 260,
        color: Colors.white,
        padding: const EdgeInsets.fromLTRB(18, 24, 16, 18),
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
            const Row(children: [
              Icon(Icons.bubble_chart, color: _purple, size: 30),
              SizedBox(width: 9),
              Expanded(
                child: Text('Wildlife Atlas',
                    style: TextStyle(
                        color: _ink,
                        fontSize: 19,
                        fontWeight: FontWeight.w800)),
              ),
            ]),
            const SizedBox(height: 36),
            const Text('WORKSPACE',
                style: TextStyle(
                    color: _muted,
                    letterSpacing: 1.2,
                    fontSize: 10,
                    fontWeight: FontWeight.bold)),
            const SizedBox(height: 10),
            _sideItem(Icons.grid_view_rounded, 'All Animals',
                selected: !_showFavorites && _searchText.isEmpty,
                onTap: _openAnimals),
            _sideItem(Icons.favorite_border, 'Favorites',
                selected: _showFavorites, onTap: _openFavorites),
            const SizedBox(height: 20),
            const Divider(),
            const SizedBox(height: 14),
            Row(children: [
              const Expanded(
                child: Text('ANIMAL GROUPS',
                    style: TextStyle(
                        color: _muted,
                        letterSpacing: 1,
                        fontSize: 10,
                        fontWeight: FontWeight.bold)),
              ),
            ]),
            ..._categories.map(_groupSideItem),
            ],
          ),
        ),
      );

  Widget _sideItem(IconData icon, String title,
          {bool selected = false, VoidCallback? onTap}) =>
      Material(
        color: Colors.transparent,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 2),
          child: ListTile(
            dense: true,
            visualDensity: VisualDensity.compact,
            contentPadding: const EdgeInsets.symmetric(horizontal: 10),
            leading: Icon(icon, size: 20, color: selected ? _purple : _muted),
            title: Text(title,
                style: TextStyle(
                    fontSize: 13,
                    color: selected ? _ink : _muted,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w500)),
            selected: selected,
            selectedTileColor: const Color(0xFFEDEDED),
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(9)),
            onTap: onTap,
          ),
        ),
      );

  Widget _groupSideItem(String category) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 2),
        child: Material(
          color: Colors.transparent,
          child: ListTile(
            dense: true,
            visualDensity: VisualDensity.compact,
            contentPadding: const EdgeInsets.symmetric(horizontal: 10),
            leading: _categoryDot(category),
            title: Text(category,
                style: const TextStyle(color: _muted, fontSize: 13)),
            selected: _selectedCategory == category,
            selectedTileColor: const Color(0xFFEDEDED),
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(9)),
            onTap: () => _selectCategory(category),
          ),
        ),
      );

  Widget _categoryDot(String category) => Container(
        width: 9,
        height: 9,
        decoration: BoxDecoration(
          color: _categoryColors[category] ?? _purple,
          borderRadius: BorderRadius.circular(9),
        ),
      );

  Widget _topBar(bool wide) => Container(
        height: 76,
        padding: EdgeInsets.symmetric(horizontal: wide ? 28 : 14),
        decoration: const BoxDecoration(
            color: Colors.white,
            border: Border(bottom: BorderSide(color: Color(0xFFE5E5E5)))),
        child: Row(children: [
          if (wide) ...[
            IconButton(
              tooltip: _sidebarExpanded ? 'Close sidebar' : 'Open sidebar',
              onPressed: () => setState(() => _sidebarExpanded = !_sidebarExpanded),
              icon: Icon(_sidebarExpanded ? Icons.menu_open : Icons.menu,
                  color: _ink),
            ),
          ] else ...[
            Builder(
              builder: (context) => IconButton(
                tooltip: 'Open menu',
                onPressed: () => Scaffold.of(context).openDrawer(),
                icon: const Icon(Icons.menu, color: _muted),
              ),
            ),
            const Icon(Icons.bubble_chart, color: _purple, size: 23),
            const SizedBox(width: 7),
          ],
          Expanded(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: SizedBox(
                height: 42,
                child: TextField(
                  controller: _searchController,
                  focusNode: _searchFocus,
                  textInputAction: TextInputAction.search,
                  onSubmitted: (_) => _searchAnimals(),
                  decoration: InputDecoration(
                    hintText: 'Search an animal name...',
                    hintStyle: const TextStyle(color: _muted, fontSize: 13),
                    prefixIcon:
                        const Icon(Icons.search, color: _muted, size: 20),
                    suffixIcon: IconButton(
                      tooltip: 'Search animals',
                      onPressed: _searchAnimals,
                      icon: const Icon(Icons.arrow_forward,
                          color: _purple, size: 19),
                    ),
                    filled: true,
                    fillColor: const Color(0xFFF1F1F1),
                    contentPadding: EdgeInsets.zero,
                    border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                        borderSide: BorderSide.none),
                  ),
                ),
              ),
            ),
          ),
          const Spacer(),
          IconButton(
              tooltip: 'API information',
              onPressed: _showApiInfo,
              icon: const Icon(Icons.help_outline, color: _muted, size: 21)),
        ]),
      );

  Widget _projectTitle() => Padding(
        padding: const EdgeInsets.fromLTRB(32, 30, 32, 22),
        child: LayoutBuilder(builder: (context, constraints) {
          final title = _showFavorites
              ? 'Favorite Animals'
              : _searchText.isNotEmpty
                  ? 'Search Results'
                  : _selectedCategory == 'All animals'
                      ? 'Animal Explorer'
                      : _selectedCategory;
          final subtitle = _showFavorites
              ? '${_favorites.length} saved'
              : _searchText.isNotEmpty
                  ? 'API Ninjas Animals'
                  : _selectedCategory == 'All animals'
                      ? 'Explore by category'
                      : '${_allAnimals.where((animal) => animal.category == _selectedCategory).length} profiles, target $_categoryTarget';
          final statusDot = Container(
            width: 9,
            height: 9,
            decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: _loading || _searching
                    ? const Color(0xFF737373)
                    : const Color(0xFF111111)),
          );
          if (constraints.maxWidth < 570) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(children: [
                  if (_selectedCategory != 'All animals' || _showFavorites || _searchText.isNotEmpty)
                    IconButton(
                      tooltip: 'Back to categories',
                      onPressed: _openAnimals,
                      icon: const Icon(Icons.arrow_back, color: _ink),
                    ),
                  Expanded(
                    child: Text(title,
                        style: const TextStyle(
                            color: _ink,
                            fontWeight: FontWeight.w800,
                            fontSize: 26,
                            letterSpacing: -.8)),
                  ),
                ]),
                const SizedBox(height: 7),
                Row(children: [
                  const Icon(Icons.pets, color: _purple, size: 17),
                  const SizedBox(width: 7),
                  Text(subtitle,
                      style: const TextStyle(color: _muted, fontSize: 11)),
                  const SizedBox(width: 8),
                  statusDot,
                ]),
              ],
            );
          }
          return Row(children: [
            if (_selectedCategory != 'All animals' || _showFavorites || _searchText.isNotEmpty)
              IconButton(
                tooltip: 'Back to categories',
                onPressed: _openAnimals,
                icon: const Icon(Icons.arrow_back, color: _ink),
              ),
            Expanded(
              child: Text(title,
                  style: const TextStyle(
                      color: _ink,
                      fontWeight: FontWeight.w800,
                      fontSize: 31,
                      letterSpacing: -.8)),
            ),
            const Icon(Icons.pets, color: _purple, size: 21),
            const SizedBox(width: 10),
            Text(subtitle,
                style: const TextStyle(color: _muted, fontSize: 12)),
            const SizedBox(width: 9),
            statusDot,
          ]);
        }),
      );

  Widget _boardToolbar() => Padding(
        padding: const EdgeInsets.fromLTRB(32, 0, 32, 22),
        child: Wrap(spacing: 8, runSpacing: 8, children: [
          OutlinedButton.icon(
            onPressed: _loadFeatured,
            icon: const Icon(Icons.refresh, size: 17),
            label: const Text('Refresh collection'),
            style: _outlineButton,
          ),
          if (_searchText.isNotEmpty) ...[
            const SizedBox(width: 8),
            TextButton.icon(
              onPressed: _clearSearch,
              icon: const Icon(Icons.close, size: 16),
              label: const Text('Clear search'),
            ),
          ],
          TextButton.icon(
            onPressed: _showApiInfo,
            icon: const Icon(Icons.public, size: 17),
            label: const Text('API Ninjas + iNaturalist'),
            style: TextButton.styleFrom(foregroundColor: _ink),
          ),
        ]),
      );

  ButtonStyle get _outlineButton => OutlinedButton.styleFrom(
        foregroundColor: _muted,
        side: const BorderSide(color: Color(0xFFD0D0D0)),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      );

  List<Widget> _contentSlivers(double gutter) {
    Widget box(Widget child) => SliverToBoxAdapter(child: child);
    if (_searchText.isNotEmpty) {
      if (_searching) return [box(_loadingState('Searching animal profiles…'))];
      if (_searchError != null) {
        return [
          box(_emptyState(_searchError!, _searchAnimals, retryLabel: 'Retry'))
        ];
      }
      return _animalResults(_searchResults, gutter, searchMode: true);
    }
    if (_showFavorites) {
      return _animalResults(_favorites.values.toList(), gutter);
    }
    if (_loading && _allAnimals.isEmpty) {
      return [box(_loadingState('Loading animal profiles…'))];
    }
    if (_allAnimals.isEmpty && _categoryErrors.isNotEmpty) {
      return [
        box(_emptyState(
          _categoryErrors.values.first,
          _loadFeatured,
          retryLabel: 'Try again',
        ))
      ];
    }
    if (_selectedCategory == 'All animals') return [box(_categoryBoard())];
    return _animalResults(_allAnimals, gutter);
  }

  List<Animal> _filtered(List<Animal> animals) {
    if (_selectedCategory == 'All animals') return animals;
    return animals.where((animal) => animal.category == _selectedCategory).toList();
  }

  List<Widget> _animalResults(List<Animal> source, double gutter,
      {bool searchMode = false}) {
    final animals = _filtered(source);
    if (animals.isEmpty) {
      final message = _showFavorites
          ? 'You have not saved any animals yet.'
          : searchMode
              ? 'No matching animals. Try another name.'
              : _selectedCategory == 'All animals'
                  ? 'No animal profiles loaded yet.'
                  : 'No ${_selectedCategory.toLowerCase()} found in this collection.';
      return [
        SliverToBoxAdapter(
          child: _emptyState(
            message,
            _showFavorites
                ? _openAnimals
                : searchMode
                    ? _clearSearch
                    : _loadFeatured,
            retryLabel: _showFavorites ? 'Explore animals' : 'Refresh',
          ),
        )
      ];
    }
    // Lazy list: only cards near the viewport are built, which keeps
    // scrolling smooth even with hundreds of profiles.
    return [
      SliverPadding(
        padding: EdgeInsets.fromLTRB(gutter, 0, gutter, 30),
        sliver: SliverList.builder(
          itemCount: animals.length,
          itemBuilder: (context, index) => _FadeSlideIn(
            key: ValueKey(animals[index].id),
            delay: (index % 6) * 60,
            child: _animalCard(animals[index]),
          ),
        ),
      ),
    ];
  }

  Widget _categoryBoard() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(32, 0, 32, 30),
      child: LayoutBuilder(builder: (context, constraints) {
        final all = _allAnimals; // computed once per build
        final columns = constraints.maxWidth >= 960 ? 2 : 1;
        final cardWidth = (constraints.maxWidth - (columns - 1) * 20) / columns;
        return Wrap(
          spacing: 20,
          runSpacing: 20,
          children: [
            for (var i = 0; i < _categories.length; i++)
              SizedBox(
                width: cardWidth,
                child: _FadeSlideIn(
                  delay: i * 70,
                  child: _categoryCard(_categories[i],
                      _categoryCover(_categories[i], all)),
                ),
              ),
          ],
        );
      }),
    );
  }

  INatPhoto? _categoryCover(String category, List<Animal> all) {
    final cover = _categoryPhotos[category];
    if (cover != null) return cover;
    for (final animal in all) {
      if (animal.category == category) {
        return _animalPhotos[animal.id.toLowerCase()];
      }
    }
    return null;
  }

  Widget _netImage(String url, {int cacheWidth = 700}) => Image.network(
        url,
        fit: BoxFit.cover,
        cacheWidth: cacheWidth, // decode smaller = less memory, less jank
        gaplessPlayback: true,
        frameBuilder: (context, child, frame, sync) => sync
            ? child
            : AnimatedOpacity(
                opacity: frame == null ? 0 : 1,
                duration: const Duration(milliseconds: 300),
                child: child),
        errorBuilder: (_, __, ___) => _photoPlaceholder(),
      );

  Widget _categoryCard(String category, INatPhoto? photo) =>
      _Pressable(
        child: Card(
        clipBehavior: Clip.antiAlias,
        margin: EdgeInsets.zero,
        elevation: 1,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        child: InkWell(
          onTap: () => _selectCategory(category),
          child: Stack(children: [
            SizedBox(
              height: 280,
              width: double.infinity,
              child: photo == null
                  ? _photoPlaceholder()
                  : _netImage(photo.url, cacheWidth: 900),
            ),
            Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Colors.black.withValues(alpha: .02), Colors.black.withValues(alpha: .82)],
                  ),
                ),
              ),
            ),
            Positioned(
              left: 22,
              right: 18,
              bottom: 19,
              child: Row(children: [
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(category.toUpperCase(),
                        style: const TextStyle(color: Colors.white70, fontSize: 11, letterSpacing: 1.6, fontWeight: FontWeight.w700)),
                    const SizedBox(height: 5),
                    Text(category,
                        style: const TextStyle(color: Colors.white, fontSize: 27, fontWeight: FontWeight.w800)),
                  ]),
                ),
                const Icon(Icons.arrow_forward, color: Colors.white, size: 22),
              ]),
            ),
          ]),
        ),
        ),
      );

  Widget _photoPlaceholder() => Container(
        color: const Color(0xFFE5E5E5),
        alignment: Alignment.center,
        child: const Icon(Icons.pets, color: Color(0xFF8A8A8A), size: 42),
      );

  Widget _animalCard(Animal animal) {
    final key = animal.id.toLowerCase();
    final saved = _favorites.containsKey(key);
    final photo = _animalPhotos[key];
    return Padding(
      padding: const EdgeInsets.only(bottom: 18),
      child: LayoutBuilder(builder: (context, constraints) {
        final horizontal = constraints.maxWidth >= 660;
        final image = ClipRRect(
          borderRadius: BorderRadius.circular(14),
          child: SizedBox(
            width: horizontal ? 270 : double.infinity,
            height: 205,
            child: photo == null
                ? _photoPlaceholder()
                : _netImage(photo.url, cacheWidth: 600),
          ),
        );
        final details = Padding(
            padding: const EdgeInsets.fromLTRB(22, 12, 16, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Row(children: [
                  _label(animal.category, _ink),
                  const Spacer(),
                  IconButton(
                    tooltip: saved ? 'Remove from favorites' : 'Add to favorites',
                    onPressed: () => _toggleFavorite(animal),
                    icon: Icon(saved ? Icons.favorite : Icons.favorite_border,
                        color: saved ? _ink : _muted),
                  ),
                ]),
                const SizedBox(height: 4),
                Text(animal.name,
                    style: const TextStyle(color: _ink, fontSize: 23, fontWeight: FontWeight.w800)),
                if (animal.scientificName.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(animal.scientificName,
                      style: const TextStyle(color: _muted, fontSize: 13, fontStyle: FontStyle.italic)),
                ],
                const SizedBox(height: 13),
                if (animal.habitat.isNotEmpty)
                  _factLine(Icons.terrain_outlined, 'Habitat: ${animal.habitat}'),
                if (animal.diet.isNotEmpty)
                  _factLine(Icons.restaurant_outlined, 'Diet: ${animal.diet}'),
                Row(children: [
                  const Icon(Icons.place_outlined, color: _muted, size: 15),
                  const SizedBox(width: 5),
                  Expanded(
                    child: Text(animal.locations.isEmpty ? 'Location not listed' : animal.locations.take(3).join(', '),
                        maxLines: 1, overflow: TextOverflow.ellipsis,
                        style: const TextStyle(color: _muted, fontSize: 12)),
                  ),
                  TextButton(onPressed: () => _showDetails(animal), child: const Text('Details')),
                ]),
              ],
            ),
          );
        return _Pressable(
          child: Material(
            color: Colors.white,
            borderRadius: BorderRadius.circular(18),
            child: InkWell(
              borderRadius: BorderRadius.circular(18),
              onTap: () => _showDetails(animal),
              child: Padding(
                padding: const EdgeInsets.all(10),
                child: horizontal
                    ? Row(children: [image, Expanded(child: details)])
                    : Column(children: [image, details]),
              ),
            ),
          ),
        );
      }),
    );
  }

  Widget _factLine(IconData icon, String text) => Padding(
        padding: const EdgeInsets.only(bottom: 5),
        child: Row(children: [
          Icon(icon, color: _muted, size: 14),
          const SizedBox(width: 5),
          Expanded(
            child: Text(text,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: _muted, fontSize: 10)),
          ),
        ]),
      );

  Widget _label(String text, Color color) => Align(
        alignment: Alignment.centerLeft,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
          decoration: BoxDecoration(
              color: color.withValues(alpha: .10),
              borderRadius: BorderRadius.circular(5)),
          child: Text(text,
              style: TextStyle(
                  color: color, fontWeight: FontWeight.w600, fontSize: 10)),
        ),
      );

  Widget _loadingState(String message) => Padding(
        padding: const EdgeInsets.all(60),
        child: Center(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
          const CircularProgressIndicator(color: _purple),
          const SizedBox(height: 16),
          Text(message, style: const TextStyle(color: _muted)),
        ])),
      );

  Widget _emptyState(
    String message,
    VoidCallback retry, {
    String retryLabel = 'Retry',
  }) =>
      Padding(
        padding: const EdgeInsets.fromLTRB(28, 28, 28, 48),
        child: Center(
          child: Container(
            constraints: const BoxConstraints(maxWidth: 460),
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
                color: Colors.white, borderRadius: BorderRadius.circular(16)),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              const Icon(Icons.pets, size: 30, color: _purple),
              const SizedBox(height: 11),
              Text(message,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                      color: _ink, fontWeight: FontWeight.w600, height: 1.4)),
              const SizedBox(height: 13),
              FilledButton.tonal(
                  onPressed: retry, child: Text(retryLabel)),
            ]),
          ),
        ),
      );

  Widget _footer() => Padding(
        padding: const EdgeInsets.fromLTRB(28, 0, 28, 28),
        child: const Text(
          'Jika daftar ini belum memuat hewan yang Anda cari, silakan gunakan kolom pencarian di bagian atas.\nProfil hewan berasal dari API Ninjas; foto berasal dari iNaturalist.',
          style: TextStyle(color: _muted, fontSize: 10, height: 1.4),
        ),
      );

  void _showDetails(Animal animal) {
    final characteristics = animal.characteristics.entries
        .where((entry) => entry.value != null && entry.value.toString().trim().isNotEmpty)
        .toList();
    final taxonomy = animal.taxonomy.entries
        .where((entry) => entry.value != null && entry.value.toString().trim().isNotEmpty)
        .toList();

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (context) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 14, 24, 28),
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                    child: Container(
                        width: 42,
                        height: 4,
                        decoration: BoxDecoration(
                            color: const Color(0xFFD1D1D6),
                            borderRadius: BorderRadius.circular(4)))),
                const SizedBox(height: 20),
                Row(children: [
                  Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                        color: (_categoryColors[animal.category] ?? _purple)
                            .withValues(alpha: .11),
                        borderRadius: BorderRadius.circular(13)),
                    child: Icon(Icons.pets,
                        color: _categoryColors[animal.category] ?? _purple,
                        size: 25),
                  ),
                  const SizedBox(width: 13),
                  Expanded(
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(animal.name,
                              style: const TextStyle(
                                  color: _ink,
                                  fontWeight: FontWeight.w800,
                                  fontSize: 23)),
                          if (animal.scientificName.isNotEmpty)
                            Text(animal.scientificName,
                                style: const TextStyle(
                                    color: _muted,
                                    fontStyle: FontStyle.italic,
                                    fontSize: 13)),
                        ]),
                  ),
                  IconButton(
                    tooltip: _favorites.containsKey(animal.id.toLowerCase())
                        ? 'Remove favorite'
                        : 'Add favorite',
                    onPressed: () => _toggleFavorite(animal),
                    icon: Icon(
                        _favorites.containsKey(animal.id.toLowerCase())
                            ? Icons.favorite
                            : Icons.favorite_border,
                        color: _favorites.containsKey(animal.id.toLowerCase())
                            ? _ink
                            : _muted),
                  ),
                ]),
                const SizedBox(height: 21),
                _detailSection('TAXONOMY', taxonomy),
                if (animal.locations.isNotEmpty)
                  _detailSection(
                    'LOCATIONS',
                    [
                      MapEntry('Found in', animal.locations.join(', ')),
                    ],
                  ),
                if (characteristics.isNotEmpty)
                  _detailSection('CHARACTERISTICS', characteristics),
                if (taxonomy.isEmpty &&
                    animal.locations.isEmpty &&
                    characteristics.isEmpty)
                  const Text('No additional details were provided by the API.',
                      style: TextStyle(color: _muted)),
                const SizedBox(height: 10),
                const Text(
                  'All details above are returned by API Ninjas. Missing fields are not inferred.',
                  style: TextStyle(color: _muted, fontSize: 11, height: 1.45),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _detailSection(String title, List<MapEntry<String, dynamic>> entries) =>
      Padding(
        padding: const EdgeInsets.only(bottom: 17),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(title,
              style: const TextStyle(
                  color: _purple,
                  letterSpacing: 1,
                  fontWeight: FontWeight.bold,
                  fontSize: 11)),
          const SizedBox(height: 8),
          ...entries.map((entry) => _detailLine(
                _formatLabel(entry.key),
                entry.value is List
                    ? (entry.value as List).join(', ')
                    : entry.value.toString(),
              )),
        ]),
      );

  String _formatLabel(String value) => value
      .replaceAll('_', ' ')
      .split(' ')
      .map((part) => part.isEmpty
          ? part
          : '${part[0].toUpperCase()}${part.substring(1)}')
      .join(' ');

  Widget _detailLine(String label, String value) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 5),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          SizedBox(
              width: 155,
              child: Text(label,
                  style: const TextStyle(color: _muted, fontSize: 12))),
          Expanded(
              child: SelectableText(value,
                  style: const TextStyle(
                      color: _ink, fontSize: 12, height: 1.4))),
        ]),
      );

  void _showApiInfo() {
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('API Ninjas Animals'),
        content: const Text(
          'Animal profiles are retrieved from the API Ninjas Animals API. Animal photos are retrieved from public iNaturalist taxon records; no sign-in is required for these requests. Image availability varies by species. The API Ninjas key is included in this class project source; do not reuse this setup for a public production app.',
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Close')),
        ],
      ),
    );
  }
}

/// One-shot entrance animation (fade + slide up). Uses a single
/// TweenAnimationBuilder, so there is no controller or per-frame setState.
class _FadeSlideIn extends StatelessWidget {
  const _FadeSlideIn({super.key, required this.child, this.delay = 0});

  final Widget child;
  final int delay; // milliseconds

  static const _duration = 380;

  @override
  Widget build(BuildContext context) {
    final total = _duration + delay;
    final curve = Interval(delay / total, 1, curve: Curves.easeOutCubic);
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: Duration(milliseconds: total),
      curve: curve,
      child: child,
      builder: (context, t, child) => Opacity(
        opacity: t,
        child: Transform.translate(
          offset: Offset(0, 22 * (1 - t)),
          child: child,
        ),
      ),
    );
  }
}

/// Subtle hover / press feedback: card lifts slightly on hover and
/// shrinks a touch while pressed.
class _Pressable extends StatefulWidget {
  const _Pressable({required this.child});

  final Widget child;

  @override
  State<_Pressable> createState() => _PressableState();
}

class _PressableState extends State<_Pressable> {
  bool _hover = false;
  bool _down = false;

  @override
  Widget build(BuildContext context) => MouseRegion(
        onEnter: (_) => setState(() => _hover = true),
        onExit: (_) => setState(() => _hover = false),
        child: Listener(
          onPointerDown: (_) => setState(() => _down = true),
          onPointerUp: (_) => setState(() => _down = false),
          onPointerCancel: (_) => setState(() => _down = false),
          child: AnimatedScale(
            scale: _down ? .985 : (_hover ? 1.012 : 1),
            duration: const Duration(milliseconds: 140),
            curve: Curves.easeOut,
            child: widget.child,
          ),
        ),
      );
}

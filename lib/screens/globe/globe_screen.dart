import 'dart:convert';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_earth_globe/flutter_earth_globe.dart';
import 'package:flutter_earth_globe/flutter_earth_globe_controller.dart';
import 'package:flutter_earth_globe/globe_coordinates.dart';
import 'package:flutter_earth_globe/point.dart';
import 'package:lucide_icons/lucide_icons.dart';

class GlobeScreen extends StatefulWidget {
  const GlobeScreen({super.key});

  @override
  State<GlobeScreen> createState() => _GlobeScreenState();
}

class _GlobeScreenState extends State<GlobeScreen> {
  late final FlutterEarthGlobeController _controller;
  final math.Random _random = math.Random();
  List<_GlobeDestination> _destinations = [];
  List<List<Point>> _particleLodLayers = [];
  List<Point> _activeParticlePoints = [];
  Map<String, String> _regionIdByCountryName = {};
  final Map<String, String> _particleRegionIds = {};
  final Map<String, PointStyle> _baseParticleStyles = {};
  Map<String, dynamic>? _countryGeoJson;
  int _activeParticleLayerCount = 0;
  _GlobeDestination? _selectedDestination;
  String? _selectedCountryName;
  String? _selectedCountryRegionId;
  bool _isParticleGlobe = true;
  bool _isAutoRotating = false;
  bool _surfaceLoaded = false;
  bool _countriesLoaded = false;
  String? _surfaceError;

  @override
  void initState() {
    super.initState();
    _controller = FlutterEarthGlobeController(
      rotationSpeed: 0.08,
      zoom: 0.05,
      minZoom: -0.2,
      maxZoom: 3.0,
      showAtmosphere: true,
      atmosphereColor: const Color(0xFF75A6FF),
      atmosphereOpacity: 0.72,
      atmosphereThickness: 0.055,
      atmosphereBlur: 42,
      surfaceLightingEnabled: true,
      lightIntensity: 0.9,
      ambientLight: 0.22,
    );
    _controller
      ..addListener(_onGlobeChanged)
      ..onRegionTap = (region) {
        _selectCountry(region.id, region.name);
      }
      ..onLoaded = () {
        final destination = _selectedDestination;
        if (destination != null) {
          _controller.focusOnCoordinates(
            GlobeCoordinates(destination.latitude, destination.longitude),
          );
        }
      };
    _loadSurface();
    _loadCountries();
  }

  Future<void> _loadCountries() async {
    try {
      final geoJsonText = await rootBundle.loadString(
        'assets/geo/countries.geojson',
      );
      final decodedGeoJson = jsonDecode(geoJsonText);
      if (decodedGeoJson is! Map<String, dynamic>) {
        throw const FormatException('Expected a GeoJSON object.');
      }

      final polygons = _parseCountryPolygons(decodedGeoJson);
      final destinations = _createDestinations(polygons, decodedGeoJson);
      if (destinations.isEmpty) {
        throw const FormatException(
          'GeoJSON contains no explorable country destinations.',
        );
      }
      if (!mounted) return;
      _destinations = destinations;
      final initialDestination = destinations.firstWhere(
        (destination) => destination.name == 'Japan',
        orElse: () => destinations.first,
      );
      _selectedDestination = initialDestination;
      _countryGeoJson = decodedGeoJson;
      _loadCountryRegions(decodedGeoJson);
      _regionIdByCountryName = {
        for (final region in _controller.regions) region.name: region.id,
      };
      _selectedCountryName = initialDestination.name;
      _selectedCountryRegionId =
          _regionIdByCountryName[initialDestination.name];
      _controller.selectRegions(
        _selectedCountryRegionId == null ? [] : [_selectedCountryRegionId!],
      );
      final particleField = _ParticleEngine(
        polygons: polygons,
        regionIdByCountryName: _regionIdByCountryName,
        onCountryTap: _selectCountry,
      ).generate();
      _particleLodLayers = particleField.layers;
      _particleRegionIds.addAll(particleField.regionIdByPointId);
      _baseParticleStyles.addAll(particleField.baseStyleByPointId);
      _activeParticleLayerCount = _ParticleLodManager.layerCountForZoom(
        _controller.zoom,
      );
      _activeParticlePoints = _pointsForLod(_activeParticleLayerCount);
      if (_isParticleGlobe) {
        _applyParticleStyles(
          _activeParticlePoints,
          _selectedCountryRegionId,
          zoom: _controller.zoom,
        );
        _controller.points.addAll(_activeParticlePoints);
      }
      if (_controller.isReady) {
        _controller.focusOnCoordinates(
          GlobeCoordinates(
            initialDestination.latitude,
            initialDestination.longitude,
          ),
        );
      }
      setState(() => _countriesLoaded = true);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _surfaceError = 'Country boundaries could not be loaded: $error';
      });
    }
  }

  void _loadCountryRegions(Map<String, dynamic> geoJson) {
    final isParticleGlobe = _isParticleGlobe;
    _controller.loadRegionDataset(
      geoJson,
      defaultBorderColor: isParticleGlobe
          ? const Color(0x997FA8FF)
          : const Color(0xAA9EDB9D),
      defaultBorderWidth: isParticleGlobe ? 0.6 : 0.8,
      defaultFillColor: isParticleGlobe
          ? const Color(0x114C78CE)
          : const Color(0xCC328248),
      defaultHighlightColor: const Color(0xAAFFD166),
    );
  }

  void _setGlobeStyle(bool useParticles) {
    if (_isParticleGlobe == useParticles) return;

    setState(() => _isParticleGlobe = useParticles);
    if (useParticles) {
      _refreshParticleDensity(_controller.zoom, force: true);
    } else {
      _controller.points.removeWhere(
        (point) => point.id.startsWith('particle-'),
      );
    }

    final geoJson = _countryGeoJson;
    if (geoJson != null) {
      _controller.clearRegions();
      _loadCountryRegions(geoJson);
      final selectedRegionId = _selectedCountryRegionId;
      if (selectedRegionId != null) {
        _controller.selectRegions([selectedRegionId]);
      }
    }
  }

  Future<void> _loadSurface() async {
    try {
      final bytes = await _createEarthSurface();
      if (!mounted) return;
      _controller.loadSurface(MemoryImage(bytes));
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _surfaceError = 'The globe surface could not be loaded: $error';
      });
    }
  }

  Future<Uint8List> _createEarthSurface() async {
    const size = Size(1024, 512);
    final bounds = Offset.zero & size;
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    canvas.drawRect(
      bounds,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF07152F), Color(0xFF030A1A), Color(0xFF020613)],
          stops: [0, 0.55, 1],
        ).createShader(bounds),
    );

    final gridPaint = Paint()
      ..color = const Color(0xFF78A9FF).withAlpha(15)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    for (var latitude = -60; latitude <= 60; latitude += 30) {
      final y = (90 - latitude) / 180 * size.height;
      canvas.drawLine(Offset(0, y), Offset(size.width, y), gridPaint);
    }

    final image = await recorder.endRecording().toImage(
      size.width.toInt(),
      size.height.toInt(),
    );
    try {
      final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
      if (byteData == null) {
        throw StateError('Could not encode the globe surface.');
      }
      return byteData.buffer.asUint8List(
        byteData.offsetInBytes,
        byteData.lengthInBytes,
      );
    } finally {
      image.dispose();
    }
  }

  List<_CountryPolygon> _parseCountryPolygons(Map<String, dynamic> geoJson) {
    final features = geoJson['features'];
    if (features is! List) {
      throw const FormatException('GeoJSON features must be a list.');
    }

    final polygons = <_CountryPolygon>[];

    List<Offset> parseRing(dynamic ring) {
      if (ring is! List || ring.length < 4) {
        throw const FormatException('A country boundary ring is invalid.');
      }
      return ring.map((coordinate) {
        if (coordinate is! List ||
            coordinate.length < 2 ||
            coordinate[0] is! num ||
            coordinate[1] is! num) {
          throw const FormatException(
            'A country boundary coordinate is invalid.',
          );
        }
        return Offset(
          (coordinate[0] as num).toDouble(),
          (coordinate[1] as num).toDouble(),
        );
      }).toList();
    }

    void addPolygon(dynamic rings, String countryName) {
      if (rings is! List || rings.isEmpty) {
        throw const FormatException('A country polygon has no boundary ring.');
      }
      final parsedRings = rings.map(parseRing).toList();
      polygons.add(_CountryPolygon(countryName, parsedRings));
    }

    for (final feature in features) {
      if (feature is! Map) {
        throw const FormatException('A GeoJSON feature is invalid.');
      }
      final geometry = feature['geometry'];
      if (geometry is! Map) continue;
      final properties = feature['properties'];
      final countryName = properties is Map
          ? (properties['name'] ?? properties['name_en'] ?? properties['title'])
                ?.toString()
                .trim()
          : null;
      if (countryName == null || countryName.isEmpty) continue;

      switch (geometry['type']) {
        case 'Polygon':
          addPolygon(geometry['coordinates'], countryName);
        case 'MultiPolygon':
          final countryPolygons = geometry['coordinates'];
          if (countryPolygons is! List) {
            throw const FormatException('A country multipolygon is invalid.');
          }
          for (final countryPolygon in countryPolygons) {
            addPolygon(countryPolygon, countryName);
          }
      }
    }

    if (polygons.isEmpty) {
      throw const FormatException('GeoJSON contains no country polygons.');
    }
    return polygons;
  }

  List<_GlobeDestination> _createDestinations(
    List<_CountryPolygon> polygons,
    Map<String, dynamic> geoJson,
  ) {
    final polygonsByCountry = <String, List<_CountryPolygon>>{};
    for (final polygon in polygons) {
      polygonsByCountry.putIfAbsent(polygon.countryName, () => []).add(polygon);
    }

    final features = geoJson['features'];
    if (features is! List) {
      throw const FormatException('GeoJSON features must be a list.');
    }

    final destinations = <_GlobeDestination>[];
    final addedNames = <String>{};
    for (final feature in features) {
      if (feature is! Map) continue;
      final properties = feature['properties'];
      if (properties is! Map) continue;
      final name =
          (properties['name'] ?? properties['name_en'] ?? properties['title'])
              ?.toString()
              .trim();
      if (name == null || name.isEmpty || !addedNames.add(name)) continue;

      final countryPolygons = polygonsByCountry[name];
      if (countryPolygons == null || countryPolygons.isEmpty) continue;
      countryPolygons.sort(
        (first, second) => second.boundingArea.compareTo(first.boundingArea),
      );
      final location = countryPolygons.first.findInteriorPoint();
      if (location == null) continue;

      destinations.add(
        _GlobeDestination(
          name: name,
          flag: _countryFlag(properties['iso_a2']),
          latitude: location.dy,
          longitude: ((location.dx + 180) % 360 + 360) % 360 - 180,
        ),
      );
    }
    return destinations;
  }

  String _countryFlag(dynamic alpha2Code) {
    final code = alpha2Code?.toString().toUpperCase();
    if (code == null ||
        code.length != 2 ||
        !RegExp(r'^[A-Z]{2}$').hasMatch(code)) {
      return '🌐';
    }
    return String.fromCharCodes(
      code.codeUnits.map((unit) => 0x1F1E6 + unit - 0x41),
    );
  }

  List<Point> _pointsForLod(int layerCount) {
    final points = <Point>[];
    for (var layer = 0; layer < layerCount; layer++) {
      points.addAll(_particleLodLayers[layer]);
    }
    return points;
  }

  void _selectCountry(String? regionId, String countryName) {
    final destination = _destinationForCountryName(countryName);
    _selectedCountryRegionId = regionId;
    if (_isParticleGlobe) {
      _applyParticleStyles(
        _activeParticlePoints,
        regionId,
        zoom: _controller.zoom,
      );
      _controller.points
        ..removeWhere((point) => point.id.startsWith('particle-'))
        ..addAll(_activeParticlePoints);
    }
    _controller.selectRegions(regionId == null ? [] : [regionId]);
    if (!mounted) return;
    setState(() {
      _selectedCountryName = countryName;
      if (destination != null) {
        _selectedDestination = destination;
      }
    });
  }

  _GlobeDestination? _destinationForCountryName(String countryName) {
    for (final destination in _destinations) {
      if (destination.name == countryName) return destination;
    }
    return null;
  }

  String _flagForCountryName(String countryName) {
    return _destinationForCountryName(countryName)?.flag ?? '🌐';
  }

  void _applyParticleStyles(
    List<Point> points,
    String? selectedRegionId, {
    required double zoom,
  }) {
    final zoomScale = math.pow(2, zoom).toDouble();
    for (final point in points) {
      final baseStyle = _baseParticleStyles[point.id];
      if (baseStyle == null) {
        throw StateError('Missing cached style for particle ${point.id}.');
      }
      final regionId = _particleRegionIds[point.id];
      final isSelected =
          selectedRegionId == null || regionId == selectedRegionId;
      point.style = baseStyle.copyWith(
        color: isSelected ? baseStyle.color : const Color(0xAA52647D),
        size: baseStyle.size / zoomScale * (isSelected ? 1 : 0.55),
      );
    }
  }

  void _refreshParticleDensity(double zoom, {bool force = false}) {
    if (!_isParticleGlobe || !_countriesLoaded) return;

    final layerCount = _ParticleLodManager.layerCountForZoom(zoom);
    if (!force && layerCount == _activeParticleLayerCount) return;

    _activeParticleLayerCount = layerCount;
    _activeParticlePoints = _pointsForLod(layerCount);
    _applyParticleStyles(
      _activeParticlePoints,
      _selectedCountryRegionId,
      zoom: zoom,
    );
    _controller.points
      ..removeWhere((point) => point.id.startsWith('particle-'))
      ..addAll(_activeParticlePoints);
    _controller.selectRegions(_controller.selectedRegionIds.toList());
  }

  void _onGlobeChanged() {
    if (_surfaceLoaded || _controller.surfaceProcessed == null || !mounted) {
      return;
    }
    setState(() => _surfaceLoaded = true);
  }

  void _surpriseMe() {
    if (_destinations.isEmpty) return;
    final options = _destinations
        .where((destination) => destination != _selectedDestination)
        .toList();
    if (options.isEmpty) return;
    final destination = options[_random.nextInt(options.length)];
    _selectCountry(_regionIdByCountryName[destination.name], destination.name);
    _controller.focusOnCoordinates(
      GlobeCoordinates(destination.latitude, destination.longitude),
      animate: true,
      duration: const Duration(milliseconds: 900),
      curve: Curves.easeInOutCubic,
    );
  }

  void _toggleRotation() {
    _controller.toggleRotation();
    setState(() => _isAutoRotating = _controller.isRotating);
  }

  void _zoomBy(double amount) {
    _controller.setZoom(_controller.zoom + amount);
    _refreshParticleDensity(_controller.zoom);
  }

  @override
  void dispose() {
    _controller
      ..removeListener(_onGlobeChanged)
      ..dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final destination = _selectedDestination;
    final selectedCountryName = _selectedCountryName ?? destination?.name;
    return Scaffold(
      backgroundColor: const Color(0xFF020613),
      body: Stack(
        children: [
          const Positioned.fill(
            child: CustomPaint(painter: _StarfieldPainter()),
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(18, 8, 18, 18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      IconButton(
                        onPressed: () => Navigator.of(context).maybePop(),
                        tooltip: 'Back to profile',
                        style: IconButton.styleFrom(
                          foregroundColor: const Color(0xFFDCE7FF),
                          backgroundColor: const Color(0xFF101831),
                        ),
                        icon: const Icon(Icons.arrow_back_rounded),
                      ),
                      const SizedBox(width: 8),
                      const Expanded(
                        child: Text(
                          'Globe',
                          style: TextStyle(
                            color: Color(0xFFF2F6FF),
                            fontSize: 21,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 9,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFF18254B),
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(color: const Color(0xFF334A83)),
                        ),
                        child: const Text(
                          'DEV',
                          style: TextStyle(
                            color: Color(0xFF9AB9FF),
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.7,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  _GlobeStyleSelector(
                    isParticleGlobe: _isParticleGlobe,
                    onChanged: _setGlobeStyle,
                  ),
                  const SizedBox(height: 7),
                  const Padding(
                    padding: EdgeInsets.only(left: 56, top: 3),
                    child: Text(
                      'Drag to rotate · Pinch to zoom · Tap dots to highlight',
                      style: TextStyle(color: Color(0xFF91A2C6), fontSize: 12),
                    ),
                  ),
                  const SizedBox(height: 2),
                  Expanded(
                    child: ClipRect(
                      child: LayoutBuilder(
                        builder: (context, constraints) {
                          final viewportSize = MediaQuery.sizeOf(context);
                          final screenWidth = viewportSize.width;
                          final globeVerticalOffset = math.max(
                            0.0,
                            (viewportSize.height - constraints.maxHeight) / 2,
                          );
                          final radius = math.min(
                            screenWidth * 0.5,
                            constraints.maxHeight * 0.48,
                          );
                          return OverflowBox(
                            minWidth: screenWidth,
                            maxWidth: screenWidth,
                            alignment: Alignment.center,
                            child: SizedBox(
                              width: screenWidth,
                              height: constraints.maxHeight,
                              child: Stack(
                                alignment: Alignment.center,
                                clipBehavior: Clip.none,
                                children: [
                                  const Positioned.fill(
                                    child: CustomPaint(
                                      painter: _OrbitRingsPainter(alpha: 55),
                                    ),
                                  ),
                                  DecoratedBox(
                                    decoration: const BoxDecoration(
                                      shape: BoxShape.circle,
                                      gradient: RadialGradient(
                                        colors: [
                                          Color(0x263D70D7),
                                          Color(0x00020613),
                                        ],
                                      ),
                                    ),
                                    child: SizedBox(
                                      width: radius * 2.5,
                                      height: radius * 2.5,
                                    ),
                                  ),
                                  OverflowBox(
                                    minWidth: screenWidth,
                                    maxWidth: screenWidth,
                                    minHeight: viewportSize.height,
                                    maxHeight: viewportSize.height,
                                    alignment: Alignment.topCenter,
                                    child: Transform.translate(
                                      offset: Offset(0, -globeVerticalOffset),
                                      child: SizedBox(
                                        width: screenWidth,
                                        height: viewportSize.height,
                                        child: FlutterEarthGlobe(
                                          controller: _controller,
                                          radius: radius,
                                          onZoomChanged: (zoom) =>
                                              _refreshParticleDensity(zoom),
                                        ),
                                      ),
                                    ),
                                  ),
                                  const Positioned.fill(
                                    child: IgnorePointer(
                                      child: CustomPaint(
                                        painter: _OrbitRingsPainter(alpha: 28),
                                      ),
                                    ),
                                  ),
                                  if ((!_surfaceLoaded || !_countriesLoaded) &&
                                      _surfaceError == null)
                                    const CircularProgressIndicator(
                                      color: Color(0xFF9AB9FF),
                                    ),
                                  if (_surfaceError != null)
                                    Container(
                                      margin: const EdgeInsets.all(28),
                                      padding: const EdgeInsets.all(16),
                                      decoration: BoxDecoration(
                                        color: const Color(0xFF101831),
                                        borderRadius: BorderRadius.circular(14),
                                        border: Border.all(
                                          color: const Color(0xFF334A83),
                                        ),
                                      ),
                                      child: Text(
                                        _surfaceError!,
                                        textAlign: TextAlign.center,
                                        style: const TextStyle(
                                          color: Color(0xFFF2F6FF),
                                          fontSize: 13,
                                        ),
                                      ),
                                    ),
                                  if (selectedCountryName != null)
                                    Positioned(
                                      left: 20,
                                      top: constraints.maxHeight * 0.32,
                                      child: _CountryTag(
                                        name: selectedCountryName,
                                        flag: _flagForCountryName(
                                          selectedCountryName,
                                        ),
                                      ),
                                    ),
                                  Positioned(
                                    right: 20,
                                    bottom: constraints.maxHeight * 0.18,
                                    child: _ZoomControls(
                                      onZoomIn: () => _zoomBy(0.4),
                                      onZoomOut: () => _zoomBy(-0.4),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ),
                  Row(
                    children: [
                      Expanded(
                        child: _GlobeActionButton(
                          icon: LucideIcons.globe,
                          label: 'Rotate',
                          isActive: _isAutoRotating,
                          onTap: _toggleRotation,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _GlobeActionButton(
                          icon: LucideIcons.shuffle,
                          label: 'Surprise Me',
                          isActive: false,
                          onTap: _surpriseMe,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 15,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFF111A38),
                      borderRadius: BorderRadius.circular(22),
                      border: Border.all(color: const Color(0xFF24335F)),
                    ),
                    child: const Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text('✨', style: TextStyle(fontSize: 16)),
                        SizedBox(width: 9),
                        Text(
                          'Discover a new destination',
                          style: TextStyle(
                            color: Color(0xFFE0E8FF),
                            fontSize: 14,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ParticleLodManager {
  static const int layerCount = 16;

  static int layerCountForZoom(double zoom) {
    if (zoom < 0.8) return 3;
    if (zoom < 1.6) return 5;
    if (zoom < 2.4) return 9;
    return layerCount;
  }
}

class _ParticleField {
  final List<List<Point>> layers;
  final Map<String, String> regionIdByPointId;
  final Map<String, PointStyle> baseStyleByPointId;

  const _ParticleField({
    required this.layers,
    required this.regionIdByPointId,
    required this.baseStyleByPointId,
  });
}

class _ParticleEngine {
  static const double _spacing = 0.7;
  static const double _latitudeBandSize = 2;

  final List<_CountryPolygon> polygons;
  final Map<String, String> regionIdByCountryName;
  final void Function(String regionId, String countryName) onCountryTap;
  final Map<int, List<_CountryPolygon>> _polygonsByLatitudeBand;

  _ParticleEngine({
    required this.polygons,
    required this.regionIdByCountryName,
    required this.onCountryTap,
  }) : _polygonsByLatitudeBand = _buildLatitudeIndex(polygons);

  static Map<int, List<_CountryPolygon>> _buildLatitudeIndex(
    List<_CountryPolygon> polygons,
  ) {
    final index = <int, List<_CountryPolygon>>{};
    for (final polygon in polygons) {
      final firstBand = _latitudeBand(polygon.outerRing.minLatitude);
      final lastBand = _latitudeBand(polygon.outerRing.maxLatitude);
      for (var band = firstBand; band <= lastBand; band++) {
        index.putIfAbsent(band, () => []).add(polygon);
      }
    }
    return index;
  }

  static int _latitudeBand(double latitude) =>
      ((latitude + 90) / _latitudeBandSize).floor();

  _ParticleField generate() {
    final layers = List<List<Point>>.generate(
      _ParticleLodManager.layerCount,
      (_) => <Point>[],
    );
    final regionIdByPointId = <String, String>{};
    final baseStyleByPointId = <String, PointStyle>{};
    final representedPolygons = <_CountryPolygon>{};
    var pointIndex = 0;

    void addParticle({
      required double latitude,
      required double longitude,
      required _CountryPolygon country,
      required bool islandMarker,
      required int layer,
    }) {
      final regionId = regionIdByCountryName[country.countryName];
      if (regionId == null) return;

      final variation =
          (math.sin((latitude + 91) * 12.9898 + (longitude + 181) * 78.233) *
                  43758.5453)
              .abs() %
          1;
      final pointId = 'particle-${pointIndex++}';
      final style = PointStyle(
        color: Color.lerp(
          const Color(0xFF8CB5FF),
          const Color(0xFFFFFFFF),
          variation * 0.78,
        )!.withAlpha(150 + (variation * 105).round()),
        size: islandMarker ? 2.2 + variation * 0.5 : 1.1 + variation * 0.45,
        transitionDuration: 220,
        merge: true,
      );
      layers[layer].add(
        Point(
          id: pointId,
          coordinates: GlobeCoordinates(latitude, longitude),
          style: style,
          onTap: () => onCountryTap(regionId, country.countryName),
        ),
      );
      regionIdByPointId[pointId] = regionId;
      baseStyleByPointId[pointId] = style;
    }

    var latitudeIndex = 0;
    for (var latitude = -80.0; latitude <= 84; latitude += _spacing) {
      final latitudeRadians = latitude * math.pi / 180;
      final longitudeSpacing =
          _spacing / math.max(math.cos(latitudeRadians).abs(), 0.35);
      final candidatePolygons =
          _polygonsByLatitudeBand[_latitudeBand(latitude)] ?? const [];
      var longitudeIndex = 0;

      for (
        var longitude = -180.0;
        longitude < 180;
        longitude += longitudeSpacing
      ) {
        _CountryPolygon? country;
        for (final polygon in candidatePolygons) {
          if (polygon.contains(longitude, latitude)) {
            country = polygon;
            break;
          }
        }
        if (country != null) {
          representedPolygons.add(country);
          addParticle(
            latitude: latitude,
            longitude: longitude,
            country: country,
            islandMarker: false,
            layer: _layerForGridCell(latitudeIndex, longitudeIndex),
          );
        }
        longitudeIndex++;
      }
      latitudeIndex++;
    }

    for (final polygon in polygons) {
      if (representedPolygons.contains(polygon)) continue;
      final interiorPoint = polygon.findInteriorPoint();
      if (interiorPoint == null) continue;
      final longitude = ((interiorPoint.dx + 180) % 360 + 360) % 360 - 180;
      addParticle(
        latitude: interiorPoint.dy,
        longitude: longitude,
        country: polygon,
        islandMarker: true,
        layer: 0,
      );
    }

    return _ParticleField(
      layers: layers,
      regionIdByPointId: regionIdByPointId,
      baseStyleByPointId: baseStyleByPointId,
    );
  }

  int _layerForGridCell(int latitudeIndex, int longitudeIndex) {
    final hash = (latitudeIndex * 73856093) ^ (longitudeIndex * 19349663);
    return ((hash ^ (hash >> 13)) & 0x7FFFFFFF) %
        _ParticleLodManager.layerCount;
  }
}

class _CountryPolygon {
  final String countryName;
  final _CountryRing outerRing;
  final List<_CountryRing> holes;

  _CountryPolygon(this.countryName, List<List<Offset>> rings)
    : outerRing = _CountryRing(rings.first),
      holes = rings.skip(1).map((ring) => _CountryRing(ring)).toList();

  bool contains(double longitude, double latitude) {
    if (!outerRing.contains(longitude, latitude)) return false;
    return !holes.any((hole) => hole.contains(longitude, latitude));
  }

  double get boundingArea =>
      (outerRing.maxLongitude - outerRing.minLongitude) *
      (outerRing.maxLatitude - outerRing.minLatitude);

  Offset? findInteriorPoint() {
    final center = Offset(
      (outerRing.minLongitude + outerRing.maxLongitude) / 2,
      (outerRing.minLatitude + outerRing.maxLatitude) / 2,
    );
    if (contains(center.dx, center.dy)) return center;

    const divisions = 24;
    for (var y = 0; y < divisions; y++) {
      final latitude =
          outerRing.minLatitude +
          (y + 0.5) *
              (outerRing.maxLatitude - outerRing.minLatitude) /
              divisions;
      for (var x = 0; x < divisions; x++) {
        final longitude =
            outerRing.minLongitude +
            (x + 0.5) *
                (outerRing.maxLongitude - outerRing.minLongitude) /
                divisions;
        if (contains(longitude, latitude)) {
          return Offset(longitude, latitude);
        }
      }
    }

    return outerRing.points.first;
  }
}

class _CountryRing {
  final List<Offset> points;
  final double minLongitude;
  final double maxLongitude;
  final double minLatitude;
  final double maxLatitude;

  factory _CountryRing(List<Offset> coordinates) {
    final points = <Offset>[];
    var previousLongitude = coordinates.first.dx;
    points.add(Offset(previousLongitude, coordinates.first.dy));
    for (final coordinate in coordinates.skip(1)) {
      var longitude = coordinate.dx;
      while (longitude - previousLongitude > 180) {
        longitude -= 360;
      }
      while (longitude - previousLongitude < -180) {
        longitude += 360;
      }
      points.add(Offset(longitude, coordinate.dy));
      previousLongitude = longitude;
    }

    var minLongitude = points.first.dx;
    var maxLongitude = points.first.dx;
    var minLatitude = points.first.dy;
    var maxLatitude = points.first.dy;
    for (final point in points.skip(1)) {
      minLongitude = math.min(minLongitude, point.dx);
      maxLongitude = math.max(maxLongitude, point.dx);
      minLatitude = math.min(minLatitude, point.dy);
      maxLatitude = math.max(maxLatitude, point.dy);
    }
    return _CountryRing._(
      points,
      minLongitude,
      maxLongitude,
      minLatitude,
      maxLatitude,
    );
  }

  const _CountryRing._(
    this.points,
    this.minLongitude,
    this.maxLongitude,
    this.minLatitude,
    this.maxLatitude,
  );

  bool contains(double longitude, double latitude) {
    final centerLongitude = (minLongitude + maxLongitude) / 2;
    var adjustedLongitude = longitude;
    while (adjustedLongitude - centerLongitude > 180) {
      adjustedLongitude -= 360;
    }
    while (adjustedLongitude - centerLongitude < -180) {
      adjustedLongitude += 360;
    }
    if (adjustedLongitude < minLongitude ||
        adjustedLongitude > maxLongitude ||
        latitude < minLatitude ||
        latitude > maxLatitude) {
      return false;
    }

    var isInside = false;
    for (
      var current = 0, previous = points.length - 1;
      current < points.length;
      previous = current++
    ) {
      final currentPoint = points[current];
      final previousPoint = points[previous];
      final crossesLatitude =
          (currentPoint.dy > latitude) != (previousPoint.dy > latitude);
      if (!crossesLatitude) continue;

      final crossingLongitude =
          (previousPoint.dx - currentPoint.dx) *
              (latitude - currentPoint.dy) /
              (previousPoint.dy - currentPoint.dy) +
          currentPoint.dx;
      if (adjustedLongitude < crossingLongitude) {
        isInside = !isInside;
      }
    }
    return isInside;
  }
}

class _GlobeActionButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool isActive;
  final VoidCallback onTap;

  const _GlobeActionButton({
    required this.icon,
    required this.label,
    required this.isActive,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final background = isActive
        ? const Color(0xFF1B2B59)
        : const Color(0xFF111A38);
    return Material(
      color: background,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(21),
        side: BorderSide(
          color: isActive ? const Color(0xFF648CFF) : const Color(0xFF283865),
        ),
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(21),
        child: SizedBox(
          height: 62,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 20, color: const Color(0xFFE3EBFF)),
              const SizedBox(width: 9),
              Text(
                label,
                style: const TextStyle(
                  color: Color(0xFFF2F6FF),
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CountryTag extends StatelessWidget {
  final String name;
  final String flag;

  const _CountryTag({required this.name, required this.flag});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
      decoration: BoxDecoration(
        color: const Color(0xF2101931),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: const Color(0xFFFFD166)),
        boxShadow: const [
          BoxShadow(
            color: Color(0x66000000),
            blurRadius: 16,
            offset: Offset(0, 5),
          ),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(flag, style: const TextStyle(fontSize: 14)),
          const SizedBox(width: 7),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 125),
            child: Text(
              name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: Color(0xFFF2F6FF),
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ZoomControls extends StatelessWidget {
  final VoidCallback onZoomIn;
  final VoidCallback onZoomOut;

  const _ZoomControls({required this.onZoomIn, required this.onZoomOut});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: const Color(0xF2101931),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: const BorderSide(color: Color(0xFF3A4D7B)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
            onPressed: onZoomIn,
            tooltip: 'Zoom in',
            icon: const Icon(Icons.add_rounded),
            color: const Color(0xFFE3EBFF),
            visualDensity: VisualDensity.compact,
          ),
          Container(height: 1, width: 28, color: const Color(0xFF3A4D7B)),
          IconButton(
            onPressed: onZoomOut,
            tooltip: 'Zoom out',
            icon: const Icon(Icons.remove_rounded),
            color: const Color(0xFFE3EBFF),
            visualDensity: VisualDensity.compact,
          ),
        ],
      ),
    );
  }
}

class _GlobeStyleSelector extends StatelessWidget {
  final bool isParticleGlobe;
  final ValueChanged<bool> onChanged;

  const _GlobeStyleSelector({
    required this.isParticleGlobe,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: const Color(0xFF101831),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFF283865)),
      ),
      child: Row(
        children: [
          Expanded(
            child: _GlobeStyleOption(
              icon: LucideIcons.sparkles,
              label: 'Particle Globe',
              isSelected: isParticleGlobe,
              onTap: () => onChanged(true),
            ),
          ),
          Expanded(
            child: _GlobeStyleOption(
              icon: LucideIcons.globe,
              label: 'Green Earth',
              isSelected: !isParticleGlobe,
              onTap: () => onChanged(false),
            ),
          ),
        ],
      ),
    );
  }
}

class _GlobeStyleOption extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool isSelected;
  final VoidCallback onTap;

  const _GlobeStyleOption({
    required this.icon,
    required this.label,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: isSelected ? const Color(0xFF1B2B59) : Colors.transparent,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: SizedBox(
          height: 42,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                icon,
                size: 16,
                color: isSelected
                    ? const Color(0xFFE3EBFF)
                    : const Color(0xFF91A2C6),
              ),
              const SizedBox(width: 8),
              Text(
                label,
                style: TextStyle(
                  color: isSelected
                      ? const Color(0xFFF2F6FF)
                      : const Color(0xFF91A2C6),
                  fontSize: 13,
                  fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _StarfieldPainter extends CustomPainter {
  const _StarfieldPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final random = math.Random(19);
    for (var index = 0; index < 110; index++) {
      final x = random.nextDouble() * size.width;
      final y = random.nextDouble() * size.height;
      final radius = 0.35 + random.nextDouble() * 0.8;
      final alpha = 45 + random.nextInt(125);
      canvas.drawCircle(
        Offset(x, y),
        radius,
        Paint()..color = const Color(0xFFB9CDFF).withAlpha(alpha),
      );
    }
  }

  @override
  bool shouldRepaint(covariant _StarfieldPainter oldDelegate) => false;
}

class _OrbitRingsPainter extends CustomPainter {
  final int alpha;

  const _OrbitRingsPainter({required this.alpha});

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final paint = Paint()
      ..color = const Color(0xFF7596FF).withAlpha(alpha)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    const rings = [
      (rotation: -0.27, width: 1.48, height: 0.76),
      (rotation: 0.36, width: 1.32, height: 0.92),
      (rotation: -0.58, width: 1.6, height: 0.58),
    ];

    for (final ring in rings) {
      canvas
        ..save()
        ..translate(center.dx, center.dy)
        ..rotate(ring.rotation)
        ..drawOval(
          Rect.fromCenter(
            center: Offset.zero,
            width: size.width * ring.width,
            height: size.height * ring.height,
          ),
          paint,
        )
        ..restore();
    }
  }

  @override
  bool shouldRepaint(covariant _OrbitRingsPainter oldDelegate) =>
      alpha != oldDelegate.alpha;
}

class _GlobeDestination {
  final String name;
  final String flag;
  final double latitude;
  final double longitude;

  const _GlobeDestination({
    required this.name,
    required this.flag,
    required this.latitude,
    required this.longitude,
  });
}

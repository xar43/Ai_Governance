import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:geolocator/geolocator.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import '../../core/issue_service.dart';
import '../../theme/app_colors.dart';
import '../../utils/dummy_data.dart';
import '../../utils/lucide_icons.dart';
import 'home_strings.dart';
import 'widgets/ai_assist_sheet.dart';
import 'widgets/civic_feed_body.dart';
import 'widgets/home_header.dart';

/// The primary Home screen of the Civic Reporting platform.
/// Coordinates the animated expandable map header, interactive civic feed,
/// search filters, and AI assistant modal.
class HomeScreen extends StatefulWidget {
  final VoidCallback? onOpenDrawer;
  const HomeScreen({super.key, this.onOpenDrawer});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen>
    with SingleTickerProviderStateMixin {
  final _searchController = TextEditingController();
  final _scrollController = ScrollController();
  final Set<Marker> _markers = {};
  GoogleMapController? _mapController;
  String? _darkMapStyle;

  late final Stream<List<Issue>> _issuesStream =
      IssueService().getIssuesStream();
  StreamSubscription<List<Issue>>? _issuesSubscription;

  AnimationController? _expandController;
  Animation<double>? _expandAnimation;
  bool _isMapExpanded = false;

  Timer? _searchDebounce;
  String _searchQuery = '';
  List<Issue> _latestIssues = [];

  void _initAnimationIfNeeded() {
    if (_expandController == null) {
      final ctrl = AnimationController(
        vsync: this,
        duration: const Duration(milliseconds: 380),
      );
      _expandAnimation = CurvedAnimation(
        parent: ctrl,
        curve: Curves.easeInOutCubic,
      );
      _expandController = ctrl;
    }
  }

  @override
  void initState() {
    super.initState();
    _initAnimationIfNeeded();
    _loadDarkMapStyle();
    _issuesSubscription = _issuesStream.listen((issues) {
      _updateMapMarkers(issues);
    });

    _searchController.addListener(() {
      _searchDebounce?.cancel();
      _searchDebounce = Timer(const Duration(milliseconds: 300), () {
        if (!mounted) return;
        final q = _searchController.text.trim().toLowerCase();
        if (_searchQuery != q) {
          setState(() {
            _searchQuery = q;
          });
          _filterAndSetMarkers();
        }
      });
    });
  }

  Future<void> _loadDarkMapStyle() async {
    try {
      final style = await rootBundle.loadString('assets/map_style_dark.json');
      if (!mounted) return;
      setState(() => _darkMapStyle = style);
    } catch (e) {
      debugPrint('Failed to load dark map style: $e');
    }
  }

  Future<void> _initUserLocationCamera() async {
    try {
      final perm = await Geolocator.checkPermission();
      if (perm == LocationPermission.always ||
          perm == LocationPermission.whileInUse) {
        final pos = await Geolocator.getLastKnownPosition() ??
            await Geolocator.getCurrentPosition(
              timeLimit: const Duration(seconds: 4),
            );
        if (!mounted || _mapController == null) return;
        _mapController!.animateCamera(
          CameraUpdate.newLatLngZoom(
            LatLng(pos.latitude, pos.longitude),
            14.5,
          ),
        );
      }
    } catch (e) {
      debugPrint('Location camera init: $e');
    }
  }

  void _filterAndSetMarkers() {
    final issues = _latestIssues;
    final q = _searchQuery.toLowerCase();
    final newMarkers = <Marker>{};

    for (int i = 0; i < issues.length; i++) {
      final issue = issues[i];

      if (q.isNotEmpty) {
        final matches = issue.title.toLowerCase().contains(q) ||
            issue.description.toLowerCase().contains(q) ||
            issue.category.toLowerCase().contains(q);
        if (!matches) continue;
      }

      final lat = issue.latitude ?? (28.6139 + ((i % 5) * 0.007) - 0.014);
      final lng = issue.longitude ?? (77.2090 + ((i % 4) * 0.007) - 0.010);

      final isResolved = issue.status.toLowerCase() == 'resolved' ||
          issue.status.toLowerCase() == 'solved';
      final markerHue = isResolved
          ? BitmapDescriptor.hueGreen
          : (issue.priority.toLowerCase() == 'high' ||
                  issue.priority.toLowerCase() == 'urgent')
              ? BitmapDescriptor.hueRed
              : BitmapDescriptor.hueOrange;

      newMarkers.add(
        Marker(
          markerId: MarkerId(issue.id),
          position: LatLng(lat, lng),
          icon: BitmapDescriptor.defaultMarkerWithHue(markerHue),
          infoWindow: InfoWindow(
            title: issue.title,
            snippet: '${issue.category} • ${issue.status}',
          ),
        ),
      );
    }

    if (!setEquals(_markers, newMarkers)) {
      if (mounted) {
        setState(() {
          _markers.clear();
          _markers.addAll(newMarkers);
        });
      }
    }
  }

  void _updateMapMarkers(List<Issue> issues) {
    _latestIssues = issues;
    _filterAndSetMarkers();
  }

  @override
  void dispose() {
    _searchDebounce?.cancel();
    _issuesSubscription?.cancel();
    _expandController?.dispose();
    _searchController.dispose();
    _mapController?.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _expandMap() {
    _initAnimationIfNeeded();
    if (!_isMapExpanded) {
      setState(() {
        _isMapExpanded = true;
      });
      _expandController?.forward();
    }
  }

  void _collapseMap() {
    _initAnimationIfNeeded();
    if (_isMapExpanded) {
      setState(() {
        _isMapExpanded = false;
      });
      _expandController?.reverse();
    }
  }

  @override
  Widget build(BuildContext context) {
    _initAnimationIfNeeded();

    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primary = isDark ? Colors.black : AppColors.headerNavy;
    final bg = isDark ? Colors.black : AppColors.bgLight;

    return Scaffold(
      backgroundColor: bg,
      body: NestedScrollView(
        controller: _scrollController,
        physics: _isMapExpanded
            ? const NeverScrollableScrollPhysics()
            : const ClampingScrollPhysics(),
        headerSliverBuilder: (context, innerBoxIsScrolled) {
          return [
            HomeHeader(
              expandAnimation: _expandAnimation!,
              isMapExpanded: _isMapExpanded,
              darkMapStyle: _darkMapStyle,
              markers: _markers,
              searchController: _searchController,
              onOpenDrawer: widget.onOpenDrawer,
              onExpandMap: _expandMap,
              onCollapseMap: _collapseMap,
              onMapCreated: (controller) {
                _mapController = controller;
                _initUserLocationCamera();
              },
            ),
          ];
        },
        body: GestureDetector(
          behavior: HitTestBehavior.translucent,
          onHorizontalDragEnd: (details) {
            if (!_isMapExpanded && (details.primaryVelocity ?? 0) > 180) {
              widget.onOpenDrawer?.call();
            }
          },
          child: Container(
            decoration: BoxDecoration(
              color: bg,
              borderRadius:
                  const BorderRadius.vertical(top: Radius.circular(20)),
            ),
            child: CivicFeedBody(
              searchQuery: _searchQuery,
              issuesStream: _issuesStream,
              onIssueTapped: (lat, lng, id) {
                if (_scrollController.hasClients) {
                  _scrollController.animateTo(
                    0,
                    duration: const Duration(milliseconds: 500),
                    curve: Curves.easeInOut,
                  );
                }
                _mapController?.animateCamera(
                  CameraUpdate.newLatLngZoom(LatLng(lat, lng), 17.0),
                );
                _mapController?.showMarkerInfoWindow(MarkerId(id));
              },
            ),
          ),
        ),
      ),
      floatingActionButton: _isMapExpanded
          ? null
          : FloatingActionButton.extended(
              onPressed: () => showAIAssistSheet(context),
              backgroundColor: primary,
              icon: const Icon(LucideIcons.bot, color: Colors.white),
              label: const Text(
                HomeStrings.aiAssist,
                style: TextStyle(color: Colors.white),
              ),
            ),
    );
  }
}

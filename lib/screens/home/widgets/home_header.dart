import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import '../../../theme/app_colors.dart';
import '../../../utils/lucide_icons.dart';
import '../home_strings.dart';

/// Collapsible and expandable header for the Home screen.
/// Includes animated Google Map, search bars, "Hello, Citizen" circumference arc,
/// and full-screen map interaction controls.
class HomeHeader extends StatefulWidget {
  final Animation<double> expandAnimation;
  final bool isMapExpanded;
  final String? darkMapStyle;
  final Set<Marker> markers;
  final TextEditingController searchController;
  final VoidCallback? onOpenDrawer;
  final VoidCallback onExpandMap;
  final VoidCallback onCollapseMap;
  final void Function(GoogleMapController controller) onMapCreated;

  const HomeHeader({
    super.key,
    required this.expandAnimation,
    required this.isMapExpanded,
    this.darkMapStyle,
    required this.markers,
    required this.searchController,
    this.onOpenDrawer,
    required this.onExpandMap,
    required this.onCollapseMap,
    required this.onMapCreated,
  });

  @override
  State<HomeHeader> createState() => _HomeHeaderState();
}

class _HomeHeaderState extends State<HomeHeader> {
  double _dragStartY = 0;
  double _dragDeltaY = 0;
  double _dragStartX = 0;
  double _dragDeltaX = 0;
  bool _isDraggingMap = false;

  Widget _buildMapIndicator({
    required double top,
    required double left,
    required Color color,
  }) {
    return Positioned(
      top: top,
      left: left,
      child: Icon(LucideIcons.mapPin, color: color, size: 30),
    );
  }

  Widget _buildAvatarButton() {
    final user = FirebaseAuth.instance.currentUser;
    final photoUrl = user?.photoURL;
    final displayName = user?.displayName ?? 'Citizen';
    final initial = displayName.trim().isNotEmpty
        ? displayName.trim()[0].toUpperCase()
        : 'C';

    return Semantics(
      button: true,
      label: 'Profile: $displayName',
      child: Tooltip(
        message: HomeStrings.profileTooltip,
        child: Container(
          width: 38,
          height: 38,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(
              color: Colors.white.withValues(alpha: 0.85),
              width: 1.5,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.35),
                blurRadius: 6,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: ClipOval(
            child: photoUrl != null && photoUrl.isNotEmpty
                ? CachedNetworkImage(
                    imageUrl: photoUrl,
                    fit: BoxFit.cover,
                    placeholder: (context, url) => Container(
                      color: Colors.grey.withValues(alpha: 0.2),
                    ),
                    errorWidget: (context, url, error) =>
                        _buildAvatarFallback(initial),
                  )
                : _buildAvatarFallback(initial),
          ),
        ),
      ),
    );
  }

  Widget _buildAvatarFallback(String initial) {
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [AppColors.headerNavy, AppColors.headerNavyGradientEnd],
        ),
      ),
      alignment: Alignment.center,
      child: Text(
        initial,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 14,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }

  Widget _buildSearchBar(bool isDark, Color text, Color subtext) {
    return Container(
      height: 48,
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF161B22) : Colors.white,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(
          color: isDark ? Colors.white24 : const Color(0xFFE2E8F0),
          width: 1.2,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.35 : 0.08),
            blurRadius: 14,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      padding: const EdgeInsets.symmetric(horizontal: 6),
      child: Center(
        child: TextField(
          controller: widget.searchController,
          textAlignVertical: TextAlignVertical.center,
          style: TextStyle(
            color: text,
            fontSize: 14,
            fontWeight: FontWeight.w500,
          ),
          decoration: InputDecoration(
            isDense: true,
            hintText: HomeStrings.searchHint,
            hintStyle: TextStyle(
              color: subtext.withValues(alpha: 0.8),
              fontSize: 14,
              fontWeight: FontWeight.w400,
            ),
            prefixIcon: Icon(
              LucideIcons.search,
              size: 19,
              color: isDark ? Colors.white70 : AppColors.headerNavy,
            ),
            suffixIcon: widget.searchController.text.isNotEmpty
                ? IconButton(
                    icon: Icon(Icons.close, size: 18, color: subtext),
                    onPressed: () {
                      widget.searchController.clear();
                    },
                  )
                : null,
            filled: false,
            border: InputBorder.none,
            enabledBorder: InputBorder.none,
            focusedBorder: InputBorder.none,
            disabledBorder: InputBorder.none,
            errorBorder: InputBorder.none,
            focusedErrorBorder: InputBorder.none,
            contentPadding: const EdgeInsets.symmetric(vertical: 12),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primary = isDark ? Colors.black : AppColors.headerNavy;
    final text = isDark ? AppColors.darkModeText : AppColors.darkText;
    final subtext =
        isDark ? AppColors.darkModeSecondaryText : AppColors.secondaryText;
    final screenHeight = MediaQuery.of(context).size.height;

    const double defaultHeaderHeight = 310.0;

    return AnimatedBuilder(
      animation: widget.expandAnimation,
      builder: (context, _) {
        final animValue = widget.expandAnimation.value;
        final currentExpandedHeight = defaultHeaderHeight +
            (animValue * (screenHeight - defaultHeaderHeight));
        final currentRadius = 25.0 * (1.0 - animValue);

        return SliverAppBar(
          expandedHeight: currentExpandedHeight,
          toolbarHeight: 74.0,
          pinned: true,
          elevation: 0,
          backgroundColor: primary,
          leading: Align(
            alignment: Alignment.topLeft,
            child: Padding(
              padding: const EdgeInsets.only(left: 10.0, top: 8.0),
              child: GestureDetector(
                onTap: widget.onOpenDrawer,
                child: _buildAvatarButton(),
              ),
            ),
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.vertical(
              bottom: Radius.circular(currentRadius),
            ),
          ),
          flexibleSpace: ClipRRect(
            borderRadius: BorderRadius.vertical(
              bottom: Radius.circular(currentRadius),
            ),
            child: LayoutBuilder(
              builder: (context, constraints) {
                final currentHeight = constraints.maxHeight;
                final topPadding = MediaQuery.of(context).padding.top;
                final searchBarHeight = 70.0 * (1.0 - animValue);
                const double toolbarH = 74.0;
                final minHeight = toolbarH + topPadding + searchBarHeight;
                final double heightRange = currentExpandedHeight - minHeight;
                final double scrollProgress = heightRange > 1.0
                    ? ((currentHeight - minHeight) / heightRange).clamp(0.0, 1.0)
                    : 0.0;

                final double avatarTop = topPadding + 8.0;
                final double searchBarTop = currentHeight - searchBarHeight;
                final double t = scrollProgress.clamp(0.0, 1.0);

                // Raise your voice stationed just above the search bar
                final double raiseVoiceTop = searchBarTop - 27.0;

                // Hello, Citizen target position when expanded
                final double helloExpandedTop = raiseVoiceTop - 21.0;

                double helloLeft;
                double helloTop;

                if (t < 0.45) {
                  // Phase 1: Arcs around circumference of avatar circle
                  final double phase1T =
                      Curves.easeInOut.transform((t / 0.45).clamp(0.0, 1.0));
                  final double angle = (math.pi / 2.0) * phase1T;
                  helloLeft = 20.0 + (38.0 * math.cos(angle));
                  helloTop = avatarTop + (38.0 * math.sin(angle));
                } else {
                  // Phase 2: Glides smoothly down to sit right above "Raise your voice"
                  final double phase2T = Curves.easeInOutCubic
                      .transform(((t - 0.45) / 0.55).clamp(0.0, 1.0));
                  final double startTop = avatarTop + 38.0;
                  helloLeft = 20.0;
                  helloTop = startTop + (helloExpandedTop - startTop) * phase2T;
                }

                return Stack(
                  children: [
                    // Solid background color
                    Positioned.fill(
                      child: Container(color: primary),
                    ),

                    // 1. GoogleMap with Drag Detection
                    Positioned.fill(
                      child: Opacity(
                        opacity:
                            (scrollProgress * (1.0 - animValue) + animValue)
                                .clamp(0.0, 1.0),
                        child: Listener(
                          behavior: HitTestBehavior.translucent,
                          onPointerDown: (event) {
                            _dragStartX = event.position.dx;
                            _dragStartY = event.position.dy;
                            _dragDeltaX = 0;
                            _dragDeltaY = 0;
                            _isDraggingMap = true;
                          },
                          onPointerMove: (event) {
                            if (!_isDraggingMap) return;
                            _dragDeltaX = event.position.dx - _dragStartX;
                            _dragDeltaY = event.position.dy - _dragStartY;
                          },
                          onPointerUp: (event) {
                            if (!_isDraggingMap) return;
                            _isDraggingMap = false;
                            if (!widget.isMapExpanded &&
                                _dragDeltaX > 50 &&
                                _dragDeltaX > _dragDeltaY.abs()) {
                              widget.onOpenDrawer?.call();
                            } else if (!widget.isMapExpanded &&
                                _dragDeltaY > 50 &&
                                _dragDeltaY > _dragDeltaX.abs()) {
                              widget.onExpandMap();
                            }
                          },
                          onPointerCancel: (event) {
                            _isDraggingMap = false;
                          },
                          child: GoogleMap(
                            onMapCreated: widget.onMapCreated,
                            style: isDark ? widget.darkMapStyle : null,
                            initialCameraPosition: const CameraPosition(
                              target: LatLng(28.6139, 77.2090),
                              zoom: 14.0,
                            ),
                            markers: widget.markers,
                            zoomControlsEnabled: true,
                            myLocationButtonEnabled: true,
                            myLocationEnabled: true,
                            scrollGesturesEnabled: true,
                            zoomGesturesEnabled: true,
                            rotateGesturesEnabled: true,
                            tiltGesturesEnabled: true,
                            gestureRecognizers: <Factory<
                                OneSequenceGestureRecognizer>>{
                              Factory<OneSequenceGestureRecognizer>(
                                () => EagerGestureRecognizer(),
                              ),
                            },
                          ),
                        ),
                      ),
                    ),

                    // 2. Gradient Overlay (fades when expanded)
                    if (animValue < 0.95)
                      Positioned.fill(
                        child: Opacity(
                          opacity: (1.0 - animValue).clamp(0.0, 1.0),
                          child: Container(
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                begin: Alignment.topCenter,
                                end: Alignment.bottomCenter,
                                colors: [
                                  Colors.black.withValues(alpha: 0.6),
                                  Colors.transparent,
                                  Colors.black.withValues(alpha: 0.3),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),

                    // 3. Map Indicators (fades when scrolled up or expanded)
                    if (animValue < 0.8 && scrollProgress > 0.05)
                      Opacity(
                        opacity: (scrollProgress * (1.0 - animValue))
                            .clamp(0.0, 1.0),
                        child: Stack(
                          children: [
                            _buildMapIndicator(
                              top: 140,
                              left: 120,
                              color: Colors.red,
                            ),
                            _buildMapIndicator(
                              top: 220,
                              left: 240,
                              color: Colors.orange,
                            ),
                          ],
                        ),
                      ),

                    // 4. Slide down to expand hint
                    if (animValue < 0.2 && scrollProgress > 0.05)
                      Positioned(
                        bottom: 76,
                        right: 16,
                        child: Opacity(
                          opacity: (((scrollProgress - 0.25) / 0.75)
                                      .clamp(0.0, 1.0) *
                                  (1.0 - animValue))
                              .clamp(0.0, 1.0),
                          child: GestureDetector(
                            onTap: widget.onExpandMap,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 5,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.black.withValues(alpha: 0.65),
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(
                                  color: Colors.white.withValues(alpha: 0.25),
                                  width: 0.8,
                                ),
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.black.withValues(alpha: 0.3),
                                    blurRadius: 6,
                                  ),
                                ],
                              ),
                              child: const Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    LucideIcons.chevronDown,
                                    color: Colors.white,
                                    size: 13,
                                  ),
                                  SizedBox(width: 4),
                                  Text(
                                    HomeStrings.slideDownToExpand,
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontSize: 11,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),

                    // 5. Full Screen Controls (Only visible when map is expanded)
                    if (animValue > 0.25)
                      Positioned.fill(
                        child: Opacity(
                          opacity:
                              ((animValue - 0.25) / 0.75).clamp(0.0, 1.0),
                          child: SafeArea(
                            child: Stack(
                              children: [
                                Positioned(
                                  top: 8,
                                  left: 58,
                                  right: 16,
                                  child: Row(
                                    children: [
                                      Material(
                                        color: Colors.black
                                            .withValues(alpha: 0.65),
                                        shape: const CircleBorder(),
                                        child: IconButton(
                                          icon: const Icon(
                                            Icons.arrow_back,
                                            color: Colors.white,
                                            size: 20,
                                          ),
                                          tooltip: HomeStrings.backToFeed,
                                          onPressed: widget.onCollapseMap,
                                        ),
                                      ),
                                      const SizedBox(width: 10),
                                      Expanded(
                                        child: Container(
                                          height: 44,
                                          padding:
                                              const EdgeInsets.symmetric(
                                            horizontal: 14,
                                          ),
                                          decoration: BoxDecoration(
                                            color: isDark
                                                ? const Color(0xFF161B22)
                                                    .withValues(alpha: 0.92)
                                                : Colors.white
                                                    .withValues(alpha: 0.95),
                                            borderRadius:
                                                BorderRadius.circular(999),
                                            border: Border.all(
                                              color: isDark
                                                  ? Colors.white24
                                                  : const Color(0xFFE2E8F0),
                                              width: 1.1,
                                            ),
                                            boxShadow: [
                                              BoxShadow(
                                                color: Colors.black
                                                    .withValues(alpha: 0.18),
                                                blurRadius: 10,
                                                offset: const Offset(0, 3),
                                              ),
                                            ],
                                          ),
                                          child: Row(
                                            children: [
                                              Icon(
                                                LucideIcons.search,
                                                size: 16,
                                                color: isDark
                                                    ? Colors.white70
                                                    : Colors.black54,
                                              ),
                                              const SizedBox(width: 8),
                                              Expanded(
                                                child: TextField(
                                                  controller:
                                                      widget.searchController,
                                                  style: TextStyle(
                                                    fontSize: 13,
                                                    color: isDark
                                                        ? Colors.white
                                                        : Colors.black87,
                                                  ),
                                                  decoration:
                                                      InputDecoration(
                                                    hintText: HomeStrings
                                                        .searchMapHint,
                                                    hintStyle: TextStyle(
                                                      fontSize: 13,
                                                      color: isDark
                                                          ? Colors.white60
                                                          : Colors.black45,
                                                    ),
                                                    filled: false,
                                                    border: InputBorder.none,
                                                    enabledBorder:
                                                        InputBorder.none,
                                                    focusedBorder:
                                                        InputBorder.none,
                                                    disabledBorder:
                                                        InputBorder.none,
                                                    errorBorder:
                                                        InputBorder.none,
                                                    focusedErrorBorder:
                                                        InputBorder.none,
                                                    isDense: true,
                                                    contentPadding:
                                                        const EdgeInsets
                                                            .symmetric(
                                                            vertical: 8),
                                                    suffixIcon: widget
                                                            .searchController
                                                            .text
                                                            .isNotEmpty
                                                        ? GestureDetector(
                                                            onTap: () {
                                                              widget
                                                                  .searchController
                                                                  .clear();
                                                            },
                                                            child: Icon(
                                                              Icons.clear,
                                                              size: 16,
                                                              color: isDark
                                                                  ? Colors
                                                                      .white60
                                                                  : Colors
                                                                      .black45,
                                                            ),
                                                          )
                                                        : null,
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                Positioned(
                                  bottom: 24,
                                  left: 0,
                                  right: 0,
                                  child: Center(
                                    child: GestureDetector(
                                      onTap: widget.onCollapseMap,
                                      onVerticalDragEnd: (details) {
                                        if (details.primaryVelocity !=
                                                null &&
                                            details.primaryVelocity! < -50) {
                                          widget.onCollapseMap();
                                        }
                                      },
                                      child: Container(
                                        padding:
                                            const EdgeInsets.symmetric(
                                          horizontal: 20,
                                          vertical: 10,
                                        ),
                                        decoration: BoxDecoration(
                                          color: primary.withValues(
                                              alpha: 0.92),
                                          borderRadius:
                                              BorderRadius.circular(25),
                                          boxShadow: [
                                            BoxShadow(
                                              color: Colors.black
                                                  .withValues(alpha: 0.35),
                                              blurRadius: 10,
                                              offset: const Offset(0, 3),
                                            ),
                                          ],
                                        ),
                                        child: const Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Icon(
                                              LucideIcons.chevronUp,
                                              color: Colors.white,
                                              size: 18,
                                            ),
                                            SizedBox(width: 8),
                                            Text(
                                              HomeStrings.backToFeed,
                                              style: TextStyle(
                                                color: Colors.white,
                                                fontSize: 13,
                                                fontWeight: FontWeight.w600,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),

                    // 6. "Raise your voice"
                    Positioned(
                      left: 20.0,
                      top: raiseVoiceTop,
                      child: Opacity(
                        opacity: (1.0 - animValue).clamp(0.0, 1.0),
                        child: const Text(
                          HomeStrings.raiseYourVoice,
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 20.0,
                            fontWeight: FontWeight.bold,
                            letterSpacing: -0.4,
                          ),
                        ),
                      ),
                    ),

                    // 7. "Hello, Citizen 👋"
                    Positioned(
                      left: helloLeft,
                      top: helloTop,
                      child: Opacity(
                        opacity: (1.0 - animValue).clamp(0.0, 1.0),
                        child: Container(
                          height: 38.0,
                          alignment: Alignment.centerLeft,
                          child: Text(
                            HomeStrings.helloCitizen,
                            style: TextStyle(
                              color: Colors.white.withValues(
                                alpha: 0.82 +
                                    (0.18 * (1.0 - scrollProgress)),
                              ),
                              fontSize: 11.5 +
                                  (2.0 * (1.0 - scrollProgress)),
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
          bottom: PreferredSize(
            preferredSize: Size.fromHeight(
              70 * (1.0 - animValue),
            ),
            child: Opacity(
              opacity: (1.0 - animValue).clamp(0.0, 1.0),
              child: Container(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                child: _buildSearchBar(isDark, text, subtext),
              ),
            ),
          ),
        );
      },
    );
  }
}

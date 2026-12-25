import 'dart:async';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';
import 'package:digistore/core/constants/app_theme.dart';
import 'package:digistore/features/checkout/data/location_service.dart';

class AddressMapPickerScreen extends ConsumerStatefulWidget {
  final double? initialLatitude;
  final double? initialLongitude;

  const AddressMapPickerScreen({
    super.key,
    this.initialLatitude,
    this.initialLongitude,
  });

  @override
  ConsumerState<AddressMapPickerScreen> createState() =>
      _AddressMapPickerScreenState();
}

class _AddressMapPickerScreenState
    extends ConsumerState<AddressMapPickerScreen> {
  // Default ke Jakarta Pusat jika belum ada koordinat awal
  static const LatLng _defaultCenter = LatLng(-6.175392, 106.827153);

  late final MapController _mapController;
  final TextEditingController _searchCtrl = TextEditingController();

  late LatLng _currentCenter;
  String _resolvedAddress = 'Mengambil alamat...';
  bool _isResolvingAddress = false;
  bool _isLocating = false;
  bool _isSearching = false;
  Timer? _debounce;

  @override
  void initState() {
    super.initState();
    _mapController = MapController();
    _currentCenter = (widget.initialLatitude != null &&
            widget.initialLongitude != null)
        ? LatLng(widget.initialLatitude!, widget.initialLongitude!)
        : _defaultCenter;

    if (widget.initialLatitude != null && widget.initialLongitude != null) {
      _resolveAddress(_currentCenter);
    } else {
      _goToCurrentLocation(silentError: true);
    }
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _searchCtrl.dispose();
    _mapController.dispose();
    super.dispose();
  }

  Future<void> _resolveAddress(LatLng point) async {
    setState(() => _isResolvingAddress = true);
    final address = await ref
        .read(locationServiceProvider)
        .reverseGeocode(point.latitude, point.longitude);

    if (!mounted) return;
    setState(() {
      _resolvedAddress = address;
      _isResolvingAddress = false;
    });
  }

  void _onMapPositionChanged(MapCamera camera, bool hasGesture) {
    _currentCenter = camera.center;
    if (!hasGesture) return;

    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 550), () {
      _resolveAddress(_currentCenter);
    });
  }

  Future<void> _goToCurrentLocation({bool silentError = false}) async {
    setState(() => _isLocating = true);
    try {
      final pos = await ref.read(locationServiceProvider).getCurrentPosition();
      final target = LatLng(pos.latitude, pos.longitude);
      if (!mounted) return;
      _currentCenter = target;
      _mapController.move(target, 17.0);
      await _resolveAddress(target);
    } catch (e) {
      if (!mounted) return;
      if (silentError) {
        await _resolveAddress(_currentCenter);
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(e.toString()),
            backgroundColor: DigiTheme.discountRed,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isLocating = false);
    }
  }

  Future<void> _searchPlace() async {
    final query = _searchCtrl.text.trim();
    if (query.isEmpty) return;

    FocusScope.of(context).unfocus();
    setState(() => _isSearching = true);
    try {
      final location =
          await ref.read(locationServiceProvider).searchAddress(query);
      if (!mounted) return;
      if (location == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Lokasi tidak ditemukan. Coba kata kunci lain.'),
          ),
        );
        return;
      }

      final target = LatLng(location.latitude, location.longitude);
      _currentCenter = target;
      _mapController.move(target, 16.5);
      await _resolveAddress(target);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Gagal mencari lokasi: $e'),
          backgroundColor: DigiTheme.discountRed,
        ),
      );
    } finally {
      if (mounted) setState(() => _isSearching = false);
    }
  }

  void _confirmLocation() {
    Navigator.pop(
      context,
      LocationResult(
        latitude: _currentCenter.latitude,
        longitude: _currentCenter.longitude,
        formattedAddress: _resolvedAddress,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Pinpoint Alamat Pengantaran')),
      body: Stack(
        children: [
          // Peta OpenStreetMap
          FlutterMap(
            mapController: _mapController,
            options: MapOptions(
              initialCenter: _currentCenter,
              initialZoom: 16.0,
              onPositionChanged: _onMapPositionChanged,
            ),
            children: [
              TileLayer(
                urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                userAgentPackageName: 'com.digistore.app',
              ),
            ],
          ),

          // Pinpoint Tetap di Tengah Peta
          IgnorePointer(
            child: Center(
              child: Padding(
                padding: const EdgeInsets.only(bottom: 36),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: DigiTheme.inkPrimary,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: const Text(
                        'Geser peta untuk atur titik',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    const SizedBox(height: 4),
                    const Icon(
                      Icons.location_on_rounded,
                      size: 44,
                      color: DigiTheme.accent,
                    ),
                  ],
                ),
              ),
            ),
          ),

          // Search Bar Pencarian Alamat
          Positioned(
            top: 12,
            left: 16,
            right: 16,
            child: Material(
              elevation: 3,
              borderRadius: BorderRadius.circular(12),
              color: DigiTheme.surface,
              child: TextField(
                controller: _searchCtrl,
                textInputAction: TextInputAction.search,
                onSubmitted: (_) => _searchPlace(),
                decoration: InputDecoration(
                  hintText: 'Cari jalan, kecamatan, atau kota...',
                  border: InputBorder.none,
                  enabledBorder: InputBorder.none,
                  focusedBorder: InputBorder.none,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 14,
                  ),
                  suffixIcon: _isSearching
                      ? const Padding(
                          padding: EdgeInsets.all(12),
                          child: SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          ),
                        )
                      : IconButton(
                          icon: const Icon(Icons.search_rounded),
                          onPressed: _searchPlace,
                        ),
                ),
              ),
            ),
          ),

          // Tombol Lokasi Saya (GPS)
          Positioned(
            right: 16,
            bottom: 200,
            child: FloatingActionButton.small(
              heroTag: 'gps_locate_btn',
              backgroundColor: DigiTheme.surface,
              foregroundColor: DigiTheme.accent,
              onPressed: _isLocating ? null : () => _goToCurrentLocation(),
              child: _isLocating
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.my_location_rounded),
            ),
          ),

          // Panel Bawah Detail Alamat & Tombol Konfirmasi
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: Container(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 20),
              decoration: const BoxDecoration(
                color: DigiTheme.surface,
                borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
                border: Border(top: BorderSide(color: DigiTheme.borderSubtle)),
              ),
              child: SafeArea(
                top: false,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        const Icon(
                          Icons.pin_drop_outlined,
                          size: 18,
                          color: DigiTheme.accent,
                        ),
                        const SizedBox(width: 8),
                        const Text(
                          'Titik Lokasi Terpilih',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: DigiTheme.inkSecondary,
                          ),
                        ),
                        const Spacer(),
                        Text(
                          '${_currentCenter.latitude.toStringAsFixed(5)}, ${_currentCenter.longitude.toStringAsFixed(5)}',
                          style: const TextStyle(
                            fontSize: 11,
                            color: DigiTheme.inkSecondary,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    _isResolvingAddress
                        ? const Padding(
                            padding: EdgeInsets.symmetric(vertical: 8),
                            child: LinearProgressIndicator(minHeight: 3),
                          )
                        : Text(
                            _resolvedAddress,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                              color: DigiTheme.inkPrimary,
                            ),
                          ),
                    const SizedBox(height: 14),
                    ElevatedButton(
                      onPressed: _isResolvingAddress ? null : _confirmLocation,
                      child: const Text('Gunakan Lokasi Ini'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

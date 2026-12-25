import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:digistore/core/constants/app_theme.dart';
import 'package:digistore/features/checkout/data/location_service.dart';
import 'package:digistore/features/checkout/presentation/widgets/address_map_picker_screen.dart';
import 'package:digistore/features/profile/data/profile_repository.dart';
import 'package:digistore/features/profile/domain/address_model.dart';

class SavedAddressesScreen extends ConsumerWidget {
  final bool selectionMode;

  const SavedAddressesScreen({
    super.key,
    this.selectionMode = false,
  });

  Future<void> _openAddressForm(
    BuildContext context,
    WidgetRef ref, {
    AddressModel? existing,
  }) async {
    final profile = ref.read(userProfileProvider).value;
    final defaultName = (profile?['name'] as String?) ?? '';
    final defaultPhone = (profile?['phone'] as String?) ?? '';

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: DigiTheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
      ),
      builder: (_) => _AddressFormSheet(
        existing: existing,
        fallbackName: defaultName,
        fallbackPhone: defaultPhone,
      ),
    );
  }

  Future<void> _confirmDelete(
    BuildContext context,
    WidgetRef ref,
    AddressModel address,
  ) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Hapus Alamat'),
        content: Text('Hapus alamat "${address.label}"?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Batal'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: TextButton.styleFrom(foregroundColor: DigiTheme.discountRed),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );
    if (ok == true) {
      await ref.read(profileRepositoryProvider).deleteAddress(address.id);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final addressesAsync = ref.watch(userAddressesProvider);

    return Scaffold(
      appBar: AppBar(
        title: Text(selectionMode ? 'Pilih Alamat Pengiriman' : 'Daftar Alamat'),
      ),
      body: addressesAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (err, _) => Center(child: Text('Gagal memuat alamat: $err')),
        data: (addresses) {
          if (addresses.isEmpty) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(
                      Icons.location_off_outlined,
                      size: 64,
                      color: DigiTheme.inkSecondary,
                    ),
                    const SizedBox(height: 16),
                    const Text(
                      'Belum Ada Alamat Tersimpan',
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                        color: DigiTheme.inkPrimary,
                      ),
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Tambahkan alamat Rumah, Kantor, atau titik pengantaran lainnya.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: DigiTheme.inkSecondary),
                    ),
                    const SizedBox(height: 20),
                    ElevatedButton.icon(
                      onPressed: () => _openAddressForm(context, ref),
                      icon: const Icon(Icons.add_location_alt_outlined),
                      label: const Text('Tambah Alamat'),
                    ),
                  ],
                ),
              ),
            );
          }

          return ListView.separated(
            physics: const BouncingScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 90),
            itemCount: addresses.length,
            separatorBuilder: (context, index) => const SizedBox(height: 12),
            itemBuilder: (context, index) {
              final address = addresses[index];
              return InkWell(
                onTap: selectionMode
                    ? () => Navigator.pop(context, address)
                    : null,
                borderRadius: BorderRadius.circular(12),
                child: Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: DigiTheme.surface,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: address.isDefault
                          ? DigiTheme.accent
                          : DigiTheme.borderSubtle,
                      width: address.isDefault ? 1.4 : 1,
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Text(
                            address.label,
                            style: const TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 14,
                              color: DigiTheme.inkPrimary,
                            ),
                          ),
                          if (address.isDefault) ...[
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 7,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: DigiTheme.accent.withValues(alpha: 0.12),
                                borderRadius: BorderRadius.circular(4),
                              ),
                              child: const Text(
                                'Utama',
                                style: TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w700,
                                  color: DigiTheme.accent,
                                ),
                              ),
                            ),
                          ],
                          const Spacer(),
                          if (address.latitude != null &&
                              address.longitude != null)
                            const Icon(
                              Icons.gps_fixed_rounded,
                              size: 16,
                              color: Color(0xFF067647),
                            ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      if (address.recipientName.isNotEmpty)
                        Text(
                          '${address.recipientName} • ${address.phone}',
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: DigiTheme.inkPrimary,
                          ),
                        ),
                      const SizedBox(height: 4),
                      Text(
                        address.fullAddress,
                        style: const TextStyle(
                          fontSize: 13,
                          color: DigiTheme.inkSecondary,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          if (!address.isDefault)
                            TextButton(
                              onPressed: () => ref
                                  .read(profileRepositoryProvider)
                                  .setDefaultAddress(address),
                              child: const Text('Jadikan Utama'),
                            ),
                          TextButton(
                            onPressed: () => _openAddressForm(
                              context,
                              ref,
                              existing: address,
                            ),
                            child: const Text('Edit'),
                          ),
                          TextButton(
                            onPressed: () =>
                                _confirmDelete(context, ref, address),
                            style: TextButton.styleFrom(
                              foregroundColor: DigiTheme.discountRed,
                            ),
                            child: const Text('Hapus'),
                          ),
                          if (selectionMode) ...[
                            const Spacer(),
                            const Text(
                              'Pilih',
                              style: TextStyle(
                                color: DigiTheme.accent,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ],
                  ),
                ),
              );
            },
          );
        },
      ),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: DigiTheme.inkPrimary,
        foregroundColor: Colors.white,
        onPressed: () => _openAddressForm(context, ref),
        icon: const Icon(Icons.add_rounded),
        label: const Text('Tambah Alamat'),
      ),
    );
  }
}

class _AddressFormSheet extends ConsumerStatefulWidget {
  final AddressModel? existing;
  final String fallbackName;
  final String fallbackPhone;

  const _AddressFormSheet({
    required this.existing,
    required this.fallbackName,
    required this.fallbackPhone,
  });

  @override
  ConsumerState<_AddressFormSheet> createState() => _AddressFormSheetState();
}

class _AddressFormSheetState extends ConsumerState<_AddressFormSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _labelCtrl;
  late final TextEditingController _nameCtrl;
  late final TextEditingController _phoneCtrl;
  late final TextEditingController _addressCtrl;
  double? _lat;
  double? _lng;
  bool _isDefault = false;
  bool _isLocating = false;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _labelCtrl = TextEditingController(text: e?.label ?? 'Rumah');
    _nameCtrl = TextEditingController(
      text: e?.recipientName.isNotEmpty == true ? e!.recipientName : widget.fallbackName,
    );
    _phoneCtrl = TextEditingController(
      text: e?.phone.isNotEmpty == true ? e!.phone : widget.fallbackPhone,
    );
    _addressCtrl = TextEditingController(text: e?.fullAddress ?? '');
    _lat = e?.latitude;
    _lng = e?.longitude;
    _isDefault = e?.isDefault ?? false;
  }

  @override
  void dispose() {
    _labelCtrl.dispose();
    _nameCtrl.dispose();
    _phoneCtrl.dispose();
    _addressCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickOnMap() async {
    final result = await Navigator.push<LocationResult>(
      context,
      MaterialPageRoute(
        builder: (_) => AddressMapPickerScreen(
          initialLatitude: _lat,
          initialLongitude: _lng,
        ),
      ),
    );
    if (result != null && mounted) {
      setState(() {
        _addressCtrl.text = result.formattedAddress;
        _lat = result.latitude;
        _lng = result.longitude;
      });
    }
  }

  Future<void> _useGps() async {
    setState(() => _isLocating = true);
    try {
      final loc = ref.read(locationServiceProvider);
      final pos = await loc.getCurrentPosition();
      final text = await loc.reverseGeocode(pos.latitude, pos.longitude);
      if (!mounted) return;
      setState(() {
        _addressCtrl.text = text;
        _lat = pos.latitude;
        _lng = pos.longitude;
      });
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.toString()),
          backgroundColor: DigiTheme.discountRed,
        ),
      );
    } finally {
      if (mounted) setState(() => _isLocating = false);
    }
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isSaving = true);
    try {
      final model = AddressModel(
        id: widget.existing?.id ?? '',
        label: _labelCtrl.text.trim(),
        recipientName: _nameCtrl.text.trim(),
        phone: _phoneCtrl.text.trim(),
        fullAddress: _addressCtrl.text.trim(),
        latitude: _lat,
        longitude: _lng,
        isDefault: _isDefault,
      );
      await ref.read(profileRepositoryProvider).saveAddress(model);
      if (!mounted) return;
      Navigator.pop(context);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Gagal menyimpan alamat: $e'),
          backgroundColor: DigiTheme.discountRed,
        ),
      );
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 20, 20, bottomInset + 20),
      child: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                widget.existing == null ? 'Tambah Alamat Baru' : 'Edit Alamat',
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  color: DigiTheme.inkPrimary,
                ),
              ),
              const SizedBox(height: 14),
              TextFormField(
                controller: _labelCtrl,
                decoration: const InputDecoration(
                  labelText: 'Label Alamat (mis. Rumah, Kantor)',
                ),
                validator: (v) =>
                    (v == null || v.trim().isEmpty) ? 'Label wajib diisi' : null,
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: _nameCtrl,
                decoration: const InputDecoration(labelText: 'Nama Penerima'),
                validator: (v) =>
                    (v == null || v.trim().isEmpty) ? 'Nama wajib diisi' : null,
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: _phoneCtrl,
                keyboardType: TextInputType.phone,
                decoration: const InputDecoration(labelText: 'Nomor Telepon'),
                validator: (v) =>
                    (v == null || v.trim().length < 8) ? 'Nomor tidak valid' : null,
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _isSaving ? null : _pickOnMap,
                      icon: const Icon(Icons.map_outlined, size: 18),
                      label: const Text('Pinpoint Peta'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: (_isSaving || _isLocating) ? null : _useGps,
                      icon: _isLocating
                          ? const SizedBox(
                              width: 14,
                              height: 14,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.my_location_rounded, size: 18),
                      label: const Text('Lokasi Saya'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: _addressCtrl,
                maxLines: 3,
                decoration: const InputDecoration(labelText: 'Alamat Lengkap'),
                validator: (v) => (v == null || v.trim().length < 10)
                    ? 'Minimal 10 karakter'
                    : null,
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Jadikan sebagai alamat utama'),
                value: _isDefault,
                onChanged: (v) => setState(() => _isDefault = v),
              ),
              const SizedBox(height: 8),
              ElevatedButton(
                onPressed: _isSaving ? null : _save,
                child: _isSaving
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Text('Simpan Alamat'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

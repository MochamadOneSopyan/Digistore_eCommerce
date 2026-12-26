import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:digistore/core/constants/app_theme.dart';
import 'package:digistore/features/profile/data/profile_repository.dart';

final imagePickerProvider = Provider<ImagePicker>((ref) => ImagePicker());

enum _PhotoAction { camera, gallery, remove }

/// Foto profil yang bisa diketuk untuk mengganti atau menghapus foto.
/// Menampilkan [initial] jika pengguna belum punya foto.
class ProfilePhotoEditor extends ConsumerStatefulWidget {
  final Uint8List? photo;
  final String initial;

  const ProfilePhotoEditor({
    super.key,
    required this.photo,
    required this.initial,
  });

  @override
  ConsumerState<ProfilePhotoEditor> createState() => _ProfilePhotoEditorState();
}

class _ProfilePhotoEditorState extends ConsumerState<ProfilePhotoEditor> {
  static const double _size = 64;

  bool _isSaving = false;

  Future<void> _changePhoto() async {
    final picker = ref.read(imagePickerProvider);
    final action = await showModalBottomSheet<_PhotoAction>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (picker.supportsImageSource(ImageSource.camera))
              ListTile(
                leading: const Icon(Icons.photo_camera_outlined),
                title: const Text('Ambil dari Kamera'),
                onTap: () => Navigator.pop(ctx, _PhotoAction.camera),
              ),
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: const Text('Pilih dari Galeri'),
              onTap: () => Navigator.pop(ctx, _PhotoAction.gallery),
            ),
            if (widget.photo != null)
              ListTile(
                leading: const Icon(Icons.delete_outline_rounded),
                title: const Text('Hapus Foto'),
                iconColor: DigiTheme.discountRed,
                textColor: DigiTheme.discountRed,
                onTap: () => Navigator.pop(ctx, _PhotoAction.remove),
              ),
          ],
        ),
      ),
    );
    if (action == null || !mounted) return;

    final repository = ref.read(profileRepositoryProvider);
    setState(() => _isSaving = true);
    try {
      if (action == _PhotoAction.remove) {
        await repository.removePhoto();
        _showMessage('Foto profil dihapus.');
        return;
      }

      // Dikecilkan karena foto disimpan di dokumen profil Firestore.
      final file = await picker.pickImage(
        source: action == _PhotoAction.camera
            ? ImageSource.camera
            : ImageSource.gallery,
        maxWidth: 400,
        maxHeight: 400,
        imageQuality: 80,
        preferredCameraDevice: CameraDevice.front,
        requestFullMetadata: false,
      );
      if (file == null) return;
      await repository.updatePhoto(await file.readAsBytes());
      _showMessage('Foto profil berhasil diperbarui.');
    } on PlatformException catch (e) {
      _showMessage(
        e.code.contains('access_denied')
            ? 'Izin kamera atau galeri ditolak. Aktifkan di pengaturan HP.'
            : 'Gagal membuka kamera atau galeri: ${e.message ?? e.code}',
        isError: true,
      );
    } catch (e) {
      _showMessage('Gagal memperbarui foto profil: $e', isError: true);
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  void _showMessage(String text, {bool isError = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(text),
        backgroundColor:
            isError ? DigiTheme.discountRed : const Color(0xFF067647),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final photo = widget.photo;
    final initial = Center(
      child: Text(
        widget.initial,
        style: const TextStyle(
          fontSize: 24,
          fontWeight: FontWeight.w800,
          color: DigiTheme.accent,
        ),
      ),
    );

    return Tooltip(
      message: 'Ganti foto profil',
      child: Semantics(
        button: true,
        child: GestureDetector(
          onTap: _isSaving ? null : _changePhoto,
          child: SizedBox.square(
            dimension: _size,
            child: Stack(
              fit: StackFit.expand,
              children: [
                ClipOval(
                  child: ColoredBox(
                    color: DigiTheme.accent.withValues(alpha: 0.12),
                    child: photo == null
                        ? initial
                        : Image.memory(
                            photo,
                            fit: BoxFit.cover,
                            gaplessPlayback: true,
                            errorBuilder: (_, _, _) => initial,
                          ),
                  ),
                ),
                if (_isSaving)
                  const ClipOval(
                    child: ColoredBox(
                      color: Colors.black45,
                      child: Center(
                        child: SizedBox.square(
                          dimension: 22,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ),
                  )
                else
                  Align(
                    alignment: Alignment.bottomRight,
                    child: Container(
                      padding: const EdgeInsets.all(4),
                      decoration: BoxDecoration(
                        color: DigiTheme.accent,
                        shape: BoxShape.circle,
                        border: Border.all(color: DigiTheme.surface, width: 2),
                      ),
                      child: const Icon(
                        Icons.photo_camera_rounded,
                        size: 12,
                        color: Colors.white,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

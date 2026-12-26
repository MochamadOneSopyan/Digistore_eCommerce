import 'dart:convert';
import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:digistore/features/profile/data/profile_repository.dart';
import 'package:digistore/features/profile/presentation/widgets/profile_photo_editor.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

class _FakeUser extends Fake implements User {
  @override
  String get uid => 'u1';
}

class _FakeAuth extends Fake implements FirebaseAuth {
  @override
  User? get currentUser => _FakeUser();
}

class _FakePicker extends Fake implements ImagePicker {
  final Uint8List? result;
  _FakePicker(this.result);

  @override
  bool supportsImageSource(ImageSource source) => true;

  @override
  Future<XFile?> pickImage({
    required ImageSource source,
    double? maxWidth,
    double? maxHeight,
    int? imageQuality,
    CameraDevice preferredCameraDevice = CameraDevice.rear,
    bool requestFullMetadata = true,
  }) async => result == null ? null : XFile.fromData(result!);
}

final _png = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==',
);

void main() {
  late FakeFirebaseFirestore db;

  setUp(() async {
    db = FakeFirebaseFirestore();
    await db.doc('users/u1').set({'name': 'Budi'});
  });

  Future<Map<String, dynamic>> profile() async =>
      (await db.doc('users/u1').get()).data()!;

  Future<void> pump(WidgetTester tester, {Uint8List? picked}) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          imagePickerProvider.overrideWithValue(_FakePicker(picked)),
          profileRepositoryProvider.overrideWithValue(
            ProfileRepository(auth: _FakeAuth(), firestore: db),
          ),
        ],
        child: MaterialApp(
          home: Scaffold(
            body: Center(
              child: StreamBuilder(
                stream: db.doc('users/u1').snapshots(),
                builder: (_, snap) => ProfilePhotoEditor(
                  photo: (snap.data?.data()?['photo'] as Blob?)?.bytes,
                  initial: 'B',
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> choose(WidgetTester tester, String option) async {
    await tester.tap(find.byType(ProfilePhotoEditor));
    await tester.pumpAndSettle();
    await tester.tap(find.text(option));
    await tester.pumpAndSettle();
  }

  testWidgets('memilih foto lalu menghapusnya', (tester) async {
    await pump(tester, picked: _png);
    expect(find.text('B'), findsOneWidget);

    await choose(tester, 'Pilih dari Galeri');
    expect(find.text('Foto profil berhasil diperbarui.'), findsOneWidget);
    expect(((await profile())['photo'] as Blob).bytes, _png);
    expect((await profile())['name'], 'Budi');
    expect(find.byType(Image), findsOneWidget);

    await choose(tester, 'Hapus Foto');
    expect((await profile()).containsKey('photo'), isFalse);
    expect(find.text('B'), findsOneWidget);
  });

  testWidgets('batal memilih foto tidak mengubah profil', (tester) async {
    await pump(tester);
    await choose(tester, 'Ambil dari Kamera');
    expect((await profile()).containsKey('photo'), isFalse);
    expect(find.byType(SnackBar), findsNothing);
    expect(find.byType(CircularProgressIndicator), findsNothing);
  });

  testWidgets('foto terlalu besar ditolak', (tester) async {
    await pump(tester, picked: Uint8List(ProfileRepository.maxPhotoBytes + 1));
    await choose(tester, 'Pilih dari Galeri');
    expect(find.textContaining('terlalu besar'), findsOneWidget);
    expect((await profile()).containsKey('photo'), isFalse);
  });
}

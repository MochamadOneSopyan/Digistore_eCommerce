import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:digistore/features/auth/data/auth_repository.dart';
import 'package:digistore/features/profile/domain/address_model.dart';

final profileRepositoryProvider = Provider<ProfileRepository>((ref) {
  return ProfileRepository(
    auth: FirebaseAuth.instance,
    firestore: FirebaseFirestore.instance,
  );
});

final userProfileProvider = StreamProvider.autoDispose<Map<String, dynamic>?>((ref) {
  ref.watch(currentUidProvider);
  return ref.watch(profileRepositoryProvider).watchUserProfile();
});

final userAddressesProvider = StreamProvider.autoDispose<List<AddressModel>>((ref) {
  ref.watch(currentUidProvider);
  return ref.watch(profileRepositoryProvider).watchAddresses();
});

class ProfileRepository {
  final FirebaseAuth auth;
  final FirebaseFirestore firestore;

  ProfileRepository({
    required this.auth,
    required this.firestore,
  });

  String? get _uid => auth.currentUser?.uid;

  Stream<Map<String, dynamic>?> watchUserProfile() {
    final uid = _uid;
    if (uid == null) return Stream.value(null);
    return firestore.collection('users').doc(uid).snapshots().map((doc) => doc.data());
  }

  Stream<List<AddressModel>> watchAddresses() {
    final uid = _uid;
    if (uid == null) return Stream.value([]);
    return firestore
        .collection('users')
        .doc(uid)
        .collection('addresses')
        .snapshots()
        .map((snapshot) {
      final list = snapshot.docs
          .map((doc) => AddressModel.fromMap(doc.data(), doc.id))
          .toList();
      list.sort((a, b) {
        if (a.isDefault == b.isDefault) return a.label.compareTo(b.label);
        return a.isDefault ? -1 : 1;
      });
      return list;
    });
  }

  Future<void> updateProfile({
    required String name,
    required String phone,
  }) async {
    final user = auth.currentUser;
    if (user == null) throw 'Pengguna belum masuk.';

    final trimmedName = name.trim();
    final trimmedPhone = phone.trim();

    await user.updateDisplayName(trimmedName);
    await firestore.collection('users').doc(user.uid).set(
      {
        'name': trimmedName,
        'phone': trimmedPhone,
      },
      SetOptions(merge: true),
    );
  }

  /// Batas ukuran foto; harus sama dengan aturan `photo` di firestore.rules.
  static const int maxPhotoBytes = 500000;

  Future<void> updatePhoto(Uint8List bytes) async {
    final uid = _uid;
    if (uid == null) throw 'Pengguna belum masuk.';
    if (bytes.isEmpty) throw 'File foto kosong.';
    if (bytes.length > maxPhotoBytes) {
      throw 'Ukuran foto terlalu besar. Pilih foto lain.';
    }

    await firestore
        .collection('users')
        .doc(uid)
        .set({'photo': Blob(bytes)}, SetOptions(merge: true));
  }

  Future<void> removePhoto() async {
    final uid = _uid;
    if (uid == null) throw 'Pengguna belum masuk.';

    await firestore
        .collection('users')
        .doc(uid)
        .update({'photo': FieldValue.delete()});
  }

  Future<void> saveAddress(AddressModel address) async {
    final uid = _uid;
    if (uid == null) throw 'Pengguna belum masuk.';

    final addressesRef =
        firestore.collection('users').doc(uid).collection('addresses');
    final existing = await addressesRef.get();
    final shouldBeDefault = address.isDefault || existing.docs.isEmpty;

    final batch = firestore.batch();

    if (shouldBeDefault) {
      for (final doc in existing.docs) {
        if (doc.id != address.id && (doc.data()['isDefault'] as bool? ?? false)) {
          batch.update(doc.reference, {'isDefault': false});
        }
      }
      batch.set(
        firestore.collection('users').doc(uid),
        {
          'address': address.fullAddress,
          if (address.latitude != null) 'latitude': address.latitude,
          if (address.longitude != null) 'longitude': address.longitude,
        },
        SetOptions(merge: true),
      );
    }

    final targetRef = address.id.isEmpty
        ? addressesRef.doc()
        : addressesRef.doc(address.id);
    batch.set(targetRef, address.copyWith(isDefault: shouldBeDefault).toMap());

    await batch.commit();
  }

  Future<void> setDefaultAddress(AddressModel address) async {
    await saveAddress(address.copyWith(isDefault: true));
  }

  Future<void> deleteAddress(String addressId) async {
    final uid = _uid;
    if (uid == null) throw 'Pengguna belum masuk.';

    await firestore
        .collection('users')
        .doc(uid)
        .collection('addresses')
        .doc(addressId)
        .delete();
  }
}

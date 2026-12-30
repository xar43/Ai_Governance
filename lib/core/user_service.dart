import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class AppUser {
  final String id;
  final String name;
  final String handle;
  final String avatarUrl;
  final String role; // 'Citizen' or 'Officer'
  final int civicScore;
  final String? assignedDepartment;
  final String? bio;
  final String? phone;
  final String? email;

  AppUser({
    required this.id,
    required this.name,
    required this.handle,
    required this.avatarUrl,
    required this.role,
    this.civicScore = 0,
    this.assignedDepartment,
    this.bio,
    this.phone,
    this.email,
  });

  factory AppUser.fromMap(Map<String, dynamic> data, String id) {
    return AppUser(
      id: id,
      name: data['name'] ?? 'User',
      handle: data['handle'] ?? '@user',
      avatarUrl: data['avatarUrl'] ?? 'https://via.placeholder.com/150',
      role: data['role'] ?? 'Citizen', // Default role is Citizen
      civicScore: data['civicScore'] ?? 0,
      assignedDepartment: data['assignedDepartment'],
      bio: data['bio'],
      phone: data['phone'],
      email: data['email'],
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'name': name,
      'handle': handle,
      'avatarUrl': avatarUrl,
      'role': role,
      'civicScore': civicScore,
      'assignedDepartment': assignedDepartment,
      if (bio != null) 'bio': bio,
      if (phone != null) 'phone': phone,
      if (email != null) 'email': email,
      'updatedAt': FieldValue.serverTimestamp(),
    };
  }
}

class UserService {
  final FirebaseFirestore _db = FirebaseFirestore.instance;

  // Stream to listen to current user's profile changes
  Stream<AppUser?> getUserStream(String uid) {
    return _db.collection('users').doc(uid).snapshots().map((snapshot) {
      if (snapshot.exists && snapshot.data() != null) {
        return AppUser.fromMap(snapshot.data()!, snapshot.id);
      }
      return null;
    });
  }

  // Get user profile exactly once
  Future<AppUser?> getUser(String uid) async {
    final doc = await _db.collection('users').doc(uid).get();
    if (doc.exists && doc.data() != null) {
      return AppUser.fromMap(doc.data()!, doc.id);
    }
    return null;
  }

  // Create or Update user profile
  Future<void> saveUser(AppUser user) async {
    await _db.collection('users').doc(user.id).set(
          user.toMap(),
          SetOptions(merge: true),
        );
  }

  // Check if user exists, if not, create a default 'Citizen' profile
  Future<void> checkAndCreateUserProfile(User firebaseUser) async {
    final doc = await _db.collection('users').doc(firebaseUser.uid).get();
    if (!doc.exists) {
      // Create new default profile
      final newUser = AppUser(
        id: firebaseUser.uid,
        name: firebaseUser.displayName ?? 'New Citizen',
        handle: '@citizen_${firebaseUser.uid.substring(0, 5)}',
        avatarUrl: firebaseUser.photoURL ?? 'https://via.placeholder.com/150',
        role: 'Citizen',
      );
      await saveUser(newUser);
    }
  }

  // Special function for testing to upgrade a user to an Officer
  Future<void> makeOfficer(String uid, String department) async {
    await _db.collection('users').doc(uid).update({
      'role': 'Officer',
      'assignedDepartment': department,
    });
  }
}

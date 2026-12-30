import 'dart:convert';
import 'dart:io';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart' as auth;
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/foundation.dart';
import '../utils/dummy_data.dart';

class IssueService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final auth.FirebaseAuth _auth = auth.FirebaseAuth.instance;
  final FirebaseStorage _storage = FirebaseStorage.instance;

  // Upload a single image file to Firebase Storage and return the download URL
  Future<String> uploadImageToStorage(File imageFile, String issueId, int index) async {
    final ref = _storage.ref().child('issues/$issueId/photo_$index.jpg');
    final uploadTask = await ref.putFile(
      imageFile,
      SettableMetadata(contentType: 'image/jpeg'),
    );
    return await uploadTask.ref.getDownloadURL();
  }

  // Create a new issue with optional image files
  Future<void> createIssue({
    required String title,
    required String description,
    required String location,
    required String category,
    required String priority,
    double? latitude,
    double? longitude,
    List<File> imageFiles = const [],
    void Function(String status)? onProgress,
  }) async {
    auth.User? user = _auth.currentUser;
    if (user == null) {
      try {
        final cred = await _auth.signInAnonymously();
        user = cred.user;
      } catch (e) {
        // Fallback for local testing
      }
    }

    final String uid =
        user?.uid ?? 'citizen_${DateTime.now().millisecondsSinceEpoch}';

    // Fetch user details safely from Firestore without blocking if doc doesn't exist
    Map<String, dynamic> userData = {};
    if (user != null) {
      try {
        final userDoc = await _firestore.collection('users').doc(uid).get();
        userData = userDoc.data() ?? {};
      } catch (_) {}
    }

    final phone = user?.phoneNumber;
    final String name = userData['name'] ??
        user?.displayName ??
        (phone != null && phone.length >= 4
            ? 'User ${phone.substring(phone.length - 4)}'
            : 'Citizen');
    final String role = userData['role'] ?? 'User';
    final String handle = userData['email'] != null
        ? '@${userData['email'].toString().split('@')[0]}'
        : (user?.email != null
            ? '@${user!.email!.split('@')[0]}'
            : '@citizen_${uid.length >= 4 ? uid.substring(0, 4) : 'user'}');

    // Default coordinates near Connaught Place / Delhi if none provided
    final double lat = latitude ?? 28.6139;
    final double lng = longitude ?? 77.2090;
    final now = DateTime.now();

    // Step 1: Create the Firestore document first to get an ID
    onProgress?.call('Saving issue details...');
    final docRef = await _firestore.collection('issues').add({
      'title': title,
      'description': description,
      'location': location,
      'category': category,
      'priority': priority,
      'imageUrls': <String>[],
      'status': 'pending',
      'upvotes': 0,
      'upvotedBy': <String>[],
      'commentsCount': 0,
      'shares': 0,
      'createdAt': FieldValue.serverTimestamp(),
      'timestamp': now.millisecondsSinceEpoch,
      'reporterId': uid,
      'reporterName': name,
      'reporterHandle': handle,
      'reporterRole': role,
      'reporterAvatar': (user?.photoURL != null && user!.photoURL!.isNotEmpty)
          ? user.photoURL!
          : 'https://i.pravatar.cc/150?u=$uid',
      'latitude': lat,
      'longitude': lng,
      'geopoint': GeoPoint(lat, lng),
    });

    // Step 2: Upload images if any (try Firebase Storage, fallback to base64 data URI)
    if (imageFiles.isNotEmpty) {
      onProgress?.call('Uploading ${imageFiles.length} photo(s)...');
      final imageUrls = <String>[];
      for (int i = 0; i < imageFiles.length; i++) {
        try {
          final url = await uploadImageToStorage(imageFiles[i], docRef.id, i);
          imageUrls.add(url);
        } catch (storageError) {
          debugPrint('Firebase Storage upload failed: $storageError. Using base64 data URI fallback.');
          try {
            final bytes = await imageFiles[i].readAsBytes();
            final base64Str = base64Encode(bytes);
            imageUrls.add('data:image/jpeg;base64,$base64Str');
          } catch (e) {
            debugPrint('Base64 encoding fallback error: $e');
          }
        }
      }

      // Step 3: Update the document with the uploaded image URLs if any
      if (imageUrls.isNotEmpty) {
        onProgress?.call('Finalizing...');
        try {
          await docRef.update({'imageUrls': imageUrls});
        } catch (e) {
          debugPrint('Failed to update imageUrls in doc: $e');
        }
      }
    }
  }

  // Get real-time stream of issues
  Stream<List<Issue>> getIssuesStream() {
    return _firestore.collection('issues').snapshots().map((snapshot) {
      final list = snapshot.docs.where((doc) {
        final data = doc.data();
        if (data['isDeleted'] == true ||
            data['status'] == 'deleted' ||
            data['status'] == 'removed') {
          return false;
        }
        return true;
      }).map((doc) {
        final data = doc.data();

        // Convert Timestamp to DateTime safely
        DateTime createdAt = DateTime.now();
        final rawCreatedAt = data['createdAt'];
        if (rawCreatedAt is Timestamp) {
          createdAt = rawCreatedAt.toDate();
        } else if (rawCreatedAt is String) {
          createdAt = DateTime.tryParse(rawCreatedAt) ?? DateTime.now();
        } else if (rawCreatedAt is int) {
          createdAt = DateTime.fromMillisecondsSinceEpoch(rawCreatedAt);
        } else if (data['timestamp'] is int) {
          createdAt = DateTime.fromMillisecondsSinceEpoch(data['timestamp']);
        }

        // Create embedded User object for the UI model
        final reporter = User(
          id: data['reporterId'] ?? '',
          name: data['reporterName'] ?? 'Unknown',
          handle: data['reporterHandle'] ?? '@unknown',
          avatarUrl: data['reporterAvatar'] ?? 'https://i.pravatar.cc/150',
          type: data['reporterRole'] ?? 'User',
        );

        double? parseDouble(dynamic value) {
          if (value == null) return null;
          if (value is num) return value.toDouble();
          if (value is String) return double.tryParse(value);
          return null;
        }

        double? lat;
        double? lng;

        if (data['geopoint'] != null && data['geopoint'] is GeoPoint) {
          final gp = data['geopoint'] as GeoPoint;
          lat = gp.latitude;
          lng = gp.longitude;
        } else if (data['location_coords'] != null && data['location_coords'] is GeoPoint) {
          final gp = data['location_coords'] as GeoPoint;
          lat = gp.latitude;
          lng = gp.longitude;
        } else {
          lat = parseDouble(data['latitude'] ?? data['lat']);
          lng = parseDouble(data['longitude'] ?? data['lng'] ?? data['long']);
        }

        int shares = 0;
        if (data['shares'] is int) {
          shares = data['shares'];
        } else if (data['shares'] is num) {
          shares = (data['shares'] as num).toInt();
        }

        final cat = data['category'] ?? 'General';
        final status = data['status'] ?? 'pending';
        final dept = data['department'] ?? resolveDepartment(cat);
        final officer = data['assignedOfficer'] ??
            (status.toLowerCase() == 'pending'
                ? 'Pending Allocation'
                : 'Zonal Inspector');

        return Issue(
          id: doc.id,
          title: data['title'] ?? '',
          description: data['description'] ?? '',
          location: data['location'] ?? '',
          imageUrls: List<String>.from(data['imageUrls'] ?? []),
          category: cat,
          status: status,
          upvotes: data['upvotes'] ?? 0,
          upvotedBy: List<String>.from(data['upvotedBy'] ?? []),
          commentsCount: data['commentsCount'] ?? 0,
          shares: shares,
          reporter: reporter,
          createdAt: createdAt,
          priority: data['priority'] ?? 'normal',
          latitude: lat,
          longitude: lng,
          department: dept,
          assignedOfficer: officer,
        );
      }).toList();
      list.sort((a, b) => b.createdAt.compareTo(a.createdAt));
      return list;
    });
  }

  // Smart civic department resolver based on category keywords
  static String resolveDepartment(String category) {
    final cat = category.toLowerCase();
    if (cat.contains('water') ||
        cat.contains('jal') ||
        cat.contains('leak') ||
        cat.contains('pipe') ||
        cat.contains('drain')) {
      return 'Delhi Jal Board (DJB)';
    }
    if (cat.contains('electric') ||
        cat.contains('light') ||
        cat.contains('power') ||
        cat.contains('wire') ||
        cat.contains('transformer')) {
      return 'Electricity & Discom Dept';
    }
    if (cat.contains('garbage') ||
        cat.contains('waste') ||
        cat.contains('clean') ||
        cat.contains('sanitat') ||
        cat.contains('sewer')) {
      return 'MCD Sanitation Dept';
    }
    if (cat.contains('road') ||
        cat.contains('pothole') ||
        cat.contains('traffic') ||
        cat.contains('bridge') ||
        cat.contains('footpath')) {
      return 'PWD Infrastructure';
    }
    if (cat.contains('health') ||
        cat.contains('hospit') ||
        cat.contains('medic')) {
      return 'Public Health Dept';
    }
    if (cat.contains('park') ||
        cat.contains('tree') ||
        cat.contains('garden')) {
      return 'Horticulture & Parks';
    }
    return 'Municipal Civic Authority';
  }

  // Update issue status (For Officers)
  Future<void> updateIssueStatus(String issueId, String newStatus) async {
    await _firestore.collection('issues').doc(issueId).update({
      'status': newStatus,
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  // Delete an issue from Firestore and its photos from Firebase Storage
  Future<void> deleteIssue(String issueId, {List<String> imageUrls = const []}) async {
    // 1. Remove from in-memory dummy list if present
    DummyData.trendingIssues.removeWhere((item) => item.id == issueId);

    // 2. Ensure auth session for Firestore operations
    auth.User? user = _auth.currentUser;
    if (user == null) {
      try {
        final cred = await _auth.signInAnonymously();
        user = cred.user;
      } catch (e) {
        debugPrint('Anonymous signin for delete: $e');
      }
    }

    final docRef = _firestore.collection('issues').doc(issueId);

    // 3. Delete images from Firebase Storage safely (only if valid Firebase Storage URL)
    final imagesToDelete = List<String>.from(imageUrls);
    for (final url in imagesToDelete) {
      if (url.isEmpty || !url.contains('firebasestorage.googleapis.com')) {
        continue;
      }
      try {
        final ref = _storage.refFromURL(url);
        await ref.delete();
      } catch (e) {
        debugPrint('Safe image deletion catch: $e');
      }
    }

    // 4. Delete document from Firestore: First try hard-delete, then fallback to soft-delete
    try {
      await docRef.delete();
      debugPrint('Issue $issueId permanently deleted from Firestore');
    } catch (e) {
      debugPrint('Hard delete error ($e), applying soft-delete fallback');
      try {
        await docRef.set({
          'isDeleted': true,
          'status': 'deleted',
          'deletedAt': FieldValue.serverTimestamp(),
        }, SetOptions(merge: true));
        debugPrint('Issue $issueId soft-deleted successfully');
      } catch (err2) {
        debugPrint('Soft delete failed: $err2');
        rethrow;
      }
    }
  }

  // Increment share count on an issue
  Future<void> incrementShare(String issueId) async {
    try {
      await _firestore.collection('issues').doc(issueId).set({
        'shares': FieldValue.increment(1),
      }, SetOptions(merge: true));
    } catch (e) {
      debugPrint('Share increment error: $e');
    }
  }

  // Toggle upvote on an issue in Firestore atomically using a transaction
  Future<void> toggleUpvote(String issueId) async {
    auth.User? user = _auth.currentUser;
    if (user == null) {
      try {
        final cred = await _auth.signInAnonymously();
        user = cred.user;
      } catch (e) {
        debugPrint('Anonymous signin for upvote error: $e');
      }
    }
    final uid = user?.uid ?? 'guest_user';

    final docRef = _firestore.collection('issues').doc(issueId);

    await _firestore.runTransaction((transaction) async {
      final doc = await transaction.get(docRef);
      if (!doc.exists) return;

      final data = doc.data() ?? {};
      final List<dynamic> upvotedBy =
          List<dynamic>.from(data['upvotedBy'] ?? []);
      final bool hasUpvoted = upvotedBy.contains(uid);

      if (hasUpvoted) {
        upvotedBy.remove(uid);
      } else {
        upvotedBy.add(uid);
      }

      transaction.update(docRef, {
        'upvotes': upvotedBy.length,
        'upvotedBy': upvotedBy,
      });
    });
  }

  // Get live comments stream for an issue (listens to issue doc directly to bypass subcollection permission errors)
  Stream<List<IssueComment>> getCommentsStream(String issueId) {
    return _firestore
        .collection('issues')
        .doc(issueId)
        .snapshots()
        .asyncMap((docSnapshot) async {
      final List<IssueComment> commentsList = [];
      final data = docSnapshot.data() ?? {};

      // 1. Read comments embedded in the issue document (100% permitted by issue rules)
      final List<dynamic> embedded = data['comments'] ?? [];
      for (final item in embedded) {
        if (item is Map) {
          DateTime createdAt = DateTime.now();
          if (item['timestamp'] != null) {
            createdAt = DateTime.fromMillisecondsSinceEpoch(item['timestamp']);
          } else if (item['createdAt'] != null) {
            createdAt =
                DateTime.tryParse(item['createdAt'].toString()) ?? DateTime.now();
          }

          commentsList.add(
            IssueComment(
              id: item['id']?.toString() ?? '',
              userId: item['userId']?.toString() ?? '',
              userName: item['userName']?.toString() ?? 'Citizen',
              userAvatar:
                  item['userAvatar']?.toString() ?? 'https://i.pravatar.cc/150',
              text: item['text']?.toString() ?? '',
              createdAt: createdAt,
            ),
          );
        }
      }

      // 2. Also merge subcollection comments if subcollection rule is active
      try {
        final subSnapshot = await _firestore
            .collection('issues')
            .doc(issueId)
            .collection('comments')
            .get();

        for (final doc in subSnapshot.docs) {
          final cData = doc.data();
          final text = cData['text']?.toString() ?? '';
          final userId = cData['userId']?.toString() ?? '';

          final alreadyExists = commentsList.any(
            (c) => c.id == doc.id || (c.text == text && c.userId == userId),
          );

          if (!alreadyExists) {
            DateTime createdAt = DateTime.now();
            if (cData['createdAt'] != null && cData['createdAt'] is Timestamp) {
              createdAt = (cData['createdAt'] as Timestamp).toDate();
            } else if (cData['timestamp'] != null) {
              createdAt =
                  DateTime.fromMillisecondsSinceEpoch(cData['timestamp']);
            }

            commentsList.add(
              IssueComment(
                id: doc.id,
                userId: userId,
                userName: cData['userName']?.toString() ?? 'Citizen',
                userAvatar: cData['userAvatar']?.toString() ??
                    'https://i.pravatar.cc/150',
                text: text,
                createdAt: createdAt,
              ),
            );
          }
        }
      } catch (_) {
        // If subcollection permissions are not yet configured in Firebase console,
        // embedded comments will seamlessly work without throwing permission-denied!
      }

      commentsList.sort((a, b) => a.createdAt.compareTo(b.createdAt));
      return commentsList;
    });
  }

  // Add a comment to an issue
  Future<void> addComment(String issueId, String text) async {
    auth.User? user = _auth.currentUser;
    String uid = user?.uid ?? 'guest';

    String name = 'Citizen';
    String avatar = 'https://i.pravatar.cc/150?u=$uid';

    if (user != null) {
      try {
        final userDoc =
            await _firestore.collection('users').doc(user.uid).get();
        final userData = userDoc.data() ?? {};
        name = userData['name'] ??
            user.displayName ??
            (user.phoneNumber != null && user.phoneNumber!.length >= 4
                ? 'User ${user.phoneNumber!.substring(user.phoneNumber!.length - 4)}'
                : 'Citizen');
        if (userData['avatarUrl'] != null &&
            userData['avatarUrl'].toString().isNotEmpty) {
          avatar = userData['avatarUrl'];
        } else if (user.photoURL != null && user.photoURL!.isNotEmpty) {
          avatar = user.photoURL!;
        }
      } catch (_) {}
    } else {
      try {
        final cred = await _auth.signInAnonymously();
        if (cred.user != null) {
          user = cred.user;
          uid = user!.uid;
          avatar = 'https://i.pravatar.cc/150?u=$uid';
        }
      } catch (_) {}
    }

    final now = DateTime.now();
    final commentId = 'c_${now.millisecondsSinceEpoch}';

    final commentMap = {
      'id': commentId,
      'userId': uid,
      'userName': name,
      'userAvatar': avatar,
      'text': text.trim(),
      'timestamp': now.millisecondsSinceEpoch,
      'createdAt': now.toIso8601String(),
    };

    // 1. Try writing to subcollection (if subcollection rules are configured)
    try {
      await _firestore
          .collection('issues')
          .doc(issueId)
          .collection('comments')
          .doc(commentId)
          .set({
        ...commentMap,
        'createdAt': FieldValue.serverTimestamp(),
      });
    } catch (_) {
      // Subcollection rule might not be cascaded in Firebase console; embedded update below will handle it
    }

    // 2. Always update the issue document directly (uses existing issue rules that allow writes)
    await _firestore.collection('issues').doc(issueId).set({
      'comments': FieldValue.arrayUnion([commentMap]),
      'commentsCount': FieldValue.increment(1),
    }, SetOptions(merge: true));
  }
}

class IssueComment {
  final String id;
  final String userId;
  final String userName;
  final String userAvatar;
  final String text;
  final DateTime createdAt;

  IssueComment({
    required this.id,
    required this.userId,
    required this.userName,
    required this.userAvatar,
    required this.text,
    required this.createdAt,
  });
}


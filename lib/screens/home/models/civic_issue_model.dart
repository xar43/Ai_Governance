import '../../../utils/dummy_data.dart';

/// Presentation-level model for issues rendered in the civic feed.
class CivicIssueModel {
  final Issue rawIssue;
  final String id;
  final String reporterId;
  final String username;
  final String handle;
  final String avatarUrl;
  final String timestamp;
  final String title;
  final String description;
  final String category;
  final String status;
  final String priority;
  final int likes;
  final bool isLikedByMe;
  final int comments;
  final int shares;
  final String? imageUrl;
  final List<String> imageUrls;
  final String? assignedOfficer;
  final String? department;
  final double? latitude;
  final double? longitude;

  CivicIssueModel({
    required this.rawIssue,
    required this.id,
    required this.reporterId,
    required this.username,
    required this.handle,
    required this.avatarUrl,
    required this.timestamp,
    required this.title,
    required this.description,
    required this.category,
    required this.status,
    required this.priority,
    required this.likes,
    this.isLikedByMe = false,
    required this.comments,
    required this.shares,
    this.imageUrl,
    this.imageUrls = const [],
    this.assignedOfficer,
    this.department,
    this.latitude,
    this.longitude,
  });
}

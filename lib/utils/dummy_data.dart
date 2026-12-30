// ==========================================
// 1. USER MODEL (With 'type' field)
// ==========================================
class User {
  final String id, name, handle, avatarUrl, type;
  // Nayi Fields
  final int followers, following, casesSolved;
  final String? avgSolvingTime; // Only for contributors
  final List<User>? cod; // Connection of Department (Seniors/Juniors)
  User({
    required this.id,
    required this.name,
    required this.handle,
    required this.avatarUrl,
    required this.type,
    this.followers = 0,
    this.following = 0,
    this.casesSolved = 0,
    this.avgSolvingTime,
    this.cod,
  });
}

// ==========================================
// 2. ISSUE MODEL
// ==========================================
class Issue {
  final String id;
  final String title;
  final String description;
  final String location;
  final List<String> imageUrls;
  final String category;
  final String status;
  final int upvotes;
  final List<String> upvotedBy;
  final int commentsCount;
  final User reporter;
  final DateTime createdAt;
  final String priority;
  final int shares;
  final double? latitude;
  final double? longitude;
  final String? assignedOfficer;
  final String? department;

  Issue({
    required this.id,
    required this.title,
    required this.description,
    required this.location,
    required this.imageUrls,
    required this.category,
    required this.status,
    required this.upvotes,
    this.upvotedBy = const [],
    required this.commentsCount,
    this.shares = 0,
    required this.reporter,
    required this.createdAt,
    this.priority = 'normal',
    this.latitude,
    this.longitude,
    this.assignedOfficer,
    this.department,
  });
}

// ==========================================
// 3. DEPARTMENT MODEL
// ==========================================
class Department {
  final String id;
  final String name;
  final String description;
  final String head;
  final String contact;
  final String email;
  final String icon;

  Department({
    required this.id,
    required this.name,
    required this.description,
    required this.head,
    required this.contact,
    required this.email,
    required this.icon,
  });
}

// ==========================================
// 4. MAIN DUMMY DATA CLASS
// ==========================================
class DummyData {
  // Current logged in user
  static final User currentUser = User(
    id: 'u1',
    name: 'Alex Johnson',
    handle: '@alexj_civic',
    avatarUrl: 'https://i.pravatar.cc/150?u=u1',
    type: 'social contributor',
  );

  // List of issues for the community feed
  static final List<Issue> trendingIssues = [
    Issue(
      id: 'i1',
      title: 'Massive Pothole on 5th Ave',
      description:
          'This has been here for weeks and is causing major traffic delays and damaging cars.',
      location: '5th Avenue & 42nd St',
      imageUrls: [
        'https://images.unsplash.com/photo-1515162816999-a0c47dc192f7?q=80&w=800',
        'https://images.unsplash.com/photo-1621451537084-482c73073e0f?q=80&w=800',
      ],
      category: 'Infrastructure',
      status: 'pending',
      upvotes: 1245,
      commentsCount: 89,
      reporter: currentUser,
      createdAt: DateTime.now().subtract(const Duration(hours: 4)),
    ),
    Issue(
      id: 'i2',
      title: 'Broken Streetlights in Park',
      description:
          'The entire block around the public park is completely dark at night, causing safety concerns.',
      location: 'Centennial Park South',
      imageUrls: [
        'https://images.unsplash.com/photo-1490100667990-4fced8021649?q=80&w=800',
      ],
      category: 'Safety',
      status: 'in_progress',
      upvotes: 892,
      commentsCount: 45,
      reporter: User(
        id: 'u2',
        name: 'Sarah Connor',
        handle: '@sconnor',
        avatarUrl: 'https://i.pravatar.cc/150?u=u2',
        type: 'goverment employee', // Category: GOVT
      ),
      createdAt: DateTime.now().subtract(const Duration(days: 1)),
    ),
    Issue(
      id: 'i3',
      title: 'Illegal Dumping / Trash Pile up',
      description:
          'Contractors are dumping construction waste in the empty lot next to the community center.',
      location: 'Westside Community Center',
      imageUrls: [
        'https://images.unsplash.com/photo-1530587191325-3db32d826c18?q=80&w=800', // New Working Link
      ],
      category: 'Sanitation',
      status: 'resolved',
      upvotes: 2100,
      commentsCount: 156,
      reporter: User(
        id: 'u3',
        name: 'John Doe',
        handle: '@johndoe',
        avatarUrl: 'https://i.pravatar.cc/150?u=u3',
        type: 'politician', // Category: POLITICIAN
      ),
      createdAt: DateTime.now().subtract(const Duration(days: 3)),
    ),
    Issue(
      id: 'i4',
      title: 'Water Leakage in Pipeline',
      description:
          'Main water line is leaking since morning, wasting gallons of clean water.',
      location: 'Sector 12, Rohini',
      imageUrls: [
        'https://images.unsplash.com/photo-1542013936693-884638332954?q=80&w=800',
      ],
      category: 'Water Supply',
      status: 'pending',
      upvotes: 450,
      commentsCount: 12,
      reporter: User(
        id: 'u4',
        name: 'Rahul Verma',
        handle: '@rahulv',
        avatarUrl: 'https://i.pravatar.cc/150?u=u4',
        type: 'normal people', // Category: CITIZEN
      ),
      createdAt: DateTime.now().subtract(const Duration(hours: 12)),
    ),
  ];

  // List of Government Departments
  static final List<Department> departments = [
    Department(
      id: 'd1',
      name: 'Public Works Department (PWD)',
      description:
          'Responsible for construction and maintenance of roads, bridges, and public buildings.',
      head: 'Shri Amitabh Kant',
      contact: '+91 11 2345 6789',
      email: 'contact@pwd.gov.in',
      icon: 'building',
    ),
    Department(
      id: 'd2',
      name: 'Delhi Jal Board (DJB)',
      description:
          'Primary agency for water supply and waste water management in Delhi.',
      head: 'Smt. Kavita Singh',
      contact: '+91 11 2367 8910',
      email: 'support@djb.gov.in',
      icon: 'droplets',
    ),
    Department(
      id: 'd3',
      name: 'Municipal Corporation (MCD)',
      description:
          'Handles local administration, sanitation, and urban planning.',
      head: 'Shri R. K. Mathur',
      contact: '+91 11 2398 1234',
      email: 'info@mcd.gov.in',
      icon: 'landmark',
    ),
  ];
}

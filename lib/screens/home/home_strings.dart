/// Centralized user-facing strings for the Home screen module.
/// Prepared for internationalization (i18n) and future Hindi localization.
class HomeStrings {
  HomeStrings._();

  // Header & Navigation
  static const String helloCitizen = 'Hello, Citizen 👋';
  static const String raiseYourVoice = 'Raise your voice';
  static const String searchHint = 'Search issues near you...';
  static const String searchMapHint = 'Search issues on map...';
  static const String backToFeed = 'Back to Issue Feed';
  static const String slideDownToExpand = 'Slide down to expand';
  static const String profileTooltip = 'Open user profile';

  // AI Assistant Bottom Sheet (XARN)
  static const String aiAssist = 'XARN';
  static const String aiAssistantTitle = 'XARN';
  static const String aiAssistantSubtitle =
      'eXplainable AI for Resolution & Navigation';
  static const String aiAssistantGreeting = 'Hello, I am XARN 👋';
  static const String aiAssistantDescription =
      "Describe any civic problem or attach photos. I'll analyze risks, identify affected citizens, and formulate actionable official reports.";
  static const String aiInputHint = 'Describe a civic issue to XARN...';
  static const String launchXarn = 'Open XARN';
  static const String attachPhotoTooltip = 'Attach photo';
  static const String voiceInputTooltip = 'Voice input';

  // Filter Categories
  static const String categoryAll = 'All';
  static const String categoryPending = 'Pending';
  static const String categorySolved = 'Solved';
  static const String categoryHighAlert = 'High Alert';
  static const String categoryMyReports = 'My Reports';

  // Feed & States
  static const String errorTitle = 'Unable to load issues';
  static const String errorSubtitle =
      'Please check your network connection and try again.';
  static const String tryAgain = 'Try Again';
  static const String noIssuesFound = 'No issues found';
  static const String noIssuesSubtitle =
      'Be the first to report a civic issue in your area.';

  // Issue Card Actions
  static const String deleteReport = 'Delete Report';
  static const String deleteConfirmation =
      'Are you sure you want to permanently delete this report? This will remove the issue and its photos from the database.';
  static const String cancel = 'Cancel';
  static const String delete = 'Delete';
  static const String deletingReport = 'Deleting report...';
  static const String deleteSuccess = 'Report deleted successfully';
  static const String deleteFailed = 'Could not delete report. Please try again.';
  static const String share = 'Share';
  static const String reportIssue = 'Report Issue';
  static const String reportSubmitted = 'Report submitted for review';
  static const String assignedTo = 'Assigned to:';
}

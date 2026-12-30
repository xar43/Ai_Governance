// ignore_for_file: non_constant_identifier_names
// LucideIcons shim — maps Lucide icon names to Material Icons equivalents.
// This replaces the `lucide_icons` pub package which is incompatible with Dart 3.6+
// because `IconData` is now a `final` class.

import 'package:flutter/material.dart';

class LucideIcons {
  LucideIcons._();

  // Navigation & UI
  static const IconData home          = Icons.home_outlined;
  static const IconData menu          = Icons.menu;
  static const IconData search        = Icons.search;
  static const IconData filter        = Icons.filter_list;
  static const IconData settings      = Icons.settings_outlined;
  static const IconData chevronRight  = Icons.chevron_right;
  static const IconData chevronLeft   = Icons.chevron_left;
  static const IconData chevronUp     = Icons.keyboard_arrow_up;
  static const IconData chevronDown   = Icons.keyboard_arrow_down;
  static const IconData arrowUpDown   = Icons.swap_vert;
  static const IconData arrowLeft     = Icons.arrow_back;
  static const IconData arrowRight    = Icons.arrow_forward;
  static const IconData x             = Icons.close;
  static const IconData check         = Icons.check;
  static const IconData plus          = Icons.add;
  static const IconData minus         = Icons.remove;
  static const IconData moreVertical  = Icons.more_vert;
  static const IconData moreHorizontal= Icons.more_horiz;

  // User & Auth
  static const IconData user          = Icons.person_outlined;
  static const IconData users         = Icons.people_outline;
  static const IconData userCheck     = Icons.how_to_reg_outlined;
  static const IconData logOut        = Icons.logout;
  static const IconData logIn         = Icons.login;
  static const IconData lock          = Icons.lock_outline;
  static const IconData unlock        = Icons.lock_open_outlined;
  static const IconData mail          = Icons.mail_outline;
  static const IconData phone         = Icons.phone_outlined;

  // Communication
  static const IconData messageCircle = Icons.chat_bubble_outline;
  static const IconData messageSquare = Icons.comment_outlined;
  static const IconData bell          = Icons.notifications_outlined;
  static const IconData bellOff       = Icons.notifications_off_outlined;
  static const IconData share2        = Icons.share;
  static const IconData send          = Icons.send_outlined;
  static const IconData paperclip     = Icons.attach_file;
  static const IconData inbox         = Icons.inbox;

  // Location & Map
  static const IconData mapPin        = Icons.location_on_outlined;
  static const IconData map           = Icons.map_outlined;
  static const IconData locate        = Icons.my_location;
  static const IconData navigation    = Icons.navigation_outlined;
  static const IconData compass       = Icons.explore_outlined;

  // Content & Files
  static const IconData fileText      = Icons.description_outlined;
  static const IconData file          = Icons.insert_drive_file_outlined;
  static const IconData folder        = Icons.folder_outlined;
  static const IconData upload        = Icons.upload_outlined;
  static const IconData download      = Icons.download_outlined;
  static const IconData image         = Icons.image_outlined;
  static const IconData camera        = Icons.camera_alt_outlined;
  static const IconData trash         = Icons.delete_outline;
  static const IconData edit          = Icons.edit_outlined;
  static const IconData copy          = Icons.copy_outlined;
  static const IconData clipboard     = Icons.content_paste_outlined;

  // Status & Actions
  static const IconData thumbsUp      = Icons.thumb_up_outlined;
  static const IconData thumbsDown    = Icons.thumb_down_outlined;
  static const IconData heart         = Icons.favorite_outline;
  static const IconData star          = Icons.star_outline;
  static const IconData bookmark      = Icons.bookmark_outline;
  static const IconData flag          = Icons.flag_outlined;
  static const IconData tag           = Icons.label_outline;
  static const IconData calendar      = Icons.calendar_today_outlined;
  static const IconData clock         = Icons.access_time_outlined;
  static const IconData checkCircle   = Icons.check_circle_outline;
  static const IconData alertCircle   = Icons.error_outline;
  static const IconData alertTriangle = Icons.warning_amber_rounded;
  static const IconData alertOctagon  = Icons.report_problem_outlined;
  static const IconData info          = Icons.info_outline;
  static const IconData helpCircle    = Icons.help_outline;
  static const IconData xCircle       = Icons.cancel_outlined;
  static const IconData checkSquare   = Icons.fact_check_outlined;
  static const IconData zap           = Icons.bolt_outlined;
  static const IconData code          = Icons.code_outlined;
  static const IconData refreshCw     = Icons.refresh;

  // Security & Trust
  static const IconData shield        = Icons.shield_outlined;
  static const IconData shieldCheck   = Icons.verified_user_outlined;
  static const IconData shieldOff     = Icons.gpp_bad_outlined;
  static const IconData lock2         = Icons.lock_outline;
  static const IconData key           = Icons.key_outlined;
  static const IconData eye           = Icons.visibility_outlined;
  static const IconData eyeOff        = Icons.visibility_off_outlined;

  // Business & Government
  static const IconData building      = Icons.business_outlined;
  static const IconData building2     = Icons.domain_outlined;
  static const IconData landmark      = Icons.account_balance_outlined;
  static const IconData briefcase     = Icons.work_outline;
  static const IconData creditCard    = Icons.credit_card_outlined;
  static const IconData wallet        = Icons.account_balance_wallet_outlined;
  static const IconData receipt       = Icons.receipt_outlined;
  static const IconData barChart      = Icons.bar_chart;
  static const IconData pieChart      = Icons.pie_chart_outline;
  static const IconData trendingUp    = Icons.trending_up;
  static const IconData trendingDown  = Icons.trending_down;
  static const IconData truck         = Icons.local_shipping_outlined;

  // Layout
  static const IconData grid          = Icons.grid_view_outlined;
  static const IconData list          = Icons.list;
  static const IconData columns       = Icons.view_column_outlined;
  static const IconData rows          = Icons.view_stream_outlined;
  static const IconData layout        = Icons.dashboard_outlined;
  static const IconData sidebar       = Icons.view_sidebar_outlined;

  // Misc
  static const IconData bot           = Icons.smart_toy_outlined;
  static const IconData cpu           = Icons.memory_outlined;
  static const IconData sparkles      = Icons.auto_awesome;
  static const IconData qrCode        = Icons.qr_code_outlined;
  static const IconData link          = Icons.link;
  static const IconData externalLink  = Icons.open_in_new;
  static const IconData refresh       = Icons.refresh;
  static const IconData loader        = Icons.hourglass_empty;
  static const IconData sun           = Icons.wb_sunny_outlined;
  static const IconData droplet        = Icons.water_drop_outlined;
  static const IconData droplets       = Icons.water_drop_outlined;
  static const IconData moon          = Icons.nightlight_round;
  static const IconData zoomIn        = Icons.zoom_in;
  static const IconData zoomOut       = Icons.zoom_out;
  static const IconData maximize      = Icons.fullscreen;
  static const IconData minimize      = Icons.fullscreen_exit;
}

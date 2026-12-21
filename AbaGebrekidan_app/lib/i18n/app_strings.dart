enum AppLanguage {
  amharic('am', 'አማርኛ'),
  english('en', 'English');

  const AppLanguage(this.code, this.nativeLabel);
  final String code;
  final String nativeLabel;

  static AppLanguage fromCode(String? code) {
    if (code == 'en') return AppLanguage.english;
    return AppLanguage.amharic;
  }
}

class AppStrings {
  const AppStrings(this.language);

  final AppLanguage language;

  bool get isAmharic => language == AppLanguage.amharic;

  String get appName => isAmharic ? 'አባ ገብረኪዳን ስብከት' : 'Aba Gebrekidan Sibkets';
  String get homeSubtitle =>
      isAmharic ? 'ሕይወትን የሚያድሱ መንፈሳዊ ትምህርቶች' : 'Spiritual teachings that renew the soul';

  // Greetings
  String get greetingMorning => isAmharic ? 'እንደምን አደሩ' : 'Good morning';
  String get greetingAfternoon => isAmharic ? 'እንደምን ዋሉ' : 'Good afternoon';
  String get greetingEvening => isAmharic ? 'እንደምን አመሹ' : 'Good evening';

  // Navigation
  String get navHome => isAmharic ? 'መነሻ' : 'Home';
  String get navExplore => isAmharic ? 'ማውጫ' : 'Explore';
  String get navLibrary => isAmharic ? 'ስብስቤ' : 'Library';
  String get navSaved => isAmharic ? 'የወረዱ' : 'Saved';
  String get navSettings => isAmharic ? 'ቅንብሮች' : 'Settings';

  // Home & Discovery
  String get continueListening => isAmharic ? 'ማዳመጥዎን ይቀጥሉ' : 'Continue Listening';
  String get recommendedForYou => isAmharic ? 'ለእርስዎ የተመረጡ' : 'Recommended for You';
  String get becauseYouListened =>
      isAmharic ? 'በቅርቡ ካዳመጡት የተነሳ' : 'Based on your recent listening';
  String get featured => isAmharic ? 'ልዩ ስብከቶች' : 'Featured Sermons';
  String get latest => isAmharic ? 'አዲስ የተለቀቁ' : 'Latest Releases';
  String get listenAgain => isAmharic ? 'በድጋሚ ያዳምጡ' : 'Listen Again';
  String get categories => isAmharic ? 'ምድቦች' : 'Categories';
  String get popular => isAmharic ? 'ብዙ የተደመጡ' : 'Most Popular';
  String get series => isAmharic ? 'ተከታታይ ትምህርቶች' : 'Sermon Series';
  String get seeAll => isAmharic ? 'ሁሉንም እይ' : 'See all';
  String get sampleNotice => isAmharic
      ? 'የኢትዮጵያ ኦርቶዶክስ ተዋሕዶ ቤተ ክርስቲያን ትምህርቶች · አባ ገብረኪዳን'
      : 'Ethiopian Orthodox Tewahedo Church Teachings · Aba Gebrekidan';

  // Badges & Status
  String get videoBadge => isAmharic ? 'ቪዲዮ' : 'VIDEO';
  String get audioBadge => isAmharic ? 'ድምፅ' : 'AUDIO';
  String get bothBadge => isAmharic ? 'ቪዲዮ + ድምፅ' : 'VIDEO + AUDIO';
  String get newBadge => isAmharic ? 'አዲስ' : 'NEW';
  String get offlineBadge => isAmharic ? 'ከመስመር ውጭ' : 'OFFLINE';
  String get sponsoredBadge => isAmharic ? 'ማስታወቂያ' : 'SPONSORED';

  // Explore & Filters
  String get filterAll => isAmharic ? 'ሁሉም' : 'All';
  String get filterVideo => isAmharic ? 'ቪዲዮ' : 'Video';
  String get filterAudio => isAmharic ? 'ድምፅ' : 'Audio';
  String get filterBoth => isAmharic ? 'ሁለቱም' : 'Both';
  String get filterReset => isAmharic ? 'ሁሉንም አሳይ' : 'Reset filters';
  String get showingResults => isAmharic ? 'ስብከቶች ተገኝተዋል' : 'sermons found';
  String get sortLabel => isAmharic ? 'ደርድር በ' : 'Sort by';
  String get sortNewest => isAmharic ? 'አዲስ መጀመሪያ' : 'Newest first';
  String get sortOldest => isAmharic ? 'ቆየት ያሉ መጀመሪያ' : 'Oldest first';
  String get sortPopular => isAmharic ? 'ብዙ የተደመጡ' : 'Most played';
  String get sortTopRated => isAmharic ? 'ከፍተኛ ደረጃ' : 'Highest rated';
  String get sortShortest => isAmharic ? 'አጭር መጀመሪያ' : 'Shortest first';
  String get sortLongest => isAmharic ? 'ረጅም መጀመሪያ' : 'Longest first';
  String get sortAZ => isAmharic ? 'ከ ሀ–ፐ (A–Z)' : 'Title (A–Z)';
  String get allCategories => isAmharic ? 'ሁሉም ምድቦች' : 'All Categories';
  String get allSeries => isAmharic ? 'ሁሉም ተከታታይ' : 'All Series';

  // Search
  String get searchHint =>
      isAmharic ? 'ስብከት፣ ጥቅስ፣ ወይም ርዕስ ይፈልጉ...' : 'Search sermons, scripture, or topics...';
  String get searchEmpty => isAmharic ? 'ምንም ስብከት አልተገኘም' : 'No matching sermons';
  String get searchEmptyHint => isAmharic
      ? 'ሌላ ቃል ይሞክሩ ወይም ከምድቦች ውስጥ ይምረጡ።'
      : 'Try another keyword or browse by category.';
  String get recentSearches => isAmharic ? 'የቅርብ ፍለጋዎች' : 'Recent searches';

  // Player & Detail
  String get play => isAmharic ? 'አጫውት' : 'Play';
  String get resume => isAmharic ? 'ቀጥል' : 'Resume';
  String get resumeFrom => isAmharic ? 'ከቆመበት ቀጥሏል፡' : 'Resumed from';
  String get startOver => isAmharic ? 'ከመጀመሪያው' : 'Start over';
  String get skipBack => isAmharic ? '10 ሰከንድ ወደ ኋላ' : 'Back 10s';
  String get skipForward => isAmharic ? '30 ሰከንድ ወደ ፊት' : 'Forward 30s';
  String get speed => isAmharic ? 'የማጫወቻ ፍጥነት' : 'Playback speed';
  String get sleepTimer => isAmharic ? 'የእንቅልፍ ሰዓት' : 'Sleep timer';
  String get sleepTimerOff => isAmharic ? 'ጠፍቷል' : 'Off';
  String get sleepEnd => isAmharic ? 'ስብከቱ ሲያልቅ' : 'End of sermon';
  String get mediaFormat => isAmharic ? 'የማጫወቻ ዓይነት' : 'Media format';
  String get markFinished => isAmharic ? 'እንደተጠናቀቀ ምልክት አድርግ' : 'Mark as finished';
  String get upNext => isAmharic ? 'ቀጣይ ስብከት' : 'Up Next';
  String get moreInSeries => isAmharic ? 'በዚህ ተከታታይ ውስጥ ያሉ' : 'More in This Series';
  String get duration => isAmharic ? 'ርዝመት' : 'Duration';
  String get publishedOn => isAmharic ? 'የተለቀቀበት ቀን' : 'Published';
  String get scriptureReading => isAmharic ? 'የመጽሐፍ ቅዱስ ክፍል' : 'Scripture';
  String get aboutSermon => isAmharic ? 'ስለ ስብከቱ' : 'About this sermon';
  String get inThisSeries => isAmharic ? 'በዚህ ተከታታይ ውስጥ' : 'In this series';
  String get youMightAlsoLike => isAmharic ? 'ተመሳሳይ ትምህርቶች' : 'You Might Also Like';
  String get plays => isAmharic ? 'ጊዜ ተደምጧል' : 'plays';
  String get sermonLabel => isAmharic ? 'ስብከቶች' : 'Sermons';
  String get noSermonsHere => isAmharic ? 'በዚህ ክፍል ስብከት የለም' : 'No sermons here yet';
  String get tryOtherCategory =>
      isAmharic ? 'ሌላ ምድብ ይምረጡ።' : 'Try exploring another category.';
  String get playbackError => isAmharic ? 'ማጫወት አልተቻለም' : 'Playback error';
  String get playbackErrorHint =>
      isAmharic ? 'እባክዎ እንደገና ይሞክሩ።' : 'Please check your connection and try again.';
  String get retry => isAmharic ? 'እንደገና ሞክር' : 'Retry';

  // Favourites & Library
  String get favourite => isAmharic ? 'ተወዳጅ' : 'Favourite';
  String get savedToFavourites => isAmharic ? 'ወደ ተወዳጆች ተጨምሯል' : 'Saved to favourites';
  String get removedFromFavourites =>
      isAmharic ? 'ከተወዳጆች ተወግዷል' : 'Removed from favourites';
  String get yourLibrary => isAmharic ? 'የእርስዎ ስብስብ' : 'Your Library';
  String get tabFavourites => isAmharic ? 'ተወዳጆች' : 'Favourites';
  String get tabHistory => isAmharic ? 'ታሪክ' : 'History';
  String get continueBtn => isAmharic ? 'በሂደት ላይ' : 'In Progress';
  String get libraryEmpty => isAmharic ? 'ምንም የተቀመጠ የለም' : 'Nothing saved yet';
  String get libraryEmptyHint => isAmharic
      ? 'የሚወዷቸውን ስብከቶች የልብ ምልክቱን በመጫን እዚህ ያስቀምጡ።'
      : 'Tap the heart icon on any sermon to keep it handy here.';
  String get emptyHistory => isAmharic ? 'ምንም የማዳመጥ ታሪክ የለም' : 'No listening history yet';
  String get allCaughtUp => isAmharic ? 'ሁሉንም አጠናቅቀዋል' : 'You are all caught up';
  String get browseSermons => isAmharic ? 'ስብከቶችን ያስሱ' : 'Browse sermons';

  // Downloads & Rewarded Ads
  String get download => isAmharic ? 'አውርድ' : 'Download';
  String get downloaded => isAmharic ? 'ወርዷል' : 'Downloaded';
  String get downloading => isAmharic ? 'በማውረድ ላይ...' : 'Downloading...';
  String get alreadyDownloaded => isAmharic ? 'ቀድሞ ወርዷል' : 'Already downloaded';
  String get downloadOptions => isAmharic ? 'ከመስመር ውጭ ለማዳመጥ አውርድ' : 'Download for offline';
  String get downloadVideo => isAmharic ? 'ቪዲዮ አውርድ (MP4)' : 'Download Video (MP4)';
  String get downloadAudio => isAmharic ? 'ድምፅ አውርድ (MP3)' : 'Download Audio (MP3)';
  String get downloadFailed => isAmharic ? 'ማውረድ አልተሳካም' : 'Download failed';
  String get downloads => isAmharic ? 'የወረዱ ስብከቶች' : 'Downloads';
  String get downloadsEmpty => isAmharic ? 'ምንም የወረደ ስብከት የለም' : 'No offline sermons yet';
  String get downloadsEmptyHint => isAmharic
      ? 'ያለ ኢንተርኔት ለማዳመጥ ስብከቶችን ያውርዱ።'
      : 'Download audio or video tracks to listen anytime without internet.';
  String get removeDownload => isAmharic ? 'የወረደውን አጥፋ' : 'Remove download';
  String get removeDownloadConfirm => isAmharic
      ? 'ይህ ስብከት ከስልክዎ ላይ ይጠፋል። እርግጠኛ ነዎት?'
      : 'This file will be removed from offline storage.';
  String get clearAllDownloads => isAmharic ? 'ሁሉንም የወረዱትን አጥፋ' : 'Delete all downloads';
  String get unlockDownloadTitle =>
      isAmharic ? 'ነፃ ማውረድን ይክፈቱ' : 'Unlock Offline Download';
  String get unlockDownloadSubtitle => isAmharic
      ? 'ይህን ስብከት በነፃ ለማውረድ አጭር የድጋፍ ማስታወቂያ ይመልከቱ።'
      : 'Watch a short rewarded message to unlock this offline download.';
  String get watchRewardAd => isAmharic ? 'ማስታወቂያ ይመልከቱና ያውርዱ' : 'Watch Ad & Download';

  // Settings, Notifications & Ads
  String get appearance => isAmharic ? 'ገጽታና ቋንቋ' : 'Appearance & Language';
  String get themeMode => isAmharic ? 'የገጽታ ቀለም' : 'Theme mode';
  String get themeSystem => isAmharic ? 'እንደ ስልኩ' : 'System';
  String get themeLight => isAmharic ? 'ብሩህ' : 'Light';
  String get themeDark => isAmharic ? 'ጨለማ' : 'Dark';
  String get contentLanguage => isAmharic ? 'የይዘትና የመተግበሪያ ቋንቋ' : 'App & Content Language';
  String get contentLanguageHint => isAmharic
      ? 'አማርኛ ወይም እንግሊዝኛ ሲቀይሩ ሁሉም ርዕሶችና መግለጫዎች አብረው ይቀየራሉ።'
      : 'Switching language updates all sermon titles, descriptions, and menus.';
  String get playback => isAmharic ? 'ማጫወቻና ማውረጃ' : 'Playback & Downloads';
  String get preferVideo => isAmharic ? 'ቪዲዮን ቅድሚያ አጫውት' : 'Prefer video playback';
  String get preferVideoHint => isAmharic
      ? 'ስብከቱ ቪዲዮ ካለው በነባሪነት በቪዲዮ ይከፈታል።'
      : 'Open video automatically when a sermon includes a video track.';
  String get autoResume => isAmharic ? 'ከቆመበት በራሱ ይቀጥል' : 'Auto-resume playback';
  String get autoResumeHint => isAmharic
      ? 'ያላለቁ ስብከቶችን ካቆሙበት ሰከንድ ይጀምራል።'
      : 'Pick up right where you left off on unfinished sermons.';
  String get wifiOnly => isAmharic ? 'በWi-Fi ብቻ አውርድ' : 'Download on Wi-Fi only';
  String get wifiOnlyHint =>
      isAmharic ? 'የሞባይል ዳታ እንዳይቆጠር ይረዳል።' : 'Save mobile data when downloading large files.';
  String get downloadQuality => isAmharic ? 'ነባሪ የማውረጃ ምርጫ' : 'Default download format';
  String get qualityAudio => isAmharic ? 'ድምፅ ብቻ (ትንሽ ቦታ የሚይዝ)' : 'Audio only (saves storage)';
  String get qualityVideo => isAmharic ? 'ቪዲዮ (ሙሉ ምስልና ድምፅ)' : 'Video (full video + audio)';
  String get notificationsSection =>
      isAmharic ? 'የግፊት ማሳወቂያዎች (OneSignal + Firebase)' : 'Push Notifications (OneSignal + Firebase)';
  String get pushNotifications => isAmharic ? 'ማሳወቂያዎችን አብራ' : 'Enable Push Notifications';
  String get pushNotificationsHint => isAmharic
      ? 'በOneSignal እና Firebase አማካኝነት አዲስ ስብከቶች ሲለቀቁ ወዲያውኑ ይድረስዎት።'
      : 'Receive instant updates via OneSignal & Firebase Cloud Messaging.';
  String get testNotificationDeepLink =>
      isAmharic ? 'የማሳወቂያ ቀጥታ መክፈቻን ሞክር' : 'Test Notification Deep-Link';
  String get testNotificationHint => isAmharic
      ? 'ማሳወቂያ ሲጫኑ ቀጥታ ወደ ስብከቱ እንደሚወስድዎት ይሞክሩ።'
      : 'Simulate tapping a push notification to open a specific sermon directly.';
  String get adPreferences => isAmharic ? 'የማስታወቂያ ቅንብር (LevelPlay)' : 'Ad Configuration (LevelPlay)';
  String get showAdsOnlyInEnglish =>
      isAmharic ? 'ማስታወቂያ በእንግሊዝኛ ብቻ አሳይ' : 'Show ads only in English mode';
  String get showAdsOnlyInEnglishHint => isAmharic
      ? 'ሲበራ በአማርኛ ቋንቋ ጊዜ ማስታወቂያዎች አይታዩም።'
      : 'When enabled, banners, native ads, and interstitials only appear in English.';
  String get storage => isAmharic ? 'ማከማቻና ታሪክ' : 'Storage & History';
  String get totalStorage => isAmharic ? 'ጠቅላላ የተያዘ ቦታ' : 'Offline storage used';
  String get clearHistory => isAmharic ? 'የማዳመጥ ታሪክን አጥፋ' : 'Clear listening history';
  String get clearHistoryHint => isAmharic
      ? 'የተደመጡ ስብከቶች ዝርዝርና በሂደት ላይ ያሉትን ያጸዳል።'
      : 'Resets recently played items and in-progress timestamps.';
  String get clearHistoryConfirm => isAmharic
      ? 'የማዳመጥ ታሪክዎን ሙሉ በሙሉ ማጥፋት ይፈልጋሉ?'
      : 'Are you sure you want to clear your listening history?';
  String get clear => isAmharic ? 'አጥፋ' : 'Clear';
  String get cancel => isAmharic ? 'ተው' : 'Cancel';
  String get delete => isAmharic ? 'ሰርዝ' : 'Delete';
  String get about => isAmharic ? 'ስለ መተግበሪያው' : 'About';
  String get aboutAppHint => isAmharic
      ? 'የአባ ገብረኪዳን ስብከቶችን በቀላሉ ለማዳመጥ፣ ለመመልከትና ለማውረድ የተዘጋጀ።'
      : 'Stream, watch, and download Ethiopian Orthodox sermons by Aba Gebrekidan.';
  String get version => isAmharic ? 'ስሪት' : 'Version';
  String get dataSource => isAmharic ? 'የመረጃ ምንጭ' : 'Catalogue source';
  String get dataSourceLocal => isAmharic ? 'የውስጥ ዳታ (API ዝግጁ)' : 'Bundled JSON (REST API ready)';
  String get dataSourceHint => isAmharic
      ? 'መተግበሪያው ከሰርቨር (Backend API) ጋር በቀጥታ እንዲገናኝ ተደርጎ የተሠራ ነው።'
      : 'Configured for seamless backend control of sections, sermons, ads, and notifications.';
  String get openSourceArt => isAmharic
      ? 'ለኢትዮጵያ ኦርቶዶክስ ተዋሕዶ ምዕመናን በጥንቃቄ የተዘጋጀ።'
      : 'Crafted with reverence for Ethiopian Orthodox Tewahedo faithful.';

  // Time formatting
  String get minutesShort => isAmharic ? 'ደቂቃ' : 'min';
  String get hoursShort => isAmharic ? 'ሰዓት' : 'hr';
  String get minutesAgo => isAmharic ? 'ደቂቃ በፊት' : 'min ago';
  String get oneHourAgo => isAmharic ? 'ከ1 ሰዓት በፊት' : '1 hr ago';
  String get hoursAgo => isAmharic ? 'ሰዓት በፊት' : 'hrs ago';
  String get yesterdayLabel => isAmharic ? 'ትላንት' : 'Yesterday';
  String get daysAgoShort => isAmharic ? 'ቀናት በፊት' : 'd ago';
  String get weeksAgoShort => isAmharic ? 'ሳምንት በፊት' : 'w ago';
  String get monthsAgoShort => isAmharic ? 'ወር በፊት' : 'mo ago';
}

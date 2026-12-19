import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';
import 'app_localizations_ja.dart';
import 'app_localizations_vi.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations? of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations);
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('en'),
    Locale('ja'),
    Locale('vi'),
  ];

  /// Tên app
  ///
  /// In vi, this message translates to:
  /// **'Smart Heritage'**
  String get appTitle;

  /// No description provided for @navScan.
  ///
  /// In vi, this message translates to:
  /// **'Quét mã QR hoặc beacon'**
  String get navScan;

  /// No description provided for @navBeaconScanOn.
  ///
  /// In vi, this message translates to:
  /// **'Đang quét beacon — chạm để tắt'**
  String get navBeaconScanOn;

  /// No description provided for @navBeaconScanOff.
  ///
  /// In vi, this message translates to:
  /// **'Quét beacon — đang tắt'**
  String get navBeaconScanOff;

  /// No description provided for @navHome.
  ///
  /// In vi, this message translates to:
  /// **'Trang chủ'**
  String get navHome;

  /// No description provided for @navExplore.
  ///
  /// In vi, this message translates to:
  /// **'Khám phá'**
  String get navExplore;

  /// No description provided for @navMap.
  ///
  /// In vi, this message translates to:
  /// **'Bản đồ'**
  String get navMap;

  /// No description provided for @navFavorites.
  ///
  /// In vi, this message translates to:
  /// **'Yêu thích'**
  String get navFavorites;

  /// No description provided for @navProfile.
  ///
  /// In vi, this message translates to:
  /// **'Cá nhân'**
  String get navProfile;

  /// No description provided for @navPlaylist.
  ///
  /// In vi, this message translates to:
  /// **'Danh sách nghe'**
  String get navPlaylist;

  /// No description provided for @navNotifications.
  ///
  /// In vi, this message translates to:
  /// **'Thông báo'**
  String get navNotifications;

  /// No description provided for @inboxTitle.
  ///
  /// In vi, this message translates to:
  /// **'Thông báo'**
  String get inboxTitle;

  /// No description provided for @inboxMarkAllRead.
  ///
  /// In vi, this message translates to:
  /// **'Đánh dấu tất cả đã đọc'**
  String get inboxMarkAllRead;

  /// No description provided for @inboxEmpty.
  ///
  /// In vi, this message translates to:
  /// **'Chưa có thông báo nào. Tin tức và sự kiện mới từ ban quản lý sẽ hiện ở đây.'**
  String get inboxEmpty;

  /// No description provided for @inboxLoginTitle.
  ///
  /// In vi, this message translates to:
  /// **'Đăng nhập để nhận thông báo'**
  String get inboxLoginTitle;

  /// No description provided for @inboxLoginMessage.
  ///
  /// In vi, this message translates to:
  /// **'Tin tức và sự kiện mới từ ban quản lý sẽ được gửi tới bạn sau khi đăng nhập.'**
  String get inboxLoginMessage;

  /// No description provided for @inboxNew.
  ///
  /// In vi, this message translates to:
  /// **'Mới'**
  String get inboxNew;

  /// No description provided for @playlistTitle.
  ///
  /// In vi, this message translates to:
  /// **'Danh sách nghe'**
  String get playlistTitle;

  /// No description provided for @playlistSummary.
  ///
  /// In vi, this message translates to:
  /// **'{count} bản thuyết minh'**
  String playlistSummary(int count);

  /// No description provided for @playlistPlayAll.
  ///
  /// In vi, this message translates to:
  /// **'Phát tất cả'**
  String get playlistPlayAll;

  /// No description provided for @playlistEmpty.
  ///
  /// In vi, this message translates to:
  /// **'Chưa có hiện vật nào có thuyết minh.'**
  String get playlistEmpty;

  /// No description provided for @playerNext.
  ///
  /// In vi, this message translates to:
  /// **'Bài tiếp theo'**
  String get playerNext;

  /// No description provided for @playerPrevious.
  ///
  /// In vi, this message translates to:
  /// **'Bài trước'**
  String get playerPrevious;

  /// No description provided for @playerNarrationMuted.
  ///
  /// In vi, this message translates to:
  /// **'Thuyết minh · đã tắt tiếng'**
  String get playerNarrationMuted;

  /// No description provided for @playerNarration.
  ///
  /// In vi, this message translates to:
  /// **'Thuyết minh âm thanh'**
  String get playerNarration;

  /// No description provided for @playerUnmute.
  ///
  /// In vi, this message translates to:
  /// **'Bật tiếng'**
  String get playerUnmute;

  /// No description provided for @playerMute.
  ///
  /// In vi, this message translates to:
  /// **'Tắt tiếng'**
  String get playerMute;

  /// No description provided for @scanSheetTitle.
  ///
  /// In vi, this message translates to:
  /// **'Nhận diện hiện vật'**
  String get scanSheetTitle;

  /// No description provided for @scanQrTitle.
  ///
  /// In vi, this message translates to:
  /// **'Quét mã QR'**
  String get scanQrTitle;

  /// No description provided for @scanQrSubtitle.
  ///
  /// In vi, this message translates to:
  /// **'Quét mã trên bảng giới thiệu cạnh hiện vật'**
  String get scanQrSubtitle;

  /// No description provided for @scanBeaconTitle.
  ///
  /// In vi, this message translates to:
  /// **'Quét beacon'**
  String get scanBeaconTitle;

  /// No description provided for @scanBeaconActive.
  ///
  /// In vi, this message translates to:
  /// **'Đang quét — app tự giới thiệu hiện vật khi bạn đến gần'**
  String get scanBeaconActive;

  /// No description provided for @scanBeaconIdle.
  ///
  /// In vi, this message translates to:
  /// **'Tự nhận hiện vật khi bạn đứng gần beacon'**
  String get scanBeaconIdle;

  /// No description provided for @artifactImageComingSoon.
  ///
  /// In vi, this message translates to:
  /// **'Ảnh cập nhật sau'**
  String get artifactImageComingSoon;

  /// No description provided for @saveFailedRetry.
  ///
  /// In vi, this message translates to:
  /// **'Không lưu được thay đổi, vui lòng thử lại.'**
  String get saveFailedRetry;

  /// No description provided for @favoriteRemoved.
  ///
  /// In vi, this message translates to:
  /// **'Đã xoá khỏi danh sách yêu thích'**
  String get favoriteRemoved;

  /// No description provided for @favoriteAdded.
  ///
  /// In vi, this message translates to:
  /// **'Đã lưu vào danh sách yêu thích'**
  String get favoriteAdded;

  /// No description provided for @seeAll.
  ///
  /// In vi, this message translates to:
  /// **'Xem tất cả'**
  String get seeAll;

  /// No description provided for @splashTagline.
  ///
  /// In vi, this message translates to:
  /// **'Trợ lý du lịch số cho khu di tích'**
  String get splashTagline;

  /// No description provided for @homeGreeting.
  ///
  /// In vi, this message translates to:
  /// **'Xin chào, {name}'**
  String homeGreeting(String name);

  /// No description provided for @homeScanning.
  ///
  /// In vi, this message translates to:
  /// **'Đang quét'**
  String get homeScanning;

  /// No description provided for @homeHistory.
  ///
  /// In vi, this message translates to:
  /// **'Lịch sử'**
  String get homeHistory;

  /// No description provided for @homeFeedback.
  ///
  /// In vi, this message translates to:
  /// **'Góp ý'**
  String get homeFeedback;

  /// No description provided for @homeHelp.
  ///
  /// In vi, this message translates to:
  /// **'Trợ giúp'**
  String get homeHelp;

  /// No description provided for @homeAccount.
  ///
  /// In vi, this message translates to:
  /// **'Tài khoản'**
  String get homeAccount;

  /// No description provided for @settingsTitle.
  ///
  /// In vi, this message translates to:
  /// **'Cài đặt'**
  String get settingsTitle;

  /// No description provided for @accountInfoTitle.
  ///
  /// In vi, this message translates to:
  /// **'Thông tin tài khoản'**
  String get accountInfoTitle;

  /// No description provided for @accountNotSet.
  ///
  /// In vi, this message translates to:
  /// **'Chưa cập nhật'**
  String get accountNotSet;

  /// No description provided for @accountLoginTitle.
  ///
  /// In vi, this message translates to:
  /// **'Đăng nhập để xem thông tin tài khoản'**
  String get accountLoginTitle;

  /// No description provided for @homeFeatured.
  ///
  /// In vi, this message translates to:
  /// **'Nổi bật'**
  String get homeFeatured;

  /// No description provided for @homeNews.
  ///
  /// In vi, this message translates to:
  /// **'Tin tức'**
  String get homeNews;

  /// No description provided for @homeRecentVisits.
  ///
  /// In vi, this message translates to:
  /// **'Tham quan gần đây'**
  String get homeRecentVisits;

  /// No description provided for @homeOffline.
  ///
  /// In vi, this message translates to:
  /// **'Chưa kết nối được máy chủ — đang xem dữ liệu sẵn có.'**
  String get homeOffline;

  /// No description provided for @retry.
  ///
  /// In vi, this message translates to:
  /// **'Thử lại'**
  String get retry;

  /// No description provided for @homeOfficialApp.
  ///
  /// In vi, this message translates to:
  /// **'Ứng dụng chính thức'**
  String get homeOfficialApp;

  /// No description provided for @homeAbout.
  ///
  /// In vi, this message translates to:
  /// **'Giới thiệu'**
  String get homeAbout;

  /// No description provided for @aboutTagline.
  ///
  /// In vi, this message translates to:
  /// **'Người bạn đồng hành khi tham quan di sản'**
  String get aboutTagline;

  /// No description provided for @aboutIntroHeading.
  ///
  /// In vi, this message translates to:
  /// **'Về Smart Heritage'**
  String get aboutIntroHeading;

  /// No description provided for @aboutIntroBody.
  ///
  /// In vi, this message translates to:
  /// **'Smart Heritage là ứng dụng hướng dẫn tham quan bảo tàng và khu di tích. Ứng dụng kể lại câu chuyện của từng hiện vật bằng hình ảnh, bài viết và thuyết minh âm thanh, giúp bạn tự khám phá theo nhịp của mình mà không cần chờ hướng dẫn viên.\n\nKhi bạn đến gần một hiện vật có gắn thiết bị iBeacon, ứng dụng tự nhận ra và mở phần giới thiệu, phát thuyết minh ngay tại chỗ. Mọi nội dung đều do ban quản lý khu di tích biên soạn và cập nhật.'**
  String get aboutIntroBody;

  /// No description provided for @aboutFeaturesHeading.
  ///
  /// In vi, this message translates to:
  /// **'Bạn có thể làm gì'**
  String get aboutFeaturesHeading;

  /// No description provided for @aboutFeatureDiscover.
  ///
  /// In vi, this message translates to:
  /// **'Xem thông tin, hình ảnh và đánh giá của từng hiện vật.'**
  String get aboutFeatureDiscover;

  /// No description provided for @aboutFeatureListen.
  ///
  /// In vi, this message translates to:
  /// **'Nghe thuyết minh âm thanh bằng nhiều ngôn ngữ, hoặc nghe lần lượt cả danh sách.'**
  String get aboutFeatureListen;

  /// No description provided for @aboutFeatureScan.
  ///
  /// In vi, this message translates to:
  /// **'Quét mã QR trên bảng giới thiệu, hoặc bật quét iBeacon để ứng dụng tự nhận diện hiện vật gần bạn.'**
  String get aboutFeatureScan;

  /// No description provided for @aboutFeatureMap.
  ///
  /// In vi, this message translates to:
  /// **'Xem bản đồ các địa điểm, sơ đồ từng tầng và khu vực trưng bày.'**
  String get aboutFeatureMap;

  /// No description provided for @aboutFeatureNews.
  ///
  /// In vi, this message translates to:
  /// **'Nhận tin tức, sự kiện mới từ ban quản lý và lưu lại lịch sử tham quan của bạn.'**
  String get aboutFeatureNews;

  /// No description provided for @aboutHowHeading.
  ///
  /// In vi, this message translates to:
  /// **'Bắt đầu thế nào'**
  String get aboutHowHeading;

  /// No description provided for @aboutHowBody.
  ///
  /// In vi, this message translates to:
  /// **'Đăng nhập để mở khoá thuyết minh, quét hiện vật và thông báo. Sau đó bấm nút quét ở giữa thanh điều hướng khi đứng trước hiện vật, hoặc mở Danh sách nghe để nghe trước ở nhà. Hãy bật Bluetooth và cho phép truy cập vị trí để tính năng iBeacon hoạt động.'**
  String get aboutHowBody;

  /// No description provided for @aboutVersion.
  ///
  /// In vi, this message translates to:
  /// **'Phiên bản {version}'**
  String aboutVersion(String version);

  /// No description provided for @homeHeroSubtitle.
  ///
  /// In vi, this message translates to:
  /// **'Đến gần hiện vật, thuyết minh tự phát'**
  String get homeHeroSubtitle;

  /// No description provided for @langNameVi.
  ///
  /// In vi, this message translates to:
  /// **'Tiếng Việt'**
  String get langNameVi;

  /// No description provided for @langNameEn.
  ///
  /// In vi, this message translates to:
  /// **'Tiếng Anh'**
  String get langNameEn;

  /// No description provided for @langNameFr.
  ///
  /// In vi, this message translates to:
  /// **'Tiếng Pháp'**
  String get langNameFr;

  /// No description provided for @langNameJa.
  ///
  /// In vi, this message translates to:
  /// **'Tiếng Nhật'**
  String get langNameJa;

  /// No description provided for @langNameKo.
  ///
  /// In vi, this message translates to:
  /// **'Tiếng Hàn'**
  String get langNameKo;

  /// No description provided for @langNameZh.
  ///
  /// In vi, this message translates to:
  /// **'Tiếng Trung'**
  String get langNameZh;

  /// No description provided for @langScreenTitle.
  ///
  /// In vi, this message translates to:
  /// **'Chọn ngôn ngữ'**
  String get langScreenTitle;

  /// No description provided for @langScreenIntro.
  ///
  /// In vi, this message translates to:
  /// **'Giao diện, nội dung giới thiệu, thuyết minh âm thanh và phụ đề video sẽ hiển thị theo ngôn ngữ bạn chọn.'**
  String get langScreenIntro;

  /// No description provided for @confirm.
  ///
  /// In vi, this message translates to:
  /// **'Xác nhận'**
  String get confirm;

  /// No description provided for @langUpdated.
  ///
  /// In vi, this message translates to:
  /// **'Đã cập nhật ngôn ngữ hiển thị'**
  String get langUpdated;

  /// No description provided for @langSavedLocalOnly.
  ///
  /// In vi, this message translates to:
  /// **'Đã đổi ngôn ngữ trên máy này nhưng chưa lưu được vào tài khoản.'**
  String get langSavedLocalOnly;

  /// No description provided for @langUiFallbackNotice.
  ///
  /// In vi, this message translates to:
  /// **'Giao diện app chưa có bản {language} nên tạm hiển thị bằng tiếng Anh. Nội dung hiện vật vẫn theo {language} khi có.'**
  String langUiFallbackNotice(String language);

  /// No description provided for @mapPlacesTitle.
  ///
  /// In vi, this message translates to:
  /// **'Địa điểm tham quan'**
  String get mapPlacesTitle;

  /// No description provided for @mapAreaCount.
  ///
  /// In vi, this message translates to:
  /// **'{count, plural, =0{Chưa có khu vực} other{{count} khu vực}}'**
  String mapAreaCount(int count);

  /// No description provided for @mapArtifactCount.
  ///
  /// In vi, this message translates to:
  /// **'{count, plural, other{{count} hiện vật}}'**
  String mapArtifactCount(int count);

  /// No description provided for @mapNotPinned.
  ///
  /// In vi, this message translates to:
  /// **'chưa có vị trí trên bản đồ'**
  String get mapNotPinned;

  /// No description provided for @mapScreenTitle.
  ///
  /// In vi, this message translates to:
  /// **'Bản đồ tham quan'**
  String get mapScreenTitle;

  /// No description provided for @mapYouAreAt.
  ///
  /// In vi, this message translates to:
  /// **'Bạn đang ở {place}'**
  String mapYouAreAt(String place);

  /// No description provided for @mapPlacesList.
  ///
  /// In vi, this message translates to:
  /// **'Danh sách địa điểm'**
  String get mapPlacesList;

  /// No description provided for @mapNoPinnedPlaces.
  ///
  /// In vi, this message translates to:
  /// **'Chưa có địa điểm nào được đặt vị trí trên bản đồ. Chọn một địa điểm để xem các khu vực.'**
  String get mapNoPinnedPlaces;

  /// No description provided for @mapYouAreHereWith.
  ///
  /// In vi, this message translates to:
  /// **'Bạn đang ở đây · {details}'**
  String mapYouAreHereWith(String details);

  /// No description provided for @close.
  ///
  /// In vi, this message translates to:
  /// **'Đóng'**
  String get close;

  /// No description provided for @mapViewAreas.
  ///
  /// In vi, this message translates to:
  /// **'Xem các khu vực'**
  String get mapViewAreas;

  /// No description provided for @mapAllArtifacts.
  ///
  /// In vi, this message translates to:
  /// **'Tất cả hiện vật'**
  String get mapAllArtifacts;

  /// No description provided for @mapPickArea.
  ///
  /// In vi, this message translates to:
  /// **'Chọn một khu vực để xem bản đồ'**
  String get mapPickArea;

  /// No description provided for @mapPickFloor.
  ///
  /// In vi, this message translates to:
  /// **'Chọn tầng để xem sơ đồ khu vực'**
  String get mapPickFloor;

  /// No description provided for @mapOtherAreas.
  ///
  /// In vi, this message translates to:
  /// **'Khu vực khác'**
  String get mapOtherAreas;

  /// No description provided for @mapFloorPlan.
  ///
  /// In vi, this message translates to:
  /// **'Sơ đồ tầng'**
  String get mapFloorPlan;

  /// No description provided for @mapOnThisFloor.
  ///
  /// In vi, this message translates to:
  /// **'Bạn đang ở tầng này'**
  String get mapOnThisFloor;

  /// No description provided for @mapNoArtifacts.
  ///
  /// In vi, this message translates to:
  /// **'Chưa có hiện vật'**
  String get mapNoArtifacts;

  /// No description provided for @mapYouAreHere.
  ///
  /// In vi, this message translates to:
  /// **'Bạn đang ở đây'**
  String get mapYouAreHere;

  /// No description provided for @mapFloorNoPlan.
  ///
  /// In vi, this message translates to:
  /// **'Tầng này chưa có sơ đồ'**
  String get mapFloorNoPlan;

  /// No description provided for @mapPickAreaBelow.
  ///
  /// In vi, this message translates to:
  /// **'Chọn một khu vực bên dưới để xem bản đồ của nó.'**
  String get mapPickAreaBelow;

  /// No description provided for @mapFloorPlanLoadFailed.
  ///
  /// In vi, this message translates to:
  /// **'Không tải được sơ đồ tầng'**
  String get mapFloorPlanLoadFailed;

  /// No description provided for @mapFloorNoAreas.
  ///
  /// In vi, this message translates to:
  /// **'Tầng này chưa có khu vực nào.'**
  String get mapFloorNoAreas;

  /// No description provided for @mapPlanLoadFailed.
  ///
  /// In vi, this message translates to:
  /// **'Không tải được sơ đồ.'**
  String get mapPlanLoadFailed;

  /// No description provided for @mapAttractionNoPlan.
  ///
  /// In vi, this message translates to:
  /// **'Điểm tham quan này chưa có sơ đồ tầng.'**
  String get mapAttractionNoPlan;

  /// No description provided for @crowdQuiet.
  ///
  /// In vi, this message translates to:
  /// **'Đang vắng khách'**
  String get crowdQuiet;

  /// No description provided for @crowdAroundHere.
  ///
  /// In vi, this message translates to:
  /// **'~{count} khách quanh đây'**
  String crowdAroundHere(int count);

  /// No description provided for @crowdAroundZone.
  ///
  /// In vi, this message translates to:
  /// **'~{count} khách quanh khu vực {zone}'**
  String crowdAroundZone(int count, String zone);

  /// No description provided for @crowdHere.
  ///
  /// In vi, this message translates to:
  /// **'~{count} khách đang ở đây'**
  String crowdHere(int count);

  /// No description provided for @crowdInArea.
  ///
  /// In vi, this message translates to:
  /// **'~{count} khách đang ở khu này'**
  String crowdInArea(int count);

  /// No description provided for @locationServiceOff.
  ///
  /// In vi, this message translates to:
  /// **'Vui lòng bật GPS/Vị trí trên thiết bị rồi thử lại.'**
  String get locationServiceOff;

  /// No description provided for @locationDeniedForever.
  ///
  /// In vi, this message translates to:
  /// **'Quyền vị trí đang bị chặn. Hãy bật lại trong Cài đặt của máy.'**
  String get locationDeniedForever;

  /// No description provided for @locationNeeded.
  ///
  /// In vi, this message translates to:
  /// **'Ứng dụng cần quyền vị trí để định vị bạn trên bản đồ.'**
  String get locationNeeded;

  /// No description provided for @mapNoLocationTitle.
  ///
  /// In vi, this message translates to:
  /// **'Chưa có vị trí trên bản đồ'**
  String get mapNoLocationTitle;

  /// No description provided for @mapNoLocationText.
  ///
  /// In vi, this message translates to:
  /// **'Điểm tham quan này chưa có hiện vật hay beacon nào được đặt toạ độ.'**
  String get mapNoLocationText;

  /// No description provided for @mapYouAreInZone.
  ///
  /// In vi, this message translates to:
  /// **'Bạn đang ở khu vực {zone}'**
  String mapYouAreInZone(String zone);

  /// No description provided for @mapDistanceFromYou.
  ///
  /// In vi, this message translates to:
  /// **'{zone} · cách bạn ~{distance}'**
  String mapDistanceFromYou(String zone, String distance);

  /// No description provided for @mapDirections.
  ///
  /// In vi, this message translates to:
  /// **'Chỉ đường'**
  String get mapDirections;

  /// No description provided for @details.
  ///
  /// In vi, this message translates to:
  /// **'Chi tiết'**
  String get details;

  /// No description provided for @mapNotReadyTitle.
  ///
  /// In vi, this message translates to:
  /// **'Bản đồ chưa sẵn sàng'**
  String get mapNotReadyTitle;

  /// No description provided for @mapNotReadyText.
  ///
  /// In vi, this message translates to:
  /// **'Bản build này chưa có token Mapbox. Chạy lại với --dart-define-from-file=mapbox.local.json.'**
  String get mapNotReadyText;

  /// No description provided for @artifactTabIntro.
  ///
  /// In vi, this message translates to:
  /// **'Giới thiệu'**
  String get artifactTabIntro;

  /// No description provided for @artifactTabPhotos.
  ///
  /// In vi, this message translates to:
  /// **'Hình ảnh'**
  String get artifactTabPhotos;

  /// No description provided for @artifactTabVideo.
  ///
  /// In vi, this message translates to:
  /// **'Video'**
  String get artifactTabVideo;

  /// No description provided for @artifactTabReviews.
  ///
  /// In vi, this message translates to:
  /// **'Đánh giá'**
  String get artifactTabReviews;

  /// No description provided for @artifactSavedOffline.
  ///
  /// In vi, this message translates to:
  /// **'Nội dung đã được lưu — bạn có thể tiếp tục xem kể cả khi rời khỏi vùng phủ sóng beacon.'**
  String get artifactSavedOffline;

  /// No description provided for @artifactOverview.
  ///
  /// In vi, this message translates to:
  /// **'Giới thiệu chung'**
  String get artifactOverview;

  /// No description provided for @artifactListen.
  ///
  /// In vi, this message translates to:
  /// **'Nghe thuyết minh âm thanh'**
  String get artifactListen;

  /// No description provided for @artifactNoLanguage.
  ///
  /// In vi, this message translates to:
  /// **'Hiện vật này chưa có bản {language}'**
  String artifactNoLanguage(String language);

  /// No description provided for @artifactNoLanguageText.
  ///
  /// In vi, this message translates to:
  /// **'Phần giới thiệu và thuyết minh âm thanh chưa được soạn cho ngôn ngữ bạn đang chọn. Hãy chọn ngôn ngữ khác để xem.'**
  String get artifactNoLanguageText;

  /// No description provided for @changeLanguage.
  ///
  /// In vi, this message translates to:
  /// **'Đổi ngôn ngữ'**
  String get changeLanguage;

  /// No description provided for @artifactPhotoPlaceholder.
  ///
  /// In vi, this message translates to:
  /// **'Ảnh {index}/{total}'**
  String artifactPhotoPlaceholder(int index, int total);

  /// No description provided for @videoNarration.
  ///
  /// In vi, this message translates to:
  /// **'Thuyết minh: {name}'**
  String videoNarration(String name);

  /// No description provided for @videoDocumentary.
  ///
  /// In vi, this message translates to:
  /// **'Phim tư liệu: quá trình phát hiện và bảo tồn'**
  String get videoDocumentary;

  /// No description provided for @videoSubtitles.
  ///
  /// In vi, this message translates to:
  /// **'Video có phụ đề tiếng Việt và tiếng Anh'**
  String get videoSubtitles;

  /// No description provided for @videoEmpty.
  ///
  /// In vi, this message translates to:
  /// **'Hiện vật này chưa có video.'**
  String get videoEmpty;

  /// No description provided for @videoPlay.
  ///
  /// In vi, this message translates to:
  /// **'Phát video'**
  String get videoPlay;

  /// No description provided for @videoPause.
  ///
  /// In vi, this message translates to:
  /// **'Tạm dừng'**
  String get videoPause;

  /// No description provided for @videoFullscreen.
  ///
  /// In vi, this message translates to:
  /// **'Toàn màn hình'**
  String get videoFullscreen;

  /// No description provided for @videoExitFullscreen.
  ///
  /// In vi, this message translates to:
  /// **'Thoát toàn màn hình'**
  String get videoExitFullscreen;

  /// No description provided for @videoLoadFailed.
  ///
  /// In vi, this message translates to:
  /// **'Không phát được video. Kiểm tra mạng rồi thử lại.'**
  String get videoLoadFailed;

  /// No description provided for @videoSitePassRequired.
  ///
  /// In vi, this message translates to:
  /// **'Cần mở khoá gói đầy đủ của địa điểm này để xem video.'**
  String get videoSitePassRequired;

  /// No description provided for @audioViewArtifact.
  ///
  /// In vi, this message translates to:
  /// **'Xem chi tiết hiện vật'**
  String get audioViewArtifact;

  /// No description provided for @audioNoRecording.
  ///
  /// In vi, this message translates to:
  /// **'Hiện vật này chưa có bản thuyết minh.'**
  String get audioNoRecording;

  /// No description provided for @audioSitePassRequired.
  ///
  /// In vi, this message translates to:
  /// **'Cần mở khoá gói đầy đủ của địa điểm này để nghe thuyết minh.'**
  String get audioSitePassRequired;

  /// No description provided for @audioLoading.
  ///
  /// In vi, this message translates to:
  /// **'Đang tải bản thuyết minh…'**
  String get audioLoading;

  /// No description provided for @audioLanguage.
  ///
  /// In vi, this message translates to:
  /// **'Ngôn ngữ thuyết minh'**
  String get audioLanguage;

  /// No description provided for @share.
  ///
  /// In vi, this message translates to:
  /// **'Chia sẻ'**
  String get share;

  /// No description provided for @audioTranscript.
  ///
  /// In vi, this message translates to:
  /// **'Nội dung thuyết minh'**
  String get audioTranscript;

  /// No description provided for @audioLinkCopied.
  ///
  /// In vi, this message translates to:
  /// **'Đã sao chép liên kết hiện vật'**
  String get audioLinkCopied;

  /// No description provided for @back.
  ///
  /// In vi, this message translates to:
  /// **'Quay lại'**
  String get back;

  /// No description provided for @newsUnavailable.
  ///
  /// In vi, this message translates to:
  /// **'Bài viết này không còn hoặc chưa có bản cho ngôn ngữ bạn chọn.'**
  String get newsUnavailable;

  /// No description provided for @newsLoadFailed.
  ///
  /// In vi, this message translates to:
  /// **'Không tải được nội dung bài viết.'**
  String get newsLoadFailed;

  /// No description provided for @newsEmpty.
  ///
  /// In vi, this message translates to:
  /// **'Bài viết chưa có nội dung.'**
  String get newsEmpty;

  /// No description provided for @reviewTagContentGood.
  ///
  /// In vi, this message translates to:
  /// **'Nội dung hấp dẫn'**
  String get reviewTagContentGood;

  /// No description provided for @reviewTagNarrationClear.
  ///
  /// In vi, this message translates to:
  /// **'Thuyết minh rõ ràng'**
  String get reviewTagNarrationClear;

  /// No description provided for @reviewTagWayfindingEasy.
  ///
  /// In vi, this message translates to:
  /// **'Dễ tìm vị trí'**
  String get reviewTagWayfindingEasy;

  /// No description provided for @reviewTagImagesGood.
  ///
  /// In vi, this message translates to:
  /// **'Hình ảnh đẹp'**
  String get reviewTagImagesGood;

  /// No description provided for @reviewTagLanguagesMissing.
  ///
  /// In vi, this message translates to:
  /// **'Cần thêm ngôn ngữ'**
  String get reviewTagLanguagesMissing;

  /// No description provided for @reviewTagAudioPoor.
  ///
  /// In vi, this message translates to:
  /// **'Âm thanh chưa tốt'**
  String get reviewTagAudioPoor;

  /// No description provided for @feedbackTitle.
  ///
  /// In vi, this message translates to:
  /// **'Đánh giá & phản hồi'**
  String get feedbackTitle;

  /// No description provided for @rating1.
  ///
  /// In vi, this message translates to:
  /// **'Rất tệ'**
  String get rating1;

  /// No description provided for @rating2.
  ///
  /// In vi, this message translates to:
  /// **'Chưa hài lòng'**
  String get rating2;

  /// No description provided for @rating3.
  ///
  /// In vi, this message translates to:
  /// **'Bình thường'**
  String get rating3;

  /// No description provided for @rating4.
  ///
  /// In vi, this message translates to:
  /// **'Hài lòng'**
  String get rating4;

  /// No description provided for @rating5.
  ///
  /// In vi, this message translates to:
  /// **'Tuyệt vời'**
  String get rating5;

  /// No description provided for @feedbackPickRating.
  ///
  /// In vi, this message translates to:
  /// **'Vui lòng chọn số sao đánh giá'**
  String get feedbackPickRating;

  /// No description provided for @feedbackThanks.
  ///
  /// In vi, this message translates to:
  /// **'Cảm ơn bạn! Phản hồi đã được gửi thành công.'**
  String get feedbackThanks;

  /// No description provided for @feedbackHowWasVisit.
  ///
  /// In vi, this message translates to:
  /// **'Trải nghiệm tham quan của bạn hôm nay thế nào?'**
  String get feedbackHowWasVisit;

  /// No description provided for @feedbackWhatImpressed.
  ///
  /// In vi, this message translates to:
  /// **'Điều gì khiến bạn ấn tượng?'**
  String get feedbackWhatImpressed;

  /// No description provided for @feedbackTellUsMore.
  ///
  /// In vi, this message translates to:
  /// **'Chia sẻ thêm với chúng tôi'**
  String get feedbackTellUsMore;

  /// No description provided for @feedbackHint.
  ///
  /// In vi, this message translates to:
  /// **'Cảm nhận, góp ý của bạn giúp chúng tôi phục vụ tốt hơn...'**
  String get feedbackHint;

  /// No description provided for @feedbackAttachPhoto.
  ///
  /// In vi, this message translates to:
  /// **'Đính kèm hình ảnh'**
  String get feedbackAttachPhoto;

  /// No description provided for @feedbackSend.
  ///
  /// In vi, this message translates to:
  /// **'Gửi phản hồi'**
  String get feedbackSend;

  /// No description provided for @reviewsLoadFailed.
  ///
  /// In vi, this message translates to:
  /// **'Chưa tải được danh sách đánh giá.'**
  String get reviewsLoadFailed;

  /// No description provided for @reviewsEmpty.
  ///
  /// In vi, this message translates to:
  /// **'Chưa có đánh giá nào. Hãy là người đầu tiên!'**
  String get reviewsEmpty;

  /// No description provided for @reviewsHeader.
  ///
  /// In vi, this message translates to:
  /// **'Đánh giá của khách tham quan ({count})'**
  String reviewsHeader(int count);

  /// No description provided for @qrNotOurs.
  ///
  /// In vi, this message translates to:
  /// **'Mã QR này không phải mã hiện vật của SmartHeritage.'**
  String get qrNotOurs;

  /// No description provided for @qrTorch.
  ///
  /// In vi, this message translates to:
  /// **'Đèn pin'**
  String get qrTorch;

  /// No description provided for @qrAimHint.
  ///
  /// In vi, this message translates to:
  /// **'Đưa mã QR trên bảng giới thiệu hiện vật vào khung'**
  String get qrAimHint;

  /// No description provided for @qrCameraDenied.
  ///
  /// In vi, this message translates to:
  /// **'Ứng dụng chưa được dùng camera. Hãy bật quyền Camera cho SmartHeritage trong Cài đặt của máy.'**
  String get qrCameraDenied;

  /// No description provided for @qrCameraFailed.
  ///
  /// In vi, this message translates to:
  /// **'Không mở được camera. Thử đóng màn này rồi mở lại.'**
  String get qrCameraFailed;

  /// No description provided for @beaconSearching.
  ///
  /// In vi, this message translates to:
  /// **'Đang dò beacon quanh bạn…'**
  String get beaconSearching;

  /// No description provided for @beaconTapToStart.
  ///
  /// In vi, this message translates to:
  /// **'Chạm để bắt đầu quét'**
  String get beaconTapToStart;

  /// No description provided for @beaconScanningHint.
  ///
  /// In vi, this message translates to:
  /// **'Hãy đứng gần hiện vật. Bắt được beacon là app tự giới thiệu hiện vật đó — bạn có thể rời trang này, app vẫn quét tiếp.'**
  String get beaconScanningHint;

  /// No description provided for @beaconIdleHint.
  ///
  /// In vi, this message translates to:
  /// **'App dùng Bluetooth để nhận tín hiệu beacon đặt cạnh hiện vật.'**
  String get beaconIdleHint;

  /// No description provided for @beaconStop.
  ///
  /// In vi, this message translates to:
  /// **'Tắt quét'**
  String get beaconStop;

  /// No description provided for @beaconTurnOff.
  ///
  /// In vi, this message translates to:
  /// **'Tắt quét beacon'**
  String get beaconTurnOff;

  /// No description provided for @beaconTurnOn.
  ///
  /// In vi, this message translates to:
  /// **'Bật quét beacon'**
  String get beaconTurnOn;

  /// No description provided for @beaconStartFailed.
  ///
  /// In vi, this message translates to:
  /// **'Không khởi động được bộ quét beacon ({detail}).'**
  String beaconStartFailed(String detail);

  /// No description provided for @beaconLocationServiceOff.
  ///
  /// In vi, this message translates to:
  /// **'Hãy bật Dịch vụ định vị trong Cài đặt để quét beacon.'**
  String get beaconLocationServiceOff;

  /// No description provided for @beaconLocationNeeded.
  ///
  /// In vi, this message translates to:
  /// **'Ứng dụng cần quyền vị trí để nhận tín hiệu beacon. Hãy bật trong Cài đặt.'**
  String get beaconLocationNeeded;

  /// No description provided for @beaconGpsOffAndroid.
  ///
  /// In vi, this message translates to:
  /// **'Hãy bật Dịch vụ vị trí (GPS) — Android cần nó để quét beacon.'**
  String get beaconGpsOffAndroid;

  /// No description provided for @beaconNotReady.
  ///
  /// In vi, this message translates to:
  /// **'Chưa khởi động được bộ quét beacon.'**
  String get beaconNotReady;

  /// No description provided for @bluetoothOff.
  ///
  /// In vi, this message translates to:
  /// **'Hãy bật Bluetooth để quét beacon.'**
  String get bluetoothOff;

  /// No description provided for @bluetoothUnauthorized.
  ///
  /// In vi, this message translates to:
  /// **'Ứng dụng chưa được phép dùng Bluetooth. Hãy bật trong Cài đặt.'**
  String get bluetoothUnauthorized;

  /// No description provided for @bluetoothUnsupported.
  ///
  /// In vi, this message translates to:
  /// **'Thiết bị này không hỗ trợ Bluetooth Low Energy.'**
  String get bluetoothUnsupported;

  /// No description provided for @bluetoothNotReady.
  ///
  /// In vi, this message translates to:
  /// **'Bluetooth chưa sẵn sàng. Hãy thử bật quét lại.'**
  String get bluetoothNotReady;

  /// No description provided for @beaconDetectedVia.
  ///
  /// In vi, this message translates to:
  /// **'Phát hiện qua iBeacon · cách bạn ~2m'**
  String get beaconDetectedVia;

  /// No description provided for @beaconLater.
  ///
  /// In vi, this message translates to:
  /// **'Để sau'**
  String get beaconLater;

  /// No description provided for @beaconExploreNow.
  ///
  /// In vi, this message translates to:
  /// **'Khám phá ngay'**
  String get beaconExploreNow;

  /// No description provided for @beaconAudioMuted.
  ///
  /// In vi, this message translates to:
  /// **'Thuyết minh đang tắt tiếng'**
  String get beaconAudioMuted;

  /// No description provided for @beaconAudioPlaying.
  ///
  /// In vi, this message translates to:
  /// **'Đang phát thuyết minh âm thanh'**
  String get beaconAudioPlaying;

  /// No description provided for @beaconAudioLogin.
  ///
  /// In vi, this message translates to:
  /// **'Đăng nhập để nghe thuyết minh'**
  String get beaconAudioLogin;

  /// No description provided for @beaconChoiceTitle.
  ///
  /// In vi, this message translates to:
  /// **'{count, plural, other{Có {count} hiện vật quanh đây}}'**
  String beaconChoiceTitle(int count);

  /// No description provided for @beaconChoiceMessage.
  ///
  /// In vi, this message translates to:
  /// **'Chọn hiện vật bạn muốn xem và nghe thuyết minh.'**
  String get beaconChoiceMessage;

  /// No description provided for @beaconChoiceHasAudio.
  ///
  /// In vi, this message translates to:
  /// **'Có thuyết minh'**
  String get beaconChoiceHasAudio;

  /// No description provided for @favTitle.
  ///
  /// In vi, this message translates to:
  /// **'Hiện vật yêu thích'**
  String get favTitle;

  /// No description provided for @favLoginTitle.
  ///
  /// In vi, this message translates to:
  /// **'Đăng nhập để lưu yêu thích'**
  String get favLoginTitle;

  /// No description provided for @favLoginMessage.
  ///
  /// In vi, this message translates to:
  /// **'Đăng nhập để lưu và đồng bộ các hiện vật\nyêu thích của bạn trên mọi thiết bị'**
  String get favLoginMessage;

  /// No description provided for @favEmptyTitle.
  ///
  /// In vi, this message translates to:
  /// **'Chưa có hiện vật yêu thích'**
  String get favEmptyTitle;

  /// No description provided for @favEmptyMessage.
  ///
  /// In vi, this message translates to:
  /// **'Nhấn ♥ trên hiện vật để lưu lại\nvà xem lại bất cứ lúc nào'**
  String get favEmptyMessage;

  /// No description provided for @loginOrRegister.
  ///
  /// In vi, this message translates to:
  /// **'Đăng nhập / Đăng ký'**
  String get loginOrRegister;

  /// No description provided for @historyTitle.
  ///
  /// In vi, this message translates to:
  /// **'Lịch sử tham quan'**
  String get historyTitle;

  /// No description provided for @historyDetectedAt.
  ///
  /// In vi, this message translates to:
  /// **'iBeacon phát hiện lúc {time}'**
  String historyDetectedAt(String time);

  /// No description provided for @historyClearTitle.
  ///
  /// In vi, this message translates to:
  /// **'Xoá lịch sử'**
  String get historyClearTitle;

  /// No description provided for @historyClearAccount.
  ///
  /// In vi, this message translates to:
  /// **'Xoá toàn bộ lịch sử tham quan của tài khoản này?'**
  String get historyClearAccount;

  /// No description provided for @historyClearDevice.
  ///
  /// In vi, this message translates to:
  /// **'Xoá toàn bộ lịch sử tham quan trên thiết bị này?'**
  String get historyClearDevice;

  /// No description provided for @cancel.
  ///
  /// In vi, this message translates to:
  /// **'Huỷ'**
  String get cancel;

  /// No description provided for @delete.
  ///
  /// In vi, this message translates to:
  /// **'Xoá'**
  String get delete;

  /// No description provided for @historyStatArtifacts.
  ///
  /// In vi, this message translates to:
  /// **'Hiện vật đã xem'**
  String get historyStatArtifacts;

  /// No description provided for @historyStatDays.
  ///
  /// In vi, this message translates to:
  /// **'Ngày tham quan'**
  String get historyStatDays;

  /// No description provided for @historyStatAreas.
  ///
  /// In vi, this message translates to:
  /// **'Khu đã ghé'**
  String get historyStatAreas;

  /// No description provided for @historyEmptyTitle.
  ///
  /// In vi, this message translates to:
  /// **'Chưa có lịch sử tham quan'**
  String get historyEmptyTitle;

  /// No description provided for @historyEmptyMessage.
  ///
  /// In vi, this message translates to:
  /// **'Khi bạn đến gần một hiện vật, iBeacon sẽ\ntự động ghi lại vào đây'**
  String get historyEmptyMessage;

  /// No description provided for @today.
  ///
  /// In vi, this message translates to:
  /// **'Hôm nay'**
  String get today;

  /// No description provided for @yesterday.
  ///
  /// In vi, this message translates to:
  /// **'Hôm qua'**
  String get yesterday;

  /// No description provided for @audioPlayFailed.
  ///
  /// In vi, this message translates to:
  /// **'Không phát được bản thuyết minh.'**
  String get audioPlayFailed;

  /// No description provided for @profileTitle.
  ///
  /// In vi, this message translates to:
  /// **'Tài khoản của tôi'**
  String get profileTitle;

  /// No description provided for @profileSectionPersonal.
  ///
  /// In vi, this message translates to:
  /// **'Cá nhân'**
  String get profileSectionPersonal;

  /// No description provided for @profileEdit.
  ///
  /// In vi, this message translates to:
  /// **'Chỉnh sửa thông tin cá nhân'**
  String get profileEdit;

  /// No description provided for @profileLanguage.
  ///
  /// In vi, this message translates to:
  /// **'Ngôn ngữ'**
  String get profileLanguage;

  /// No description provided for @profileSectionDevice.
  ///
  /// In vi, this message translates to:
  /// **'Thiết bị'**
  String get profileSectionDevice;

  /// No description provided for @profileSectionSupport.
  ///
  /// In vi, this message translates to:
  /// **'Hỗ trợ'**
  String get profileSectionSupport;

  /// No description provided for @profileRateSite.
  ///
  /// In vi, this message translates to:
  /// **'Đánh giá khu di tích'**
  String get profileRateSite;

  /// No description provided for @profileNotifications.
  ///
  /// In vi, this message translates to:
  /// **'Thông báo'**
  String get profileNotifications;

  /// No description provided for @profileHelpFaq.
  ///
  /// In vi, this message translates to:
  /// **'Trợ giúp & câu hỏi thường gặp'**
  String get profileHelpFaq;

  /// No description provided for @profileAbout.
  ///
  /// In vi, this message translates to:
  /// **'Về ứng dụng'**
  String get profileAbout;

  /// No description provided for @logout.
  ///
  /// In vi, this message translates to:
  /// **'Đăng xuất'**
  String get logout;

  /// No description provided for @profileBadge.
  ///
  /// In vi, this message translates to:
  /// **'Nhà thám hiểm di sản'**
  String get profileBadge;

  /// No description provided for @profileGuestTitle.
  ///
  /// In vi, this message translates to:
  /// **'Tham quan có tài khoản riêng'**
  String get profileGuestTitle;

  /// No description provided for @login.
  ///
  /// In vi, this message translates to:
  /// **'Đăng nhập'**
  String get login;

  /// No description provided for @register.
  ///
  /// In vi, this message translates to:
  /// **'Đăng ký'**
  String get register;

  /// No description provided for @profileBeaconScan.
  ///
  /// In vi, this message translates to:
  /// **'Quét iBeacon'**
  String get profileBeaconScan;

  /// No description provided for @profileScanOff.
  ///
  /// In vi, this message translates to:
  /// **'Đang tắt'**
  String get profileScanOff;

  /// No description provided for @logoutConfirm.
  ///
  /// In vi, this message translates to:
  /// **'Bạn có chắc chắn muốn đăng xuất khỏi ứng dụng?'**
  String get logoutConfirm;

  /// No description provided for @loggedOut.
  ///
  /// In vi, this message translates to:
  /// **'Đã đăng xuất'**
  String get loggedOut;

  /// No description provided for @editProfileSaved.
  ///
  /// In vi, this message translates to:
  /// **'Đã cập nhật thông tin cá nhân'**
  String get editProfileSaved;

  /// No description provided for @editProfileTitle.
  ///
  /// In vi, this message translates to:
  /// **'Chỉnh sửa thông tin'**
  String get editProfileTitle;

  /// No description provided for @fieldFullName.
  ///
  /// In vi, this message translates to:
  /// **'Họ và tên'**
  String get fieldFullName;

  /// No description provided for @fieldEmail.
  ///
  /// In vi, this message translates to:
  /// **'Email'**
  String get fieldEmail;

  /// No description provided for @fieldPhone.
  ///
  /// In vi, this message translates to:
  /// **'Số điện thoại'**
  String get fieldPhone;

  /// No description provided for @fieldGender.
  ///
  /// In vi, this message translates to:
  /// **'Giới tính'**
  String get fieldGender;

  /// No description provided for @genderMale.
  ///
  /// In vi, this message translates to:
  /// **'Nam'**
  String get genderMale;

  /// No description provided for @genderFemale.
  ///
  /// In vi, this message translates to:
  /// **'Nữ'**
  String get genderFemale;

  /// No description provided for @genderOther.
  ///
  /// In vi, this message translates to:
  /// **'Khác'**
  String get genderOther;

  /// No description provided for @saveChanges.
  ///
  /// In vi, this message translates to:
  /// **'Lưu thay đổi'**
  String get saveChanges;

  /// No description provided for @loginSuccess.
  ///
  /// In vi, this message translates to:
  /// **'Đăng nhập thành công'**
  String get loginSuccess;

  /// No description provided for @googleSignInFailed.
  ///
  /// In vi, this message translates to:
  /// **'Không đăng nhập được bằng Google. Vui lòng thử lại.'**
  String get googleSignInFailed;

  /// No description provided for @googleNoAccount.
  ///
  /// In vi, this message translates to:
  /// **'Thiết bị chưa có tài khoản Google nào. Hãy thêm tài khoản Google vào máy rồi đăng nhập lại.'**
  String get googleNoAccount;

  /// No description provided for @googleAddAccount.
  ///
  /// In vi, this message translates to:
  /// **'Thêm tài khoản Google'**
  String get googleAddAccount;

  /// No description provided for @googleAccountRejected.
  ///
  /// In vi, this message translates to:
  /// **'Tài khoản Google này không dùng được (email chưa xác minh hoặc tài khoản đã bị khoá).'**
  String get googleAccountRejected;

  /// No description provided for @googleLoginDisabled.
  ///
  /// In vi, this message translates to:
  /// **'Máy chủ chưa bật đăng nhập Google.'**
  String get googleLoginDisabled;

  /// No description provided for @loginWelcome.
  ///
  /// In vi, this message translates to:
  /// **'Chào mừng trở lại!'**
  String get loginWelcome;

  /// No description provided for @loginSubtitle.
  ///
  /// In vi, this message translates to:
  /// **'Đăng nhập để đồng bộ lịch sử tham quan\nvà cá nhân hoá trải nghiệm của bạn'**
  String get loginSubtitle;

  /// No description provided for @invalidEmail.
  ///
  /// In vi, this message translates to:
  /// **'Vui lòng nhập email hợp lệ'**
  String get invalidEmail;

  /// No description provided for @fieldPassword.
  ///
  /// In vi, this message translates to:
  /// **'Mật khẩu'**
  String get fieldPassword;

  /// No description provided for @passwordTooShort.
  ///
  /// In vi, this message translates to:
  /// **'Mật khẩu tối thiểu 8 ký tự'**
  String get passwordTooShort;

  /// No description provided for @forgotPassword.
  ///
  /// In vi, this message translates to:
  /// **'Quên mật khẩu?'**
  String get forgotPassword;

  /// No description provided for @orContinueWith.
  ///
  /// In vi, this message translates to:
  /// **'hoặc tiếp tục với'**
  String get orContinueWith;

  /// No description provided for @continueWithGoogle.
  ///
  /// In vi, this message translates to:
  /// **'Tiếp tục với Google'**
  String get continueWithGoogle;

  /// No description provided for @noAccount.
  ///
  /// In vi, this message translates to:
  /// **'Chưa có tài khoản? '**
  String get noAccount;

  /// No description provided for @registerNow.
  ///
  /// In vi, this message translates to:
  /// **'Đăng ký ngay'**
  String get registerNow;

  /// No description provided for @agreeTermsRequired.
  ///
  /// In vi, this message translates to:
  /// **'Vui lòng đồng ý với điều khoản sử dụng'**
  String get agreeTermsRequired;

  /// No description provided for @registerSuccess.
  ///
  /// In vi, this message translates to:
  /// **'Tạo tài khoản thành công'**
  String get registerSuccess;

  /// No description provided for @registerTitle.
  ///
  /// In vi, this message translates to:
  /// **'Tạo tài khoản'**
  String get registerTitle;

  /// No description provided for @registerSubtitle.
  ///
  /// In vi, this message translates to:
  /// **'Bắt đầu hành trình khám phá di sản cùng chúng tôi'**
  String get registerSubtitle;

  /// No description provided for @nameRequired.
  ///
  /// In vi, this message translates to:
  /// **'Vui lòng nhập họ tên'**
  String get nameRequired;

  /// No description provided for @invalidPhone.
  ///
  /// In vi, this message translates to:
  /// **'Số điện thoại không hợp lệ'**
  String get invalidPhone;

  /// No description provided for @agreePrefix.
  ///
  /// In vi, this message translates to:
  /// **'Tôi đồng ý với '**
  String get agreePrefix;

  /// No description provided for @termsOfUse.
  ///
  /// In vi, this message translates to:
  /// **'Điều khoản sử dụng'**
  String get termsOfUse;

  /// No description provided for @agreeAnd.
  ///
  /// In vi, this message translates to:
  /// **' và '**
  String get agreeAnd;

  /// No description provided for @privacyPolicy.
  ///
  /// In vi, this message translates to:
  /// **'Chính sách bảo mật'**
  String get privacyPolicy;

  /// No description provided for @haveAccount.
  ///
  /// In vi, this message translates to:
  /// **'Đã có tài khoản? '**
  String get haveAccount;

  /// No description provided for @guest.
  ///
  /// In vi, this message translates to:
  /// **'Khách'**
  String get guest;

  /// No description provided for @invalidServerData.
  ///
  /// In vi, this message translates to:
  /// **'Máy chủ trả về dữ liệu không hợp lệ.'**
  String get invalidServerData;

  /// No description provided for @serverTimeout.
  ///
  /// In vi, this message translates to:
  /// **'Máy chủ phản hồi quá lâu.'**
  String get serverTimeout;

  /// No description provided for @serverUnreachable.
  ///
  /// In vi, this message translates to:
  /// **'Không kết nối được máy chủ.'**
  String get serverUnreachable;

  /// No description provided for @error400.
  ///
  /// In vi, this message translates to:
  /// **'Dữ liệu gửi lên không hợp lệ.'**
  String get error400;

  /// No description provided for @error401.
  ///
  /// In vi, this message translates to:
  /// **'Phiên đăng nhập đã hết hạn.'**
  String get error401;

  /// No description provided for @error403.
  ///
  /// In vi, this message translates to:
  /// **'Bạn không có quyền thực hiện thao tác này.'**
  String get error403;

  /// No description provided for @error429Wait.
  ///
  /// In vi, this message translates to:
  /// **'Quá nhiều yêu cầu. Vui lòng thử lại sau {seconds} giây.'**
  String error429Wait(int seconds);

  /// No description provided for @error429.
  ///
  /// In vi, this message translates to:
  /// **'Quá nhiều yêu cầu. Vui lòng thử lại sau.'**
  String get error429;

  /// No description provided for @error404.
  ///
  /// In vi, this message translates to:
  /// **'Không tìm thấy dữ liệu.'**
  String get error404;

  /// No description provided for @errorServer.
  ///
  /// In vi, this message translates to:
  /// **'Máy chủ gặp sự cố ({status}).'**
  String errorServer(int status);

  /// No description provided for @helpGroup1.
  ///
  /// In vi, this message translates to:
  /// **'iBeacon & phát hiện hiện vật'**
  String get helpGroup1;

  /// No description provided for @helpGroup2.
  ///
  /// In vi, this message translates to:
  /// **'Thuyết minh âm thanh'**
  String get helpGroup2;

  /// No description provided for @helpGroup3.
  ///
  /// In vi, this message translates to:
  /// **'Tài khoản'**
  String get helpGroup3;

  /// No description provided for @helpGroup4.
  ///
  /// In vi, this message translates to:
  /// **'Bản đồ & vị trí'**
  String get helpGroup4;

  /// No description provided for @helpGroup5.
  ///
  /// In vi, this message translates to:
  /// **'Thông báo & phản hồi'**
  String get helpGroup5;

  /// No description provided for @helpQ1.
  ///
  /// In vi, this message translates to:
  /// **'iBeacon là gì và app dùng nó để làm gì?'**
  String get helpQ1;

  /// No description provided for @helpA1.
  ///
  /// In vi, this message translates to:
  /// **'Mỗi khu trưng bày được gắn một thiết bị iBeacon phát sóng Bluetooth tầm ngắn. Khi bạn đi tới gần, ứng dụng nhận được sóng và tự nhận ra bạn đang ở cạnh hiện vật nào, rồi mở phần giới thiệu tương ứng. Bạn không phải quét mã hay nhập số hiệu hiện vật.'**
  String get helpA1;

  /// No description provided for @helpQ2.
  ///
  /// In vi, this message translates to:
  /// **'Bật tính năng quét ở đâu?'**
  String get helpQ2;

  /// No description provided for @helpA2.
  ///
  /// In vi, this message translates to:
  /// **'Mở sidebar bằng nút menu ở góc trên bên trái trang Khám phá, rồi bật công tắc \"Quét iBeacon\". Công tắc này áp dụng cho toàn ứng dụng, tắt lúc nào cũng được.'**
  String get helpA2;

  /// No description provided for @helpQ3.
  ///
  /// In vi, this message translates to:
  /// **'Vì sao app không phát hiện được hiện vật nào?'**
  String get helpQ3;

  /// No description provided for @helpA3.
  ///
  /// In vi, this message translates to:
  /// **'Hãy kiểm tra theo thứ tự: đã bật công tắc \"Quét iBeacon\" trong sidebar chưa, Bluetooth của máy đã mở chưa, và ứng dụng đã được cấp quyền Bluetooth trong phần cài đặt của hệ điều hành chưa. Sóng iBeacon chỉ phủ vài mét, nên bạn cũng cần đứng gần khu trưng bày.'**
  String get helpA3;

  /// No description provided for @helpQ4.
  ///
  /// In vi, this message translates to:
  /// **'Quét iBeacon có tốn pin nhiều không?'**
  String get helpQ4;

  /// No description provided for @helpA4.
  ///
  /// In vi, this message translates to:
  /// **'iBeacon dùng Bluetooth Low Energy, tiêu thụ pin rất thấp so với GPS hay 4G. Dù vậy, nếu bạn đã tham quan xong thì nên tắt công tắc trong sidebar để tiết kiệm thêm.'**
  String get helpA4;

  /// No description provided for @helpQ5.
  ///
  /// In vi, this message translates to:
  /// **'Thuyết minh có tự phát không?'**
  String get helpQ5;

  /// No description provided for @helpA5.
  ///
  /// In vi, this message translates to:
  /// **'Có. Khi iBeacon phát hiện bạn ở gần một hiện vật, ứng dụng tự mở và phát thuyết minh của hiện vật đó, bạn không cần bấm gì. Nếu muốn nghe lại hoặc nghe hiện vật khác, vào trang chi tiết hiện vật và bấm \"Nghe thuyết minh âm thanh\" ở cuối tab Giới thiệu.'**
  String get helpA5;

  /// No description provided for @helpQ6.
  ///
  /// In vi, this message translates to:
  /// **'Làm sao tắt tiếng khi đang ở nơi cần yên lặng?'**
  String get helpQ6;

  /// No description provided for @helpA6.
  ///
  /// In vi, this message translates to:
  /// **'Bấm nút hình loa. Nút này có ở ba nơi: thanh phát nhỏ phía dưới màn hình, khung thông báo khi beacon phát hiện hiện vật, và trang nghe thuyết minh. Tắt tiếng chỉ làm im âm thanh, phần thuyết minh vẫn chạy và bạn vẫn đọc được nội dung chữ.'**
  String get helpA6;

  /// No description provided for @helpQ7.
  ///
  /// In vi, this message translates to:
  /// **'Đổi tốc độ đọc được không?'**
  String get helpQ7;

  /// No description provided for @helpA7.
  ///
  /// In vi, this message translates to:
  /// **'Được. Ở trang nghe thuyết minh, bấm nút tốc độ bên phải hàng điều khiển để chuyển lần lượt qua 0.75×, 1×, 1.25× và 1.5×.'**
  String get helpA7;

  /// No description provided for @helpQ8.
  ///
  /// In vi, this message translates to:
  /// **'Đổi ngôn ngữ thuyết minh ở đâu?'**
  String get helpQ8;

  /// No description provided for @helpA8.
  ///
  /// In vi, this message translates to:
  /// **'Có hai đường: nút hình chữ dịch ở trang nghe thuyết minh, hoặc vào Tài khoản của tôi → Ngôn ngữ. Sidebar cũng có mục Ngôn ngữ.'**
  String get helpA8;

  /// No description provided for @helpQ9.
  ///
  /// In vi, this message translates to:
  /// **'Đi ra xa hiện vật thì còn xem được nội dung không?'**
  String get helpQ9;

  /// No description provided for @helpA9.
  ///
  /// In vi, this message translates to:
  /// **'Còn. Nội dung đã tải sẽ tiếp tục xem được kể cả khi bạn ra ngoài vùng phủ sóng beacon, nên có thể đọc lại sau khi rời khu trưng bày.'**
  String get helpA9;

  /// No description provided for @helpQ10.
  ///
  /// In vi, this message translates to:
  /// **'Có bắt buộc đăng nhập mới dùng được không?'**
  String get helpQ10;

  /// No description provided for @helpA10.
  ///
  /// In vi, this message translates to:
  /// **'Không. Khách tham quan xem được toàn bộ hiện vật, bản đồ, thuyết minh và nhận thông báo mà không cần tài khoản.'**
  String get helpA10;

  /// No description provided for @helpQ11.
  ///
  /// In vi, this message translates to:
  /// **'Vậy đăng nhập để làm gì?'**
  String get helpQ11;

  /// No description provided for @helpA11.
  ///
  /// In vi, this message translates to:
  /// **'Để lưu danh sách hiện vật yêu thích và đồng bộ dữ liệu của bạn giữa các thiết bị. Lịch sử tham quan thì vẫn được lưu trên máy ngay cả khi bạn chưa đăng nhập.'**
  String get helpA11;

  /// No description provided for @helpQ12.
  ///
  /// In vi, this message translates to:
  /// **'Đăng nhập và đăng ký ở đâu?'**
  String get helpQ12;

  /// No description provided for @helpA12.
  ///
  /// In vi, this message translates to:
  /// **'Vào Tài khoản của tôi, dùng hai nút \"Đăng nhập\" và \"Đăng ký\" ở đầu trang. Sidebar cũng có lối vào tương tự.'**
  String get helpA12;

  /// No description provided for @helpQ13.
  ///
  /// In vi, this message translates to:
  /// **'Bản đồ trống, không thấy gì cả?'**
  String get helpQ13;

  /// No description provided for @helpA13.
  ///
  /// In vi, this message translates to:
  /// **'Bản đồ cần kết nối mạng để tải nền. Hãy kiểm tra Wi-Fi hoặc dữ liệu di động. Các ghim hiện vật vẫn hiện đúng vị trí dù nền bản đồ chưa tải xong.'**
  String get helpA13;

  /// No description provided for @helpQ14.
  ///
  /// In vi, this message translates to:
  /// **'Vì sao app xin quyền vị trí?'**
  String get helpQ14;

  /// No description provided for @helpA14.
  ///
  /// In vi, this message translates to:
  /// **'Chỉ để hiển thị chấm vị trí của bạn trên bản đồ khu di tích, giúp bạn biết mình đang ở đâu so với các hiện vật. Từ chối quyền này thì bản đồ và ghim hiện vật vẫn dùng bình thường.'**
  String get helpA14;

  /// No description provided for @helpQ15.
  ///
  /// In vi, this message translates to:
  /// **'Lọc hiện vật theo khu trưng bày được không?'**
  String get helpQ15;

  /// No description provided for @helpA15.
  ///
  /// In vi, this message translates to:
  /// **'Được. Ở tab Bản đồ có dải nút chọn khu vực phía trên; chọn một khu thì bản đồ chỉ hiện ghim của khu đó.'**
  String get helpA15;

  /// No description provided for @helpQ16.
  ///
  /// In vi, this message translates to:
  /// **'Xem lại thông báo đã nhận ở đâu?'**
  String get helpQ16;

  /// No description provided for @helpA16.
  ///
  /// In vi, this message translates to:
  /// **'Bấm nút hình chuông ở góc trên bên phải trang Khám phá. Con số đỏ trên chuông là số thông báo chưa đọc.'**
  String get helpA16;

  /// No description provided for @helpQ17.
  ///
  /// In vi, this message translates to:
  /// **'Tôi muốn đánh giá một hiện vật hoặc góp ý về khu di tích.'**
  String get helpQ17;

  /// No description provided for @helpA17.
  ///
  /// In vi, this message translates to:
  /// **'Với từng hiện vật: mở trang chi tiết rồi vào tab \"Đánh giá\". Với góp ý chung về khu di tích: vào Tài khoản của tôi → Đánh giá khu di tích.'**
  String get helpA17;

  /// No description provided for @helpTitle.
  ///
  /// In vi, this message translates to:
  /// **'Trợ giúp & FAQ'**
  String get helpTitle;

  /// No description provided for @helpStillStuck.
  ///
  /// In vi, this message translates to:
  /// **'Vẫn chưa tìm được câu trả lời?'**
  String get helpStillStuck;

  /// No description provided for @helpContactText.
  ///
  /// In vi, this message translates to:
  /// **'Liên hệ ban quản lý khu di tích, hoặc gửi phản hồi trực tiếp trong ứng dụng.'**
  String get helpContactText;

  /// No description provided for @helpEmailCopied.
  ///
  /// In vi, this message translates to:
  /// **'Đã sao chép email hỗ trợ'**
  String get helpEmailCopied;

  /// No description provided for @helpPhoneCopied.
  ///
  /// In vi, this message translates to:
  /// **'Đã sao chép số hỗ trợ'**
  String get helpPhoneCopied;

  /// No description provided for @completePhoneTitle.
  ///
  /// In vi, this message translates to:
  /// **'Thêm số điện thoại'**
  String get completePhoneTitle;

  /// No description provided for @completePhoneSubtitle.
  ///
  /// In vi, this message translates to:
  /// **'Tài khoản Google chưa có số điện thoại. Vui lòng nhập số điện thoại để hoàn tất đăng nhập.'**
  String get completePhoneSubtitle;

  /// No description provided for @completePhoneSubmit.
  ///
  /// In vi, this message translates to:
  /// **'Hoàn tất'**
  String get completePhoneSubmit;

  /// No description provided for @completePhoneUseOtherAccount.
  ///
  /// In vi, this message translates to:
  /// **'Dùng tài khoản khác'**
  String get completePhoneUseOtherAccount;

  /// No description provided for @forgotTitle.
  ///
  /// In vi, this message translates to:
  /// **'Quên mật khẩu'**
  String get forgotTitle;

  /// No description provided for @forgotEmailSubtitle.
  ///
  /// In vi, this message translates to:
  /// **'Nhập email tài khoản của bạn, chúng tôi sẽ gửi mã xác nhận 6 số để đặt lại mật khẩu.'**
  String get forgotEmailSubtitle;

  /// No description provided for @forgotSendCode.
  ///
  /// In vi, this message translates to:
  /// **'Gửi mã'**
  String get forgotSendCode;

  /// No description provided for @forgotCodeTitle.
  ///
  /// In vi, this message translates to:
  /// **'Nhập mã xác nhận'**
  String get forgotCodeTitle;

  /// No description provided for @forgotCodeSubtitle.
  ///
  /// In vi, this message translates to:
  /// **'Nếu {email} đã đăng ký, mã 6 số vừa được gửi tới hộp thư. Mã có hiệu lực 15 phút.'**
  String forgotCodeSubtitle(String email);

  /// No description provided for @fieldResetCode.
  ///
  /// In vi, this message translates to:
  /// **'Mã 6 số'**
  String get fieldResetCode;

  /// No description provided for @invalidResetCode.
  ///
  /// In vi, this message translates to:
  /// **'Mã gồm 6 chữ số'**
  String get invalidResetCode;

  /// No description provided for @forgotContinue.
  ///
  /// In vi, this message translates to:
  /// **'Tiếp tục'**
  String get forgotContinue;

  /// No description provided for @forgotResend.
  ///
  /// In vi, this message translates to:
  /// **'Gửi lại mã'**
  String get forgotResend;

  /// No description provided for @forgotResendIn.
  ///
  /// In vi, this message translates to:
  /// **'Gửi lại mã sau {seconds} giây'**
  String forgotResendIn(int seconds);

  /// No description provided for @forgotChangeEmail.
  ///
  /// In vi, this message translates to:
  /// **'Đổi email'**
  String get forgotChangeEmail;

  /// No description provided for @forgotCodeResent.
  ///
  /// In vi, this message translates to:
  /// **'Đã gửi lại mã, hãy kiểm tra hộp thư'**
  String get forgotCodeResent;

  /// No description provided for @forgotNewPasswordTitle.
  ///
  /// In vi, this message translates to:
  /// **'Đặt mật khẩu mới'**
  String get forgotNewPasswordTitle;

  /// No description provided for @forgotNewPasswordSubtitle.
  ///
  /// In vi, this message translates to:
  /// **'Mật khẩu mới tối thiểu 8 ký tự. Sau khi đổi, mọi thiết bị đang đăng nhập tài khoản này sẽ bị đăng xuất.'**
  String get forgotNewPasswordSubtitle;

  /// No description provided for @fieldNewPassword.
  ///
  /// In vi, this message translates to:
  /// **'Mật khẩu mới'**
  String get fieldNewPassword;

  /// No description provided for @fieldConfirmPassword.
  ///
  /// In vi, this message translates to:
  /// **'Nhập lại mật khẩu mới'**
  String get fieldConfirmPassword;

  /// No description provided for @passwordMismatch.
  ///
  /// In vi, this message translates to:
  /// **'Mật khẩu nhập lại không khớp'**
  String get passwordMismatch;

  /// No description provided for @passwordTooLong.
  ///
  /// In vi, this message translates to:
  /// **'Mật khẩu tối đa 72 ký tự'**
  String get passwordTooLong;

  /// No description provided for @forgotSubmit.
  ///
  /// In vi, this message translates to:
  /// **'Đổi mật khẩu'**
  String get forgotSubmit;

  /// No description provided for @resetCodeRejected.
  ///
  /// In vi, this message translates to:
  /// **'Mã không đúng hoặc đã hết hạn. Hãy kiểm tra lại hoặc gửi mã mới.'**
  String get resetCodeRejected;

  /// No description provided for @passwordResetDone.
  ///
  /// In vi, this message translates to:
  /// **'Đã đổi mật khẩu. Hãy đăng nhập bằng mật khẩu mới.'**
  String get passwordResetDone;

  /// No description provided for @visitorTransferTitle.
  ///
  /// In vi, this message translates to:
  /// **'Chuyển đăng nhập sang thiết bị này?'**
  String get visitorTransferTitle;

  /// No description provided for @visitorTransferInfo.
  ///
  /// In vi, this message translates to:
  /// **'Tài khoản đang được dùng trên thiết bị khác. Nhập mã 6 chữ số gửi đến email của bạn để đăng nhập tại đây. Thiết bị cũ sẽ bị đăng xuất sau khi xác nhận.'**
  String get visitorTransferInfo;

  /// No description provided for @visitorTransferConfirm.
  ///
  /// In vi, this message translates to:
  /// **'Xác nhận chuyển'**
  String get visitorTransferConfirm;

  /// No description provided for @visitorTransferRetry.
  ///
  /// In vi, this message translates to:
  /// **'Thử đăng nhập lại'**
  String get visitorTransferRetry;

  /// No description provided for @visitorTransferCodeRejected.
  ///
  /// In vi, this message translates to:
  /// **'Mã không đúng hoặc đã hết hạn. Hãy kiểm tra mã hoặc thử đăng nhập lại.'**
  String get visitorTransferCodeRejected;

  /// No description provided for @visitorTransferRateLimited.
  ///
  /// In vi, this message translates to:
  /// **'Bạn đã thử quá nhiều lần. Vui lòng chờ rồi thử lại.'**
  String get visitorTransferRateLimited;

  /// No description provided for @visitorTransferFailed.
  ///
  /// In vi, this message translates to:
  /// **'Không thể chuyển đăng nhập lúc này. Vui lòng thử lại.'**
  String get visitorTransferFailed;

  /// No description provided for @ticketTitle.
  ///
  /// In vi, this message translates to:
  /// **'Mở khoá đầy đủ'**
  String get ticketTitle;

  /// No description provided for @ticketNoAreas.
  ///
  /// In vi, this message translates to:
  /// **'Chưa có địa điểm nào.'**
  String get ticketNoAreas;

  /// No description provided for @ticketFreeShort.
  ///
  /// In vi, this message translates to:
  /// **'Miễn phí'**
  String get ticketFreeShort;

  /// No description provided for @ticketOwnedShort.
  ///
  /// In vi, this message translates to:
  /// **'Đã mở khoá'**
  String get ticketOwnedShort;

  /// No description provided for @ticketFreeArea.
  ///
  /// In vi, this message translates to:
  /// **'Địa điểm này miễn phí — bạn dùng được đầy đủ tính năng mà không cần nâng cấp.'**
  String get ticketFreeArea;

  /// No description provided for @ticketPayButton.
  ///
  /// In vi, this message translates to:
  /// **'Thanh toán {price}'**
  String ticketPayButton(String price);

  /// No description provided for @ticketPayHint.
  ///
  /// In vi, this message translates to:
  /// **'Trang thanh toán Pay2S mở ngay trong ứng dụng. Sau khi thanh toán, gói đầy đủ sẽ tự động được mở khoá.'**
  String get ticketPayHint;

  /// No description provided for @ticketWaitingTitle.
  ///
  /// In vi, this message translates to:
  /// **'Đang chờ thanh toán'**
  String get ticketWaitingTitle;

  /// No description provided for @ticketWaitingBody.
  ///
  /// In vi, this message translates to:
  /// **'Hoàn tất thanh toán trên trang Pay2S. Gói đầy đủ sẽ được mở khoá ngay khi hệ thống nhận được tiền.'**
  String get ticketWaitingBody;

  /// No description provided for @ticketOpenPayment.
  ///
  /// In vi, this message translates to:
  /// **'Mở trang thanh toán'**
  String get ticketOpenPayment;

  /// No description provided for @ticketCheckAgain.
  ///
  /// In vi, this message translates to:
  /// **'Tôi đã thanh toán — kiểm tra lại'**
  String get ticketCheckAgain;

  /// No description provided for @ticketStillPending.
  ///
  /// In vi, this message translates to:
  /// **'Chưa nhận được thanh toán. Nếu bạn vừa trả, vui lòng đợi thêm ít phút.'**
  String get ticketStillPending;

  /// No description provided for @ticketPaidSuccess.
  ///
  /// In vi, this message translates to:
  /// **'Thanh toán thành công — đã mở khoá gói đầy đủ'**
  String get ticketPaidSuccess;

  /// No description provided for @ticketCancelLink.
  ///
  /// In vi, this message translates to:
  /// **'Huỷ đơn thanh toán'**
  String get ticketCancelLink;

  /// No description provided for @ticketCancelLinkWarning.
  ///
  /// In vi, this message translates to:
  /// **'Chỉ huỷ nếu bạn chưa chuyển tiền. Sau khi Pay2S xác nhận, liên kết thanh toán này sẽ hết hiệu lực.'**
  String get ticketCancelLinkWarning;

  /// No description provided for @ticketOfferUnavailable.
  ///
  /// In vi, this message translates to:
  /// **'Chưa tải được giá vé tại'**
  String get ticketOfferUnavailable;

  /// No description provided for @ticketOrderCancelled.
  ///
  /// In vi, this message translates to:
  /// **'Đơn thanh toán đã bị huỷ. Bạn có thể nâng cấp lại.'**
  String get ticketOrderCancelled;

  /// No description provided for @ticketOrderStuck.
  ///
  /// In vi, this message translates to:
  /// **'Không tạo được trang thanh toán cho đơn của bạn. Hãy huỷ đơn này rồi tạo đơn mới.'**
  String get ticketOrderStuck;

  /// No description provided for @ticketCancelStuckOrder.
  ///
  /// In vi, this message translates to:
  /// **'Huỷ đơn treo và tạo đơn mới'**
  String get ticketCancelStuckOrder;

  /// No description provided for @ticketOpenPayFailed.
  ///
  /// In vi, this message translates to:
  /// **'Không mở được trang thanh toán'**
  String get ticketOpenPayFailed;

  /// No description provided for @ticketPayPageTitle.
  ///
  /// In vi, this message translates to:
  /// **'Thanh toán'**
  String get ticketPayPageTitle;

  /// No description provided for @ticketOpenInBrowser.
  ///
  /// In vi, this message translates to:
  /// **'Mở bằng trình duyệt'**
  String get ticketOpenInBrowser;

  /// No description provided for @ticketPayPageError.
  ///
  /// In vi, this message translates to:
  /// **'Không tải được trang thanh toán.'**
  String get ticketPayPageError;

  /// No description provided for @ticketOpenBankAppFailed.
  ///
  /// In vi, this message translates to:
  /// **'Không mở được ứng dụng ngân hàng. Bạn có thể quét mã QR trên trang bằng ứng dụng ngân hàng.'**
  String get ticketOpenBankAppFailed;

  /// No description provided for @ticketOwnedTitle.
  ///
  /// In vi, this message translates to:
  /// **'Bạn đã có gói đầy đủ'**
  String get ticketOwnedTitle;

  /// No description provided for @ticketOwnedBody.
  ///
  /// In vi, this message translates to:
  /// **'Gói đầy đủ gắn với tài khoản của bạn — chỉ cần đăng nhập ứng dụng là dùng được.'**
  String get ticketOwnedBody;

  /// No description provided for @ticketActivatedAt.
  ///
  /// In vi, this message translates to:
  /// **'Kích hoạt lúc {date}'**
  String ticketActivatedAt(String date);

  /// No description provided for @ticketExpiresAt.
  ///
  /// In vi, this message translates to:
  /// **'Hết hạn lúc {date}'**
  String ticketExpiresAt(String date);

  /// No description provided for @ticketNoExpiry.
  ///
  /// In vi, this message translates to:
  /// **'Không có hạn sử dụng'**
  String get ticketNoExpiry;

  /// No description provided for @ticketOnlineDisabled.
  ///
  /// In vi, this message translates to:
  /// **'Địa điểm này chưa mở thanh toán trực tuyến cho gói đầy đủ. Vui lòng liên hệ bộ phận hỗ trợ.'**
  String get ticketOnlineDisabled;

  /// No description provided for @ticketAlreadyOwned.
  ///
  /// In vi, this message translates to:
  /// **'Bạn đã có gói đầy đủ cho địa điểm này'**
  String get ticketAlreadyOwned;

  /// No description provided for @ticketNoPackage.
  ///
  /// In vi, this message translates to:
  /// **'Địa điểm này chưa có gói đầy đủ'**
  String get ticketNoPackage;

  /// No description provided for @ticketGatewayError.
  ///
  /// In vi, this message translates to:
  /// **'Cổng thanh toán đang gặp sự cố. Vui lòng thử lại sau.'**
  String get ticketGatewayError;

  /// No description provided for @mapBuyTicket.
  ///
  /// In vi, this message translates to:
  /// **'Mở khoá đầy đủ · {price}'**
  String mapBuyTicket(String price);

  /// No description provided for @ticketRequiredTitle.
  ///
  /// In vi, this message translates to:
  /// **'Tính năng này cần gói đầy đủ'**
  String get ticketRequiredTitle;

  /// No description provided for @ticketRequiredMessage.
  ///
  /// In vi, this message translates to:
  /// **'Bạn đang ở gần một hiện vật của địa điểm có gói đầy đủ. Mở khoá để nghe thuyết minh và xem thông tin hiện vật khi quét.'**
  String get ticketRequiredMessage;

  /// No description provided for @ticketRequiredBuy.
  ///
  /// In vi, this message translates to:
  /// **'Mở khoá đầy đủ'**
  String get ticketRequiredBuy;

  /// No description provided for @artifactNotFound.
  ///
  /// In vi, this message translates to:
  /// **'Không tìm thấy hiện vật này. Có thể hiện vật đã bị gỡ hoặc chưa được công bố.'**
  String get artifactNotFound;

  /// No description provided for @catalogLoadFailed.
  ///
  /// In vi, this message translates to:
  /// **'Không tải được danh sách hiện vật.'**
  String get catalogLoadFailed;

  /// No description provided for @catalogEmpty.
  ///
  /// In vi, this message translates to:
  /// **'Chưa có hiện vật nào được công bố.'**
  String get catalogEmpty;

  /// No description provided for @catalogStale.
  ///
  /// In vi, this message translates to:
  /// **'Không cập nhật được danh sách — đang xem dữ liệu đã tải trước đó.'**
  String get catalogStale;

  /// No description provided for @homeSearchHint.
  ///
  /// In vi, this message translates to:
  /// **'Tìm kiếm hiện vật, khu trưng bày...'**
  String get homeSearchHint;

  /// No description provided for @homeSearchClear.
  ///
  /// In vi, this message translates to:
  /// **'Xoá tìm kiếm'**
  String get homeSearchClear;

  /// No description provided for @homeSearchResults.
  ///
  /// In vi, this message translates to:
  /// **'Kết quả tìm kiếm ({count})'**
  String homeSearchResults(int count);

  /// No description provided for @homeSearchNoResults.
  ///
  /// In vi, this message translates to:
  /// **'Không tìm thấy hiện vật'**
  String get homeSearchNoResults;

  /// No description provided for @homeSearchNoResultsHint.
  ///
  /// In vi, this message translates to:
  /// **'Không có kết quả nào cho \"{query}\".\nThử tên hiện vật, thời kỳ hoặc khu trưng bày.'**
  String homeSearchNoResultsHint(String query);

  /// No description provided for @qrChecking.
  ///
  /// In vi, this message translates to:
  /// **'Đang kiểm tra mã QR…'**
  String get qrChecking;

  /// No description provided for @qrNotFound.
  ///
  /// In vi, this message translates to:
  /// **'Mã QR này trỏ tới hiện vật không tồn tại hoặc chưa được công bố.'**
  String get qrNotFound;

  /// No description provided for @qrNetworkError.
  ///
  /// In vi, this message translates to:
  /// **'Không kết nối được máy chủ để kiểm tra mã QR. Kiểm tra mạng rồi thử lại.'**
  String get qrNetworkError;

  /// No description provided for @qrServerError.
  ///
  /// In vi, this message translates to:
  /// **'Máy chủ đang gặp sự cố, chưa kiểm tra được mã QR. Vui lòng thử lại.'**
  String get qrServerError;

  /// No description provided for @qrScanAgain.
  ///
  /// In vi, this message translates to:
  /// **'Quét mã khác'**
  String get qrScanAgain;

  /// No description provided for @indoorNavTitle.
  ///
  /// In vi, this message translates to:
  /// **'Chỉ đường tới {name}'**
  String indoorNavTitle(String name);

  /// No description provided for @indoorNavLoading.
  ///
  /// In vi, this message translates to:
  /// **'Đang tải chỉ đường…'**
  String get indoorNavLoading;

  /// No description provided for @indoorNavUnavailable.
  ///
  /// In vi, this message translates to:
  /// **'Điểm tham quan này chưa có chỉ đường trong nhà.'**
  String get indoorNavUnavailable;

  /// No description provided for @indoorNavDestinationUnavailable.
  ///
  /// In vi, this message translates to:
  /// **'Chưa có chỉ đường cho hiện vật này.'**
  String get indoorNavDestinationUnavailable;

  /// No description provided for @indoorNavNoRoute.
  ///
  /// In vi, this message translates to:
  /// **'Không tìm được lối đi từ điểm bắt đầu tới hiện vật. Hãy chọn điểm bắt đầu khác.'**
  String get indoorNavNoRoute;

  /// No description provided for @indoorNavInvalidStart.
  ///
  /// In vi, this message translates to:
  /// **'Điểm bắt đầu này không dùng được với sơ đồ hiện tại. Hãy chọn lại.'**
  String get indoorNavInvalidStart;

  /// No description provided for @indoorNavSitePassRequired.
  ///
  /// In vi, this message translates to:
  /// **'Cần mở khoá gói đầy đủ của địa điểm này để dùng chỉ đường.'**
  String get indoorNavSitePassRequired;

  /// No description provided for @indoorNavAuthRequired.
  ///
  /// In vi, this message translates to:
  /// **'Phiên đăng nhập đã hết. Hãy đăng nhập lại để dùng chỉ đường.'**
  String get indoorNavAuthRequired;

  /// No description provided for @indoorNavNetworkError.
  ///
  /// In vi, this message translates to:
  /// **'Không tải được chỉ đường từ máy chủ. Kiểm tra mạng rồi thử lại.'**
  String get indoorNavNetworkError;

  /// No description provided for @indoorNavPlanMismatch.
  ///
  /// In vi, this message translates to:
  /// **'Sơ đồ đã được cập nhật nên tuyến không còn khớp. Hãy tải lại.'**
  String get indoorNavPlanMismatch;

  /// No description provided for @indoorNavReload.
  ///
  /// In vi, this message translates to:
  /// **'Tải lại'**
  String get indoorNavReload;

  /// No description provided for @indoorNavChooseStart.
  ///
  /// In vi, this message translates to:
  /// **'Chọn điểm bắt đầu'**
  String get indoorNavChooseStart;

  /// No description provided for @indoorNavEntrance.
  ///
  /// In vi, this message translates to:
  /// **'Lối vào {index}'**
  String indoorNavEntrance(int index);

  /// No description provided for @indoorNavPickOnPlan.
  ///
  /// In vi, this message translates to:
  /// **'Chọn trên sơ đồ'**
  String get indoorNavPickOnPlan;

  /// No description provided for @indoorNavPickHint.
  ///
  /// In vi, this message translates to:
  /// **'Chạm vào lối đi gần chỗ bạn đứng trên sơ đồ.'**
  String get indoorNavPickHint;

  /// No description provided for @indoorNavPickTooFar.
  ///
  /// In vi, this message translates to:
  /// **'Hãy chạm gần lối đi hơn.'**
  String get indoorNavPickTooFar;

  /// No description provided for @indoorNavNoEntrances.
  ///
  /// In vi, this message translates to:
  /// **'Sơ đồ chưa khai báo lối vào.'**
  String get indoorNavNoEntrances;

  /// No description provided for @indoorNavBeaconDetected.
  ///
  /// In vi, this message translates to:
  /// **'Đã nhận diện gần mốc {name}'**
  String indoorNavBeaconDetected(String name);

  /// No description provided for @indoorNavUseAsStart.
  ///
  /// In vi, this message translates to:
  /// **'Dùng làm điểm bắt đầu'**
  String get indoorNavUseAsStart;

  /// No description provided for @indoorNavRecalculate.
  ///
  /// In vi, this message translates to:
  /// **'Tính lại tuyến'**
  String get indoorNavRecalculate;

  /// No description provided for @indoorNavDismiss.
  ///
  /// In vi, this message translates to:
  /// **'Bỏ qua'**
  String get indoorNavDismiss;

  /// No description provided for @indoorNavBeaconOff.
  ///
  /// In vi, this message translates to:
  /// **'Bật quét beacon để app gợi ý mốc gần bạn (không bắt buộc).'**
  String get indoorNavBeaconOff;

  /// No description provided for @indoorNavStartScan.
  ///
  /// In vi, this message translates to:
  /// **'Bật quét'**
  String get indoorNavStartScan;

  /// No description provided for @indoorNavBeaconWaiting.
  ///
  /// In vi, this message translates to:
  /// **'Đang dò mốc beacon gần bạn…'**
  String get indoorNavBeaconWaiting;

  /// No description provided for @indoorNavRouteSummary.
  ///
  /// In vi, this message translates to:
  /// **'Tuyến qua {nodes} điểm · {checkpoints} mốc beacon'**
  String indoorNavRouteSummary(int nodes, int checkpoints);

  /// No description provided for @indoorNavRouteNote.
  ///
  /// In vi, this message translates to:
  /// **'Tuyến vẽ theo sơ đồ, không phải chỉ dẫn từng bước.'**
  String get indoorNavRouteNote;

  /// No description provided for @indoorNavChangeStart.
  ///
  /// In vi, this message translates to:
  /// **'Đổi điểm bắt đầu'**
  String get indoorNavChangeStart;

  /// No description provided for @indoorNavCheckpointFallback.
  ///
  /// In vi, this message translates to:
  /// **'beacon'**
  String get indoorNavCheckpointFallback;

  /// No description provided for @indoorNavUnknownPlace.
  ///
  /// In vi, this message translates to:
  /// **'Không xác định được điểm tham quan của hiện vật này.'**
  String get indoorNavUnknownPlace;

  /// No description provided for @indoorNavStartLabel.
  ///
  /// In vi, this message translates to:
  /// **'Điểm bắt đầu'**
  String get indoorNavStartLabel;

  /// No description provided for @indoorNavDestinationLabel.
  ///
  /// In vi, this message translates to:
  /// **'Hiện vật'**
  String get indoorNavDestinationLabel;

  /// No description provided for @indoorNavStartFromNode.
  ///
  /// In vi, this message translates to:
  /// **'Điểm đã chọn trên sơ đồ'**
  String get indoorNavStartFromNode;

  /// No description provided for @indoorNavStartFromBeacon.
  ///
  /// In vi, this message translates to:
  /// **'Mốc {name}'**
  String indoorNavStartFromBeacon(String name);

  /// No description provided for @indoorNavLocation.
  ///
  /// In vi, this message translates to:
  /// **'Hiện vật ở khu vực {zone} · {floor}'**
  String indoorNavLocation(String zone, String floor);

  /// No description provided for @indoorNavLocationZone.
  ///
  /// In vi, this message translates to:
  /// **'Hiện vật ở khu vực {zone}'**
  String indoorNavLocationZone(String zone);

  /// No description provided for @openingHoursLine.
  ///
  /// In vi, this message translates to:
  /// **'Giờ mở cửa: {time} ({days})'**
  String openingHoursLine(String time, String days);

  /// No description provided for @openingHoursEveryDay.
  ///
  /// In vi, this message translates to:
  /// **'mọi ngày'**
  String get openingHoursEveryDay;

  /// No description provided for @openingHoursPassRule.
  ///
  /// In vi, this message translates to:
  /// **'Gói có hiệu lực đến giờ đóng cửa trong ngày. Mua ngoài giờ thì gói có hiệu lực từ lần mở cửa kế tiếp.'**
  String get openingHoursPassRule;

  /// No description provided for @directionsTitle.
  ///
  /// In vi, this message translates to:
  /// **'Chỉ đường'**
  String get directionsTitle;

  /// No description provided for @directionsEntryTitle.
  ///
  /// In vi, this message translates to:
  /// **'Chỉ đường tới hiện vật'**
  String get directionsEntryTitle;

  /// No description provided for @directionsEntrySubtitle.
  ///
  /// In vi, this message translates to:
  /// **'Chọn hiện vật để xem khu vực, tầng và đường đi'**
  String get directionsEntrySubtitle;

  /// No description provided for @directionsHint.
  ///
  /// In vi, this message translates to:
  /// **'Chọn hiện vật bạn muốn tới. Ứng dụng sẽ cho biết hiện vật ở khu vực nào, tầng nào và vẽ đường đi trên sơ đồ.'**
  String get directionsHint;

  /// No description provided for @directionsSearchHint.
  ///
  /// In vi, this message translates to:
  /// **'Tìm hiện vật, khu vực…'**
  String get directionsSearchHint;

  /// No description provided for @directionsEmpty.
  ///
  /// In vi, this message translates to:
  /// **'Chưa có hiện vật nào có vị trí để chỉ đường.'**
  String get directionsEmpty;

  /// No description provided for @directionsNoResults.
  ///
  /// In vi, this message translates to:
  /// **'Không tìm thấy hiện vật phù hợp.'**
  String get directionsNoResults;

  /// No description provided for @indoorNavLockTitle.
  ///
  /// In vi, this message translates to:
  /// **'Chỉ đường cần gói đầy đủ'**
  String get indoorNavLockTitle;

  /// No description provided for @indoorNavLockMessage.
  ///
  /// In vi, this message translates to:
  /// **'Mở khoá gói đầy đủ của địa điểm này để xem đường đi tới hiện vật trên sơ đồ.'**
  String get indoorNavLockMessage;

  /// No description provided for @chatTitle.
  ///
  /// In vi, this message translates to:
  /// **'Trợ lý ảo'**
  String get chatTitle;

  /// No description provided for @chatOpen.
  ///
  /// In vi, this message translates to:
  /// **'Hỏi trợ lý ảo'**
  String get chatOpen;

  /// No description provided for @chatSubtitle.
  ///
  /// In vi, this message translates to:
  /// **'Trả lời từ thông tin của bảo tàng'**
  String get chatSubtitle;

  /// No description provided for @chatAboutArtifact.
  ///
  /// In vi, this message translates to:
  /// **'Đang hỏi về {name}'**
  String chatAboutArtifact(String name);

  /// No description provided for @chatDefaultGreeting.
  ///
  /// In vi, this message translates to:
  /// **'Xin chào! Tôi có thể giúp gì cho chuyến tham quan của bạn?'**
  String get chatDefaultGreeting;

  /// No description provided for @chatInputHint.
  ///
  /// In vi, this message translates to:
  /// **'Nhập câu hỏi…'**
  String get chatInputHint;

  /// No description provided for @chatSend.
  ///
  /// In vi, this message translates to:
  /// **'Gửi'**
  String get chatSend;

  /// No description provided for @chatStop.
  ///
  /// In vi, this message translates to:
  /// **'Dừng trả lời'**
  String get chatStop;

  /// No description provided for @chatTyping.
  ///
  /// In vi, this message translates to:
  /// **'Trợ lý đang trả lời'**
  String get chatTyping;

  /// No description provided for @chatNewConversation.
  ///
  /// In vi, this message translates to:
  /// **'Cuộc trò chuyện mới'**
  String get chatNewConversation;

  /// No description provided for @chatHistory.
  ///
  /// In vi, this message translates to:
  /// **'Lịch sử trò chuyện'**
  String get chatHistory;

  /// No description provided for @chatHistoryEmpty.
  ///
  /// In vi, this message translates to:
  /// **'Bạn chưa có cuộc trò chuyện nào.'**
  String get chatHistoryEmpty;

  /// No description provided for @chatUntitled.
  ///
  /// In vi, this message translates to:
  /// **'Cuộc trò chuyện'**
  String get chatUntitled;

  /// No description provided for @chatDeleteConfirm.
  ///
  /// In vi, this message translates to:
  /// **'Xoá cuộc trò chuyện này? Bạn sẽ không xem lại được.'**
  String get chatDeleteConfirm;

  /// No description provided for @chatLoadFailed.
  ///
  /// In vi, this message translates to:
  /// **'Không tải được cuộc trò chuyện.'**
  String get chatLoadFailed;

  /// No description provided for @chatUnavailable.
  ///
  /// In vi, this message translates to:
  /// **'Trợ lý ảo đang tạm nghỉ. Vui lòng quay lại sau.'**
  String get chatUnavailable;

  /// No description provided for @chatQuotaExceeded.
  ///
  /// In vi, this message translates to:
  /// **'Bạn đã hỏi nhiều câu liên tiếp. Vui lòng thử lại sau ít phút.'**
  String get chatQuotaExceeded;

  /// No description provided for @chatBudgetExhausted.
  ///
  /// In vi, this message translates to:
  /// **'Trợ lý ảo đã hết lượt trả lời hôm nay. Vui lòng quay lại vào ngày mai.'**
  String get chatBudgetExhausted;

  /// No description provided for @chatAnswerRunning.
  ///
  /// In vi, this message translates to:
  /// **'Trợ lý đang trả lời câu trước, vui lòng đợi.'**
  String get chatAnswerRunning;

  /// No description provided for @chatAnswerFailed.
  ///
  /// In vi, this message translates to:
  /// **'Câu trả lời bị gián đoạn.'**
  String get chatAnswerFailed;

  /// No description provided for @chatAskAgain.
  ///
  /// In vi, this message translates to:
  /// **'Hỏi lại'**
  String get chatAskAgain;

  /// No description provided for @chatStopped.
  ///
  /// In vi, this message translates to:
  /// **'Đã dừng'**
  String get chatStopped;

  /// No description provided for @chatSources.
  ///
  /// In vi, this message translates to:
  /// **'Nguồn'**
  String get chatSources;

  /// No description provided for @chatHelpful.
  ///
  /// In vi, this message translates to:
  /// **'Hữu ích'**
  String get chatHelpful;

  /// No description provided for @chatNotHelpful.
  ///
  /// In vi, this message translates to:
  /// **'Chưa hữu ích'**
  String get chatNotHelpful;

  /// No description provided for @chatSourceArtifact.
  ///
  /// In vi, this message translates to:
  /// **'Hiện vật'**
  String get chatSourceArtifact;

  /// No description provided for @chatSourceAttraction.
  ///
  /// In vi, this message translates to:
  /// **'Khu vực'**
  String get chatSourceAttraction;

  /// No description provided for @chatSourceArea.
  ///
  /// In vi, this message translates to:
  /// **'Địa điểm'**
  String get chatSourceArea;

  /// No description provided for @chatSourceBlog.
  ///
  /// In vi, this message translates to:
  /// **'Bài viết'**
  String get chatSourceBlog;

  /// No description provided for @chatSourceFaq.
  ///
  /// In vi, this message translates to:
  /// **'Câu hỏi thường gặp'**
  String get chatSourceFaq;

  /// No description provided for @chatSourceDocument.
  ///
  /// In vi, this message translates to:
  /// **'Tài liệu'**
  String get chatSourceDocument;

  /// No description provided for @chatOpenArtifact.
  ///
  /// In vi, this message translates to:
  /// **'Xem hiện vật'**
  String get chatOpenArtifact;

  /// No description provided for @chatOpenNews.
  ///
  /// In vi, this message translates to:
  /// **'Đọc bài viết'**
  String get chatOpenNews;

  /// No description provided for @chatSuggestHours.
  ///
  /// In vi, this message translates to:
  /// **'Giờ mở cửa thế nào?'**
  String get chatSuggestHours;

  /// No description provided for @chatSuggestHighlights.
  ///
  /// In vi, this message translates to:
  /// **'Có hiện vật nào nổi bật?'**
  String get chatSuggestHighlights;

  /// No description provided for @chatSuggestTicket.
  ///
  /// In vi, this message translates to:
  /// **'Vé tham quan giá bao nhiêu?'**
  String get chatSuggestTicket;

  /// No description provided for @chatSuggestArtifactHistory.
  ///
  /// In vi, this message translates to:
  /// **'Hiện vật này có lịch sử ra sao?'**
  String get chatSuggestArtifactHistory;

  /// No description provided for @chatSuggestArtifactFact.
  ///
  /// In vi, this message translates to:
  /// **'Kể tôi nghe một điều thú vị về hiện vật này'**
  String get chatSuggestArtifactFact;

  /// No description provided for @chatLoginTitle.
  ///
  /// In vi, this message translates to:
  /// **'Đăng nhập để hỏi trợ lý ảo'**
  String get chatLoginTitle;

  /// No description provided for @chatLoginMessage.
  ///
  /// In vi, this message translates to:
  /// **'Trợ lý trả lời câu hỏi về hiện vật, khu vực và địa điểm bạn tham quan.'**
  String get chatLoginMessage;

  /// No description provided for @myTicketsTitle.
  ///
  /// In vi, this message translates to:
  /// **'Vé của tôi'**
  String get myTicketsTitle;

  /// No description provided for @myTicketsBuyNew.
  ///
  /// In vi, this message translates to:
  /// **'Mua vé'**
  String get myTicketsBuyNew;

  /// No description provided for @myTicketsChooseSiteTitle.
  ///
  /// In vi, this message translates to:
  /// **'Chọn địa điểm mua vé'**
  String get myTicketsChooseSiteTitle;

  /// No description provided for @myTicketsUpcomingSection.
  ///
  /// In vi, this message translates to:
  /// **'Sắp tới / đang dùng'**
  String get myTicketsUpcomingSection;

  /// No description provided for @myTicketsHistorySection.
  ///
  /// In vi, this message translates to:
  /// **'Lịch sử'**
  String get myTicketsHistorySection;

  /// No description provided for @myTicketsEmpty.
  ///
  /// In vi, this message translates to:
  /// **'Bạn chưa có vé tham quan nào.'**
  String get myTicketsEmpty;

  /// No description provided for @myTicketsEmptyUpcoming.
  ///
  /// In vi, this message translates to:
  /// **'Chưa có vé sắp tới hoặc đang sử dụng.'**
  String get myTicketsEmptyUpcoming;

  /// No description provided for @myTicketsEmptyHistory.
  ///
  /// In vi, this message translates to:
  /// **'Chưa có vé trong lịch sử.'**
  String get myTicketsEmptyHistory;

  /// No description provided for @ticketStatusNotActivated.
  ///
  /// In vi, this message translates to:
  /// **'Chưa kích hoạt'**
  String get ticketStatusNotActivated;

  /// No description provided for @ticketStatusActivated.
  ///
  /// In vi, this message translates to:
  /// **'Đã kích hoạt'**
  String get ticketStatusActivated;

  /// No description provided for @ticketStatusUsed.
  ///
  /// In vi, this message translates to:
  /// **'Đã sử dụng'**
  String get ticketStatusUsed;

  /// No description provided for @ticketStatusExpired.
  ///
  /// In vi, this message translates to:
  /// **'Hết hạn'**
  String get ticketStatusExpired;

  /// No description provided for @ticketStatusRefunded.
  ///
  /// In vi, this message translates to:
  /// **'Đã hoàn tiền'**
  String get ticketStatusRefunded;

  /// No description provided for @orderStatusPending.
  ///
  /// In vi, this message translates to:
  /// **'Chờ thanh toán'**
  String get orderStatusPending;

  /// No description provided for @orderStatusPaid.
  ///
  /// In vi, this message translates to:
  /// **'Đã thanh toán'**
  String get orderStatusPaid;

  /// No description provided for @orderStatusCancelled.
  ///
  /// In vi, this message translates to:
  /// **'Đã hủy'**
  String get orderStatusCancelled;

  /// No description provided for @orderStatusExpired.
  ///
  /// In vi, this message translates to:
  /// **'Hết hạn thanh toán'**
  String get orderStatusExpired;

  /// No description provided for @visitDayReasonPast.
  ///
  /// In vi, this message translates to:
  /// **'Ngày đã qua'**
  String get visitDayReasonPast;

  /// No description provided for @visitDayReasonAfterClosing.
  ///
  /// In vi, this message translates to:
  /// **'Hôm nay đã hết giờ mở cửa'**
  String get visitDayReasonAfterClosing;

  /// No description provided for @visitDayReasonTooFar.
  ///
  /// In vi, this message translates to:
  /// **'Chỉ đặt trước tối đa {maxAdvanceDays} ngày'**
  String visitDayReasonTooFar(int maxAdvanceDays);

  /// No description provided for @visitDayReasonClosedWeekday.
  ///
  /// In vi, this message translates to:
  /// **'Địa điểm không mở cửa ngày này'**
  String get visitDayReasonClosedWeekday;

  /// No description provided for @visitDayReasonClosedDateWithNote.
  ///
  /// In vi, this message translates to:
  /// **'Địa điểm đóng cửa: {note}'**
  String visitDayReasonClosedDateWithNote(String note);

  /// No description provided for @visitDayReasonClosedDate.
  ///
  /// In vi, this message translates to:
  /// **'Địa điểm đóng cửa ngày này'**
  String get visitDayReasonClosedDate;

  /// No description provided for @visitDayReasonNoOpeningHours.
  ///
  /// In vi, this message translates to:
  /// **'Địa điểm chưa mở bán vé'**
  String get visitDayReasonNoOpeningHours;

  /// No description provided for @ticketSelectVisitDate.
  ///
  /// In vi, this message translates to:
  /// **'Chọn ngày đi'**
  String get ticketSelectVisitDate;

  /// No description provided for @ticketContinueConfirm.
  ///
  /// In vi, this message translates to:
  /// **'Tiếp tục'**
  String get ticketContinueConfirm;

  /// No description provided for @ticketConfirmTitle.
  ///
  /// In vi, this message translates to:
  /// **'Xác nhận mua vé'**
  String get ticketConfirmTitle;

  /// No description provided for @ticketConfirmChangeDate.
  ///
  /// In vi, this message translates to:
  /// **'Đổi ngày đi'**
  String get ticketConfirmChangeDate;

  /// No description provided for @ticketFieldSite.
  ///
  /// In vi, this message translates to:
  /// **'Địa điểm'**
  String get ticketFieldSite;

  /// No description provided for @ticketFieldPackage.
  ///
  /// In vi, this message translates to:
  /// **'Gói vé'**
  String get ticketFieldPackage;

  /// No description provided for @ticketFieldPrice.
  ///
  /// In vi, this message translates to:
  /// **'Giá vé'**
  String get ticketFieldPrice;

  /// No description provided for @ticketFieldVisitDate.
  ///
  /// In vi, this message translates to:
  /// **'Ngày đi'**
  String get ticketFieldVisitDate;

  /// No description provided for @ticketFieldValidityWindow.
  ///
  /// In vi, this message translates to:
  /// **'Khung hiệu lực'**
  String get ticketFieldValidityWindow;

  /// No description provided for @ticketNoChangeNoRefundNotice.
  ///
  /// In vi, this message translates to:
  /// **'Vé chỉ có hiệu lực đúng ngày đã chọn, không đổi ngày, không hoàn tiền.'**
  String get ticketNoChangeNoRefundNotice;

  /// No description provided for @ticketAlreadyExistsForDate.
  ///
  /// In vi, this message translates to:
  /// **'Bạn đã có vé cho {area} ngày {date}'**
  String ticketAlreadyExistsForDate(String area, String date);

  /// No description provided for @ticketViewMyTickets.
  ///
  /// In vi, this message translates to:
  /// **'Xem vé'**
  String get ticketViewMyTickets;

  /// No description provided for @ticketOrderExpiredMessage.
  ///
  /// In vi, this message translates to:
  /// **'Đơn đã hết hạn thanh toán'**
  String get ticketOrderExpiredMessage;

  /// No description provided for @ticketNoAvailableDays.
  ///
  /// In vi, this message translates to:
  /// **'Hiện không có ngày mở bán hợp lệ cho địa điểm này.'**
  String get ticketNoAvailableDays;

  /// No description provided for @ticketValidUntilToday.
  ///
  /// In vi, this message translates to:
  /// **'Hiệu lực đến {time} hôm nay'**
  String ticketValidUntilToday(String time);

  /// No description provided for @ticketActivateButton.
  ///
  /// In vi, this message translates to:
  /// **'Kích hoạt'**
  String get ticketActivateButton;

  /// No description provided for @ticketActivateDialogTitle.
  ///
  /// In vi, this message translates to:
  /// **'Kích hoạt vé tham quan'**
  String get ticketActivateDialogTitle;

  /// No description provided for @ticketActivateDialogBody.
  ///
  /// In vi, this message translates to:
  /// **'Bắt đầu lượt tham quan {area}? Vé có hiệu lực đến {closeTime} hôm nay.'**
  String ticketActivateDialogBody(String area, String closeTime);

  /// No description provided for @ticketClosingSoonWarning.
  ///
  /// In vi, this message translates to:
  /// **'Địa điểm sắp đóng cửa, vé sẽ hết lượt lúc {closeTime}.'**
  String ticketClosingSoonWarning(String closeTime);

  /// No description provided for @ticketActivateLater.
  ///
  /// In vi, this message translates to:
  /// **'Để sau'**
  String get ticketActivateLater;

  /// No description provided for @ticketActivatedSuccess.
  ///
  /// In vi, this message translates to:
  /// **'Đã kích hoạt vé tham quan {area}.'**
  String ticketActivatedSuccess(String area);

  /// No description provided for @ticketActivationTooEarly.
  ///
  /// In vi, this message translates to:
  /// **'Vé của bạn có hiệu lực ngày {date}. Hôm nay chưa thể kích hoạt.'**
  String ticketActivationTooEarly(String date);

  /// No description provided for @ticketActivationExpired.
  ///
  /// In vi, this message translates to:
  /// **'Vé đã hết hạn vào ngày {date}.'**
  String ticketActivationExpired(String date);

  /// No description provided for @ticketOutsideOpeningHours.
  ///
  /// In vi, this message translates to:
  /// **'{area} mở cửa từ {openTime} đến {closeTime}.'**
  String ticketOutsideOpeningHours(
    String area,
    String openTime,
    String closeTime,
  );

  /// No description provided for @ticketOutsideOpeningHoursGeneric.
  ///
  /// In vi, this message translates to:
  /// **'Đang ngoài giờ mở cửa của địa điểm.'**
  String get ticketOutsideOpeningHoursGeneric;

  /// No description provided for @ticketWrongSite.
  ///
  /// In vi, this message translates to:
  /// **'Vé này dùng cho {otherArea}.'**
  String ticketWrongSite(String otherArea);

  /// No description provided for @ticketWrongSiteFallbackArea.
  ///
  /// In vi, this message translates to:
  /// **'địa điểm khác'**
  String get ticketWrongSiteFallbackArea;

  /// No description provided for @ticketNotActivatable.
  ///
  /// In vi, this message translates to:
  /// **'Vé không ở trạng thái có thể kích hoạt.'**
  String get ticketNotActivatable;

  /// No description provided for @ticketBeaconInvalid.
  ///
  /// In vi, this message translates to:
  /// **'Không xác minh được thiết bị beacon của địa điểm. Vui lòng thử lại hoặc dùng nút Kích hoạt trên ứng dụng.'**
  String get ticketBeaconInvalid;

  /// No description provided for @calendarMonthYear.
  ///
  /// In vi, this message translates to:
  /// **'Tháng {month}/{year}'**
  String calendarMonthYear(int month, int year);

  /// No description provided for @tourProgressCount.
  ///
  /// In vi, this message translates to:
  /// **'Bạn đã xem {visited}/{total} điểm nổi bật'**
  String tourProgressCount(int visited, int total);

  /// No description provided for @tourProgressCompleted.
  ///
  /// In vi, this message translates to:
  /// **'Bạn đã xem hết các điểm nổi bật'**
  String get tourProgressCompleted;

  /// No description provided for @tourHighlightsSheetTitle.
  ///
  /// In vi, this message translates to:
  /// **'Điểm nổi bật'**
  String get tourHighlightsSheetTitle;

  /// No description provided for @tourHighlightsSheetSubtitle.
  ///
  /// In vi, this message translates to:
  /// **'Đã xem {visited}/{total}'**
  String tourHighlightsSheetSubtitle(int visited, int total);

  /// No description provided for @tourNearbySingle.
  ///
  /// In vi, this message translates to:
  /// **'Bạn đang ở gần {name}'**
  String tourNearbySingle(String name);

  /// No description provided for @tourNearbyZone.
  ///
  /// In vi, this message translates to:
  /// **'Bạn đang ở khu vực {beacon} · {count} hiện vật'**
  String tourNearbyZone(String beacon, int count);

  /// No description provided for @tourNearbyZoneBanner.
  ///
  /// In vi, this message translates to:
  /// **'Bạn đang ở khu vực {beacon}'**
  String tourNearbyZoneBanner(String beacon);

  /// No description provided for @tourReplayAudio.
  ///
  /// In vi, this message translates to:
  /// **'Nghe lại'**
  String get tourReplayAudio;

  /// No description provided for @tourViewChoices.
  ///
  /// In vi, this message translates to:
  /// **'Xem'**
  String get tourViewChoices;

  /// No description provided for @settingsAutoplayAudio.
  ///
  /// In vi, this message translates to:
  /// **'Tự phát thuyết minh'**
  String get settingsAutoplayAudio;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['en', 'ja', 'vi'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return AppLocalizationsEn();
    case 'ja':
      return AppLocalizationsJa();
    case 'vi':
      return AppLocalizationsVi();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}

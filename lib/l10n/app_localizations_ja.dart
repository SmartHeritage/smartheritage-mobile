// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Japanese (`ja`).
class AppLocalizationsJa extends AppLocalizations {
  AppLocalizationsJa([String locale = 'ja']) : super(locale);

  @override
  String get appTitle => 'Smart Heritage';

  @override
  String get navScan => 'QRコードまたはビーコンをスキャン';

  @override
  String get navBeaconScanOn => 'ビーコンをスキャン中 — タップで停止';

  @override
  String get navBeaconScanOff => 'ビーコンスキャン — オフ';

  @override
  String get navHome => 'ホーム';

  @override
  String get navExplore => '探索';

  @override
  String get navMap => 'マップ';

  @override
  String get navFavorites => 'お気に入り';

  @override
  String get navProfile => 'プロフィール';

  @override
  String get navPlaylist => 'プレイリスト';

  @override
  String get navNotifications => 'お知らせ';

  @override
  String get inboxTitle => 'お知らせ';

  @override
  String get inboxMarkAllRead => 'すべて既読にする';

  @override
  String get inboxEmpty => 'お知らせはまだありません。施設からのニュースやイベントがここに表示されます。';

  @override
  String get inboxLoginTitle => 'ログインしてお知らせを受け取る';

  @override
  String get inboxLoginMessage => 'ログインすると、施設からのニュースやイベントが届きます。';

  @override
  String get inboxNew => '新着';

  @override
  String get playlistTitle => 'プレイリスト';

  @override
  String playlistSummary(int count) {
    return '音声ガイド $count 件';
  }

  @override
  String get playlistPlayAll => 'すべて再生';

  @override
  String get playlistEmpty => '音声ガイドのある展示品はまだありません。';

  @override
  String get playerNext => '次へ';

  @override
  String get playerPrevious => '前へ';

  @override
  String get playerNarrationMuted => '音声ガイド · ミュート中';

  @override
  String get playerNarration => '音声ガイド';

  @override
  String get playerUnmute => 'ミュート解除';

  @override
  String get playerMute => 'ミュート';

  @override
  String get scanSheetTitle => '展示品を識別';

  @override
  String get scanQrTitle => 'QRコードをスキャン';

  @override
  String get scanQrSubtitle => '展示品の横にある案内板のコードをスキャンしてください';

  @override
  String get scanBeaconTitle => 'ビーコンをスキャン';

  @override
  String get scanBeaconActive => 'スキャン中 — 近づくと展示品を紹介します';

  @override
  String get scanBeaconIdle => 'ビーコンの近くに立つと展示品を自動で認識します';

  @override
  String get artifactImageComingSoon => '写真は準備中です';

  @override
  String get saveFailedRetry => '変更を保存できませんでした。もう一度お試しください。';

  @override
  String get favoriteRemoved => 'お気に入りから削除しました';

  @override
  String get favoriteAdded => 'お気に入りに保存しました';

  @override
  String get seeAll => 'すべて見る';

  @override
  String get splashTagline => '文化遺産をめぐるデジタルガイド';

  @override
  String homeGreeting(String name) {
    return 'こんにちは、$nameさん';
  }

  @override
  String get homeScanning => 'スキャン中';

  @override
  String get homeHistory => '履歴';

  @override
  String get homeFeedback => 'フィードバック';

  @override
  String get homeHelp => 'ヘルプ';

  @override
  String get homeAccount => 'アカウント';

  @override
  String get settingsTitle => '設定';

  @override
  String get accountInfoTitle => 'アカウント情報';

  @override
  String get accountNotSet => '未設定';

  @override
  String get accountLoginTitle => 'ログインしてアカウント情報を表示';

  @override
  String get homeFeatured => '注目';

  @override
  String get homeNews => 'ニュース';

  @override
  String get homeRecentVisits => '最近見た展示品';

  @override
  String get homeOffline => 'サーバーに接続できません — 保存済みのデータを表示しています。';

  @override
  String get retry => '再試行';

  @override
  String get homeOfficialApp => '公式アプリ';

  @override
  String get homeAbout => 'アプリについて';

  @override
  String get aboutTagline => '文化遺産めぐりのパートナー';

  @override
  String get aboutIntroHeading => 'Smart Heritage について';

  @override
  String get aboutIntroBody =>
      'Smart Heritage は博物館や文化遺産のための見学ガイドアプリです。写真、記事、音声ガイドで一つひとつの展示品の物語を伝えるので、ガイドを待たずに自分のペースで見学できます。\n\niBeacon を備えた展示品に近づくと、アプリが展示品を認識して紹介ページを開き、その場で音声ガイドを再生します。すべての内容は施設の運営チームが作成し、最新の状態に保っています。';

  @override
  String get aboutFeaturesHeading => 'できること';

  @override
  String get aboutFeatureDiscover => '展示品の解説を読み、写真やレビューを見る。';

  @override
  String get aboutFeatureListen => '複数の言語で音声ガイドを聞く。リストを順番に再生することもできます。';

  @override
  String get aboutFeatureScan =>
      '案内板の QR コードをスキャンするか、iBeacon スキャンをオンにして近くの展示品を認識する。';

  @override
  String get aboutFeatureMap => '施設のマップ、フロアマップ、展示エリアを見る。';

  @override
  String get aboutFeatureNews => '施設のニュースやイベントを受け取り、見学履歴を残す。';

  @override
  String get aboutHowHeading => 'はじめに';

  @override
  String get aboutHowBody =>
      'ログインすると、音声ガイド、スキャン、お知らせが使えるようになります。展示品の前でナビゲーションバー中央のスキャンボタンをタップするか、プレイリストを開いて自宅で先に聞くこともできます。iBeacon を使うには Bluetooth をオンにし、位置情報へのアクセスを許可してください。';

  @override
  String aboutVersion(String version) {
    return 'バージョン $version';
  }

  @override
  String get homeHeroSubtitle => '展示品に近づくと音声ガイドが流れます';

  @override
  String get langNameVi => 'ベトナム語';

  @override
  String get langNameEn => '英語';

  @override
  String get langNameFr => 'フランス語';

  @override
  String get langNameJa => '日本語';

  @override
  String get langNameKo => '韓国語';

  @override
  String get langNameZh => '中国語';

  @override
  String get langScreenTitle => '言語を選択';

  @override
  String get langScreenIntro => '画面表示、展示品の解説、音声ガイド、動画の字幕が選択した言語になります。';

  @override
  String get confirm => '確認';

  @override
  String get langUpdated => '表示言語を更新しました';

  @override
  String get langSavedLocalOnly => 'この端末の言語は変更されましたが、アカウントには保存できませんでした。';

  @override
  String langUiFallbackNotice(String language) {
    return 'アプリの画面はまだ$languageに対応していないため、英語で表示します。展示品の内容は、ある場合は$languageで表示されます。';
  }

  @override
  String get mapPlacesTitle => '見学スポット';

  @override
  String mapAreaCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count エリア',
      zero: 'エリアはまだありません',
    );
    return '$_temp0';
  }

  @override
  String mapArtifactCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '展示品 $count 点',
    );
    return '$_temp0';
  }

  @override
  String get mapNotPinned => 'まだマップに表示されていません';

  @override
  String get mapScreenTitle => '見学マップ';

  @override
  String mapYouAreAt(String place) {
    return '現在地: $place';
  }

  @override
  String get mapPlacesList => 'スポット一覧';

  @override
  String get mapNoPinnedPlaces => 'マップに配置されたスポットはまだありません。スポットを選ぶとエリアが表示されます。';

  @override
  String mapYouAreHereWith(String details) {
    return '現在地 · $details';
  }

  @override
  String get close => '閉じる';

  @override
  String get mapViewAreas => 'エリアを見る';

  @override
  String get mapAllArtifacts => 'すべての展示品';

  @override
  String get mapPickArea => 'エリアを選んでマップを表示';

  @override
  String get mapPickFloor => 'フロアを選んでエリアマップを表示';

  @override
  String get mapOtherAreas => 'その他のエリア';

  @override
  String get mapFloorPlan => 'フロアマップ';

  @override
  String get mapOnThisFloor => 'このフロアにいます';

  @override
  String get mapNoArtifacts => '展示品はまだありません';

  @override
  String get mapYouAreHere => '現在地';

  @override
  String get mapFloorNoPlan => 'このフロアのマップはまだありません';

  @override
  String get mapPickAreaBelow => '下のエリアを選ぶとマップが表示されます。';

  @override
  String get mapFloorPlanLoadFailed => 'フロアマップを読み込めませんでした';

  @override
  String get mapFloorNoAreas => 'このフロアにはまだエリアがありません。';

  @override
  String get mapPlanLoadFailed => 'マップを読み込めませんでした。';

  @override
  String get mapAttractionNoPlan => 'このエリアのフロアマップはまだありません。';

  @override
  String get crowdQuiet => '現在は空いています';

  @override
  String crowdAroundHere(int count) {
    return 'この付近に約$count人';
  }

  @override
  String crowdAroundZone(int count, String zone) {
    return '$zone付近に約$count人';
  }

  @override
  String crowdHere(int count) {
    return 'ここに約$count人';
  }

  @override
  String crowdInArea(int count) {
    return 'このエリアに約$count人';
  }

  @override
  String get locationServiceOff => '端末の GPS/位置情報をオンにして、もう一度お試しください。';

  @override
  String get locationDeniedForever =>
      '位置情報へのアクセスがブロックされています。端末の設定で再度オンにしてください。';

  @override
  String get locationNeeded => 'マップに現在地を表示するには、位置情報へのアクセスが必要です。';

  @override
  String get mapNoLocationTitle => 'まだマップにありません';

  @override
  String get mapNoLocationText => 'このエリアの展示品やビーコンはまだマップに配置されていません。';

  @override
  String mapYouAreInZone(String zone) {
    return '$zoneエリアにいます';
  }

  @override
  String mapDistanceFromYou(String zone, String distance) {
    return '$zone · 約$distance';
  }

  @override
  String get mapDirections => '経路';

  @override
  String get details => '詳細';

  @override
  String get mapNotReadyTitle => 'マップを利用できません';

  @override
  String get mapNotReadyText =>
      'このビルドには Mapbox トークンがありません。--dart-define-from-file=mapbox.local.json を付けて再実行してください。';

  @override
  String get artifactTabIntro => '紹介';

  @override
  String get artifactTabPhotos => '写真';

  @override
  String get artifactTabVideo => '動画';

  @override
  String get artifactTabReviews => 'レビュー';

  @override
  String get artifactSavedOffline => '内容は保存済みです — ビーコンの範囲を離れても読み続けられます。';

  @override
  String get artifactOverview => '概要';

  @override
  String get artifactListen => '音声ガイドを聞く';

  @override
  String artifactNoLanguage(String language) {
    return 'この展示品はまだ$languageに対応していません';
  }

  @override
  String get artifactNoLanguageText =>
      '選択した言語の解説と音声ガイドはまだ作成されていません。別の言語を選ぶと表示できます。';

  @override
  String get changeLanguage => '言語を変更';

  @override
  String artifactPhotoPlaceholder(int index, int total) {
    return '写真 $index/$total';
  }

  @override
  String videoNarration(String name) {
    return '音声ガイド: $name';
  }

  @override
  String get videoDocumentary => 'ドキュメンタリー: 発見と保存';

  @override
  String get videoSubtitles => '動画にはベトナム語と英語の字幕があります';

  @override
  String get videoEmpty => 'この展示品にはまだ動画がありません。';

  @override
  String get videoPlay => '動画を再生';

  @override
  String get videoPause => '一時停止';

  @override
  String get videoFullscreen => '全画面表示';

  @override
  String get videoExitFullscreen => '全画面表示を終了';

  @override
  String get videoLoadFailed => '動画を再生できませんでした。接続を確認してもう一度お試しください。';

  @override
  String get videoSitePassRequired => '動画を見るには、この施設のフルパッケージのロック解除が必要です。';

  @override
  String get audioViewArtifact => '展示品の詳細を見る';

  @override
  String get audioNoRecording => 'この展示品にはまだ音声ガイドがありません。';

  @override
  String get audioSitePassRequired => '音声ガイドを聞くには、この施設の Pro にアップグレードしてください。';

  @override
  String get audioLoading => '音声ガイドを読み込み中…';

  @override
  String get audioLanguage => '音声ガイドの言語';

  @override
  String get share => '共有';

  @override
  String get audioTranscript => '文字起こし';

  @override
  String get audioLinkCopied => '展示品のリンクをコピーしました';

  @override
  String get back => '戻る';

  @override
  String get newsUnavailable => 'この記事は公開が終了したか、選択した言語ではまだ公開されていません。';

  @override
  String get newsLoadFailed => '記事を読み込めませんでした。';

  @override
  String get newsEmpty => 'この記事にはまだ内容がありません。';

  @override
  String get reviewTagContentGood => '内容が充実';

  @override
  String get reviewTagNarrationClear => '解説がわかりやすい';

  @override
  String get reviewTagWayfindingEasy => '見つけやすい';

  @override
  String get reviewTagImagesGood => '写真がきれい';

  @override
  String get reviewTagLanguagesMissing => '言語を増やしてほしい';

  @override
  String get reviewTagAudioPoor => '音声を改善してほしい';

  @override
  String get feedbackTitle => 'レビューとフィードバック';

  @override
  String get rating1 => 'とても不満';

  @override
  String get rating2 => '不満';

  @override
  String get rating3 => '普通';

  @override
  String get rating4 => '満足';

  @override
  String get rating5 => '大変満足';

  @override
  String get feedbackPickRating => '星の数を選んでください';

  @override
  String get feedbackThanks => 'ありがとうございます！フィードバックを送信しました。';

  @override
  String get feedbackHowWasVisit => '本日の見学はいかがでしたか？';

  @override
  String get feedbackWhatImpressed => '印象に残ったことは？';

  @override
  String get feedbackTellUsMore => '詳しく教えてください';

  @override
  String get feedbackHint => 'ご意見やご提案は、サービスの改善に役立てます…';

  @override
  String get feedbackAttachPhoto => '写真を添付';

  @override
  String get feedbackSend => 'フィードバックを送信';

  @override
  String get reviewsLoadFailed => 'レビューを読み込めませんでした。';

  @override
  String get reviewsEmpty => 'レビューはまだありません。最初のレビューを書きましょう！';

  @override
  String reviewsHeader(int count) {
    return '見学者のレビュー（$count）';
  }

  @override
  String get qrNotOurs => 'この QR コードは SmartHeritage の展示品コードではありません。';

  @override
  String get qrTorch => 'ライト';

  @override
  String get qrAimHint => '展示品の案内板の QR コードを枠内に合わせてください';

  @override
  String get qrCameraDenied =>
      'アプリにカメラへのアクセスが許可されていません。端末の設定で SmartHeritage のカメラをオンにしてください。';

  @override
  String get qrCameraFailed => 'カメラを起動できませんでした。この画面を閉じてもう一度お試しください。';

  @override
  String get beaconSearching => '周囲のビーコンを探しています…';

  @override
  String get beaconTapToStart => 'タップしてスキャンを開始';

  @override
  String get beaconScanningHint =>
      '展示品の近くに立ってください。ビーコンを検出すると、その展示品を紹介します。このページを離れてもスキャンは続きます。';

  @override
  String get beaconIdleHint => 'アプリは Bluetooth を使って、展示品の横に設置されたビーコンを検出します。';

  @override
  String get beaconStop => 'スキャンを停止';

  @override
  String get beaconTurnOff => 'ビーコンスキャンをオフにする';

  @override
  String get beaconTurnOn => 'ビーコンスキャンをオンにする';

  @override
  String beaconStartFailed(String detail) {
    return 'ビーコンスキャナーを起動できませんでした（$detail）。';
  }

  @override
  String get beaconLocationServiceOff => 'ビーコンをスキャンするには、設定で位置情報サービスをオンにしてください。';

  @override
  String get beaconLocationNeeded => 'ビーコンを検出するには位置情報へのアクセスが必要です。設定でオンにしてください。';

  @override
  String get beaconGpsOffAndroid =>
      '位置情報（GPS）をオンにしてください — Android ではビーコンのスキャンに必要です。';

  @override
  String get beaconNotReady => 'ビーコンスキャナーを起動できませんでした。';

  @override
  String get bluetoothOff => 'ビーコンをスキャンするには Bluetooth をオンにしてください。';

  @override
  String get bluetoothUnauthorized =>
      'アプリに Bluetooth の使用が許可されていません。設定でオンにしてください。';

  @override
  String get bluetoothUnsupported => 'この端末は Bluetooth Low Energy に対応していません。';

  @override
  String get bluetoothNotReady => 'Bluetooth の準備ができていません。スキャンをもう一度オンにしてみてください。';

  @override
  String get beaconDetectedVia => 'iBeacon で検出 · 約2m先';

  @override
  String get beaconLater => 'あとで';

  @override
  String get beaconExploreNow => '今すぐ見る';

  @override
  String get beaconAudioMuted => '音声ガイドはミュート中です';

  @override
  String get beaconAudioPlaying => '音声ガイドを再生中';

  @override
  String get beaconAudioLogin => 'ログインして音声ガイドを聞く';

  @override
  String beaconChoiceTitle(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '近くに展示品が $count 点あります',
    );
    return '$_temp0';
  }

  @override
  String get beaconChoiceMessage => '展示品を選ぶと、詳細を見て音声ガイドを聞けます。';

  @override
  String get beaconChoiceHasAudio => '音声ガイド';

  @override
  String get favTitle => 'お気に入りの展示品';

  @override
  String get favLoginTitle => 'ログインしてお気に入りを保存';

  @override
  String get favLoginMessage => 'ログインすると、お気に入りの展示品を保存して\nすべての端末で同期できます';

  @override
  String get favEmptyTitle => 'お気に入りはまだありません';

  @override
  String get favEmptyMessage => '展示品の ♥ をタップして保存すると\nいつでも見返せます';

  @override
  String get loginOrRegister => 'ログイン / 新規登録';

  @override
  String get historyTitle => '見学履歴';

  @override
  String historyDetectedAt(String time) {
    return '$time に iBeacon で検出';
  }

  @override
  String get historyClearTitle => '履歴を削除';

  @override
  String get historyClearAccount => 'このアカウントの見学履歴をすべて削除しますか？';

  @override
  String get historyClearDevice => 'この端末の見学履歴をすべて削除しますか？';

  @override
  String get cancel => 'キャンセル';

  @override
  String get delete => '削除';

  @override
  String get historyStatArtifacts => '見た展示品';

  @override
  String get historyStatDays => '見学日数';

  @override
  String get historyStatAreas => '訪れたエリア';

  @override
  String get historyEmptyTitle => '見学履歴はまだありません';

  @override
  String get historyEmptyMessage => '展示品に近づくと、iBeacon が\nここに自動で記録します';

  @override
  String get today => '今日';

  @override
  String get yesterday => '昨日';

  @override
  String get audioPlayFailed => '音声ガイドを再生できませんでした。';

  @override
  String get profileTitle => 'マイアカウント';

  @override
  String get profileSectionPersonal => '個人情報';

  @override
  String get profileEdit => '個人情報を編集';

  @override
  String get profileLanguage => '言語';

  @override
  String get profileSectionDevice => '端末';

  @override
  String get profileSectionSupport => 'サポート';

  @override
  String get profileRateSite => 'この文化遺産を評価する';

  @override
  String get profileNotifications => 'お知らせ';

  @override
  String get profileHelpFaq => 'ヘルプとよくある質問';

  @override
  String get profileAbout => 'アプリについて';

  @override
  String get logout => 'ログアウト';

  @override
  String get profileBadge => '文化遺産探訪者';

  @override
  String get profileGuestTitle => '自分のアカウントで見学しよう';

  @override
  String get login => 'ログイン';

  @override
  String get register => '新規登録';

  @override
  String get profileBeaconScan => 'iBeacon スキャン';

  @override
  String get profileScanOff => 'オフ';

  @override
  String get logoutConfirm => 'ログアウトしてもよろしいですか？';

  @override
  String get loggedOut => 'ログアウトしました';

  @override
  String get editProfileSaved => '個人情報を更新しました';

  @override
  String get editProfileTitle => '情報を編集';

  @override
  String get fieldFullName => '氏名';

  @override
  String get fieldEmail => 'メールアドレス';

  @override
  String get fieldPhone => '電話番号';

  @override
  String get fieldGender => '性別';

  @override
  String get genderMale => '男性';

  @override
  String get genderFemale => '女性';

  @override
  String get genderOther => 'その他';

  @override
  String get saveChanges => '変更を保存';

  @override
  String get loginSuccess => 'ログインしました';

  @override
  String get googleSignInFailed => 'Google でログインできませんでした。もう一度お試しください。';

  @override
  String get googleNoAccount =>
      'この端末にはGoogleアカウントがありません。端末にGoogleアカウントを追加してから、もう一度ログインしてください。';

  @override
  String get googleAddAccount => 'Googleアカウントを追加';

  @override
  String get googleAccountRejected =>
      'この Google アカウントは使用できません（メールアドレスが未確認、またはアカウントが無効です）。';

  @override
  String get googleLoginDisabled => 'サーバーで Google ログインが有効になっていません。';

  @override
  String get loginWelcome => 'おかえりなさい！';

  @override
  String get loginSubtitle => 'ログインして見学履歴を同期し\nあなたに合った体験を';

  @override
  String get invalidEmail => '有効なメールアドレスを入力してください';

  @override
  String get fieldPassword => 'パスワード';

  @override
  String get passwordTooShort => 'パスワードは8文字以上にしてください';

  @override
  String get forgotPassword => 'パスワードをお忘れですか？';

  @override
  String get orContinueWith => 'または次の方法で続行';

  @override
  String get continueWithGoogle => 'Google で続行';

  @override
  String get noAccount => 'アカウントをお持ちでない方は ';

  @override
  String get registerNow => '今すぐ登録';

  @override
  String get agreeTermsRequired => '利用規約に同意してください';

  @override
  String get registerSuccess => 'アカウントを作成しました';

  @override
  String get registerTitle => 'アカウント作成';

  @override
  String get registerSubtitle => '文化遺産をめぐる旅をはじめましょう';

  @override
  String get nameRequired => '氏名を入力してください';

  @override
  String get invalidPhone => '電話番号が正しくありません';

  @override
  String get agreePrefix => '次に同意します：';

  @override
  String get termsOfUse => '利用規約';

  @override
  String get agreeAnd => 'と';

  @override
  String get privacyPolicy => 'プライバシーポリシー';

  @override
  String get haveAccount => 'すでにアカウントをお持ちの方は ';

  @override
  String get guest => 'ゲスト';

  @override
  String get invalidServerData => 'サーバーから無効なデータが返されました。';

  @override
  String get serverTimeout => 'サーバーの応答に時間がかかりすぎています。';

  @override
  String get serverUnreachable => 'サーバーに接続できません。';

  @override
  String get error400 => 'リクエストが無効です。';

  @override
  String get error401 => 'セッションの有効期限が切れました。';

  @override
  String get error403 => 'この操作を行う権限がありません。';

  @override
  String error429Wait(int seconds) {
    return 'リクエストが多すぎます。$seconds 秒後にもう一度お試しください。';
  }

  @override
  String get error429 => 'リクエストが多すぎます。しばらくしてからもう一度お試しください。';

  @override
  String get error404 => '見つかりません。';

  @override
  String errorServer(int status) {
    return 'サーバーエラー（$status）。';
  }

  @override
  String get helpGroup1 => 'iBeacon と展示品の検出';

  @override
  String get helpGroup2 => '音声ガイド';

  @override
  String get helpGroup3 => 'アカウント';

  @override
  String get helpGroup4 => 'マップと位置情報';

  @override
  String get helpGroup5 => 'お知らせとフィードバック';

  @override
  String get helpQ1 => 'iBeacon とは何ですか？アプリでは何に使いますか？';

  @override
  String get helpA1 =>
      '各展示エリアには、近距離の Bluetooth 信号を発する iBeacon 機器が設置されています。近づくとアプリが信号を受信し、どの展示品の近くにいるかを判断して紹介ページを開きます。コードのスキャンや展示品番号の入力は不要です。';

  @override
  String get helpQ2 => 'スキャンはどこでオンにしますか？';

  @override
  String get helpA2 =>
      '「探索」ページ左上のメニューボタンでサイドバーを開き、「iBeacon スキャン」スイッチをオンにします。スイッチはアプリ全体に適用され、いつでもオフにできます。';

  @override
  String get helpQ3 => 'アプリが展示品を検出しないのはなぜですか？';

  @override
  String get helpA3 =>
      '次の順に確認してください: サイドバーの「iBeacon スキャン」スイッチがオンになっているか、スマートフォンの Bluetooth がオンになっているか、システム設定でアプリに Bluetooth の使用が許可されているか。iBeacon の信号は数メートルしか届かないため、展示品の近くに立つ必要もあります。';

  @override
  String get helpQ4 => 'iBeacon スキャンはバッテリーを多く消費しますか？';

  @override
  String get helpA4 =>
      'iBeacon は Bluetooth Low Energy を使うため、GPS や 4G に比べてバッテリーの消費はごくわずかです。それでも、見学が終わったらサイドバーでスイッチをオフにすると、さらに節約できます。';

  @override
  String get helpQ5 => '音声ガイドは自動で再生されますか？';

  @override
  String get helpA5 =>
      'はい。iBeacon で展示品の近くにいることを検出すると、アプリがその展示品の音声ガイドを開いて再生します。何もタップする必要はありません。もう一度聞いたり別の展示品を聞いたりするには、展示品のページを開き、「紹介」タブ下部の「音声ガイドを聞く」をタップしてください。';

  @override
  String get helpQ6 => '静かにすべき場所でミュートするには？';

  @override
  String get helpA6 =>
      'スピーカーボタンをタップします。ボタンは3か所にあります: 画面下部のミニプレーヤー、ビーコンが展示品を検出したときのポップアップ、音声ガイドのページです。ミュートは音を消すだけで、ガイドは再生を続け、テキストも読めます。';

  @override
  String get helpQ7 => '再生速度は変えられますか？';

  @override
  String get helpA7 =>
      'はい。音声ガイドのページで、操作ボタン右側の速度ボタンをタップすると、0.75×、1×、1.25×、1.5× と切り替わります。';

  @override
  String get helpQ8 => '音声ガイドの言語はどこで変更しますか？';

  @override
  String get helpA8 =>
      '2つの方法があります: 音声ガイドのページの翻訳ボタン、または「マイアカウント → 言語」です。サイドバーにも「言語」の項目があります。';

  @override
  String get helpQ9 => '展示品から離れた後も内容を読めますか？';

  @override
  String get helpA9 => 'はい。読み込んだ内容はビーコンの範囲を離れても表示できるので、展示エリアを出た後も読み返せます。';

  @override
  String get helpQ10 => 'アプリを使うにはログインが必要ですか？';

  @override
  String get helpA10 => 'いいえ。アカウントがなくても、すべての展示品、マップ、音声ガイド、お知らせを見ることができます。';

  @override
  String get helpQ11 => 'では、ログインは何のためですか？';

  @override
  String get helpA11 =>
      'お気に入りの展示品を保存し、端末間でデータを同期するためです。ログインしていなくても、見学履歴はスマートフォンに保存されます。';

  @override
  String get helpQ12 => 'ログインや新規登録はどこでできますか？';

  @override
  String get helpA12 =>
      '「マイアカウント」を開き、ページ上部の「ログイン」「新規登録」ボタンを使ってください。サイドバーにも同じショートカットがあります。';

  @override
  String get helpQ13 => 'マップが真っ白で何も表示されません。';

  @override
  String get helpA13 =>
      'マップの背景を読み込むにはインターネット接続が必要です。Wi-Fi やモバイルデータを確認してください。背景が読み込まれる前でも、展示品のピンは正しい位置に表示されます。';

  @override
  String get helpQ14 => 'アプリが位置情報を求めるのはなぜですか？';

  @override
  String get helpA14 =>
      '文化遺産のマップ上に現在地を表示し、展示品との位置関係がわかるようにするためだけです。許可しなくても、マップと展示品のピンは通常どおり使えます。';

  @override
  String get helpQ15 => '展示エリアで展示品を絞り込めますか？';

  @override
  String get helpA15 =>
      'はい。「マップ」タブの上部にエリアボタンが並んでいます。エリアを選ぶと、そのエリアのピンだけがマップに表示されます。';

  @override
  String get helpQ16 => '受け取ったお知らせはどこで見られますか？';

  @override
  String get helpA16 => '「探索」ページ右上のベルをタップしてください。ベルの赤い数字は未読のお知らせの数です。';

  @override
  String get helpQ17 => '展示品を評価したり、施設についてフィードバックしたりしたいです。';

  @override
  String get helpA17 =>
      '展示品の場合: 展示品のページを開き、「レビュー」タブへ。施設全般へのフィードバックの場合: 「マイアカウント → この文化遺産を評価する」へ。';

  @override
  String get helpTitle => 'ヘルプとよくある質問';

  @override
  String get helpStillStuck => '答えが見つかりませんか？';

  @override
  String get helpContactText => '施設の運営チームに問い合わせるか、アプリから直接フィードバックを送ってください。';

  @override
  String get helpEmailCopied => 'サポートのメールアドレスをコピーしました';

  @override
  String get helpPhoneCopied => 'サポートの電話番号をコピーしました';

  @override
  String get completePhoneTitle => '電話番号を追加';

  @override
  String get completePhoneSubtitle =>
      'Google アカウントに電話番号が登録されていません。ログインを完了するには電話番号を入力してください。';

  @override
  String get completePhoneSubmit => '完了';

  @override
  String get completePhoneUseOtherAccount => '別のアカウントを使う';

  @override
  String get forgotTitle => 'パスワードの再設定';

  @override
  String get forgotEmailSubtitle =>
      'アカウントのメールアドレスを入力してください。パスワード再設定用の6桁のコードをお送りします。';

  @override
  String get forgotSendCode => 'コードを送信';

  @override
  String get forgotCodeTitle => 'コードを入力';

  @override
  String forgotCodeSubtitle(String email) {
    return '$email が登録されている場合、そのメールアドレスに6桁のコードを送信しました。コードの有効期限は15分です。';
  }

  @override
  String get fieldResetCode => '6桁のコード';

  @override
  String get invalidResetCode => 'コードは6桁です';

  @override
  String get forgotContinue => '続ける';

  @override
  String get forgotResend => 'コードを再送信';

  @override
  String forgotResendIn(int seconds) {
    return '$seconds秒後にコードを再送信';
  }

  @override
  String get forgotChangeEmail => 'メールアドレスを変更';

  @override
  String get forgotCodeResent => 'コードを再送信しました。受信トレイを確認してください';

  @override
  String get forgotNewPasswordTitle => '新しいパスワードを設定';

  @override
  String get forgotNewPasswordSubtitle =>
      '8文字以上。変更すると、このアカウントでログイン中のすべての端末がログアウトされます。';

  @override
  String get fieldNewPassword => '新しいパスワード';

  @override
  String get fieldConfirmPassword => '新しいパスワード（確認）';

  @override
  String get passwordMismatch => 'パスワードが一致しません';

  @override
  String get passwordTooLong => 'パスワードは72文字以内にしてください';

  @override
  String get forgotSubmit => 'パスワードを変更';

  @override
  String get resetCodeRejected =>
      'コードが間違っているか、有効期限が切れています。もう一度確認するか、新しいコードをリクエストしてください。';

  @override
  String get passwordResetDone => 'パスワードを変更しました。新しいパスワードでログインしてください。';

  @override
  String get visitorTransferTitle => 'この端末にログインを切り替えますか？';

  @override
  String get visitorTransferInfo =>
      'アカウントは別の端末で使用中です。この端末でログインするには、メールに送信された6桁のコードを入力してください。確認すると、以前の端末からログアウトします。';

  @override
  String get visitorTransferConfirm => '切り替えを確認';

  @override
  String get visitorTransferRetry => 'もう一度ログインする';

  @override
  String get visitorTransferCodeRejected =>
      'コードが間違っているか、有効期限が切れています。コードを確認するか、もう一度ログインしてください。';

  @override
  String get visitorTransferRateLimited => '試行回数が多すぎます。少し待ってからお試しください。';

  @override
  String get visitorTransferFailed => 'ログインを切り替えられませんでした。もう一度お試しください。';

  @override
  String get ticketTitle => 'Pro にアップグレード';

  @override
  String get ticketNoAreas => '施設はまだありません。';

  @override
  String get ticketFreeShort => '無料';

  @override
  String get ticketOwnedShort => 'Pro';

  @override
  String get ticketFreeArea => 'この施設は無料です — アップグレードしなくてもすべての機能を使えます。';

  @override
  String ticketPayButton(String price) {
    return '$price を支払う';
  }

  @override
  String get ticketPayHint =>
      'Pay2S の支払いページがアプリ内で開きます。支払いが完了すると Pro が自動で有効になります。';

  @override
  String get ticketWaitingTitle => '支払いを待っています';

  @override
  String get ticketWaitingBody =>
      'Pay2S のページで支払いを完了してください。入金が確認されるとすぐに Pro が有効になります。';

  @override
  String get ticketOpenPayment => '支払いページを開く';

  @override
  String get ticketCheckAgain => '支払いました — もう一度確認';

  @override
  String get ticketStillPending => 'まだ入金を確認できていません。支払ったばかりの場合は、数分お待ちください。';

  @override
  String get ticketPaidSuccess => '支払いが完了しました — Pro が有効になりました';

  @override
  String get ticketCancelLink => '注文をキャンセル';

  @override
  String get ticketCancelLinkWarning =>
      'まだ支払っていない場合のみキャンセルしてください。Pay2S がキャンセルを確認すると、この支払いリンクは無効になります。';

  @override
  String get ticketOfferUnavailable => 'チケット料金を取得できませんでした。';

  @override
  String get ticketOrderCancelled => '支払いがキャンセルされました。もう一度アップグレードできます。';

  @override
  String get ticketOrderStuck =>
      'ご注文の支払いページを作成できませんでした。この注文をキャンセルして、新しい注文を作成してください。';

  @override
  String get ticketCancelStuckOrder => '保留中の注文をキャンセルして再試行';

  @override
  String get ticketOpenPayFailed => '支払いページを開けませんでした';

  @override
  String get ticketPayPageTitle => 'お支払い';

  @override
  String get ticketOpenInBrowser => 'ブラウザで開く';

  @override
  String get ticketPayPageError => '支払いページを読み込めませんでした。';

  @override
  String get ticketOpenBankAppFailed =>
      '銀行アプリを開けませんでした。代わりに、ページの QR コードを銀行アプリでスキャンしてください。';

  @override
  String get ticketOwnedTitle => 'Pro をご利用中です';

  @override
  String get ticketOwnedBody => 'Pro はアカウントに紐づいています — アプリにログインしたままにしてください。';

  @override
  String ticketActivatedAt(String date) {
    return '$date に有効化';
  }

  @override
  String ticketExpiresAt(String date) {
    return '有効期限 $date';
  }

  @override
  String get ticketNoExpiry => '有効期限なし';

  @override
  String get ticketOnlineDisabled =>
      'この施設ではまだ Pro のオンライン決済を受け付けていません。サポートにお問い合わせください。';

  @override
  String get ticketAlreadyOwned => 'この施設の Pro はすでにお持ちです';

  @override
  String get ticketNoPackage => 'この施設ではまだ Pro を提供していません';

  @override
  String get ticketGatewayError => '決済ゲートウェイに問題が発生しています。しばらくしてからもう一度お試しください。';

  @override
  String mapBuyTicket(String price) {
    return 'Pro にアップグレード · $price';
  }

  @override
  String get ticketRequiredTitle => 'この機能には Pro が必要です';

  @override
  String get ticketRequiredMessage =>
      'Pro を提供している施設の展示品の近くにいます。アップグレードすると、スキャン時に音声ガイドを聞き、展示品の詳細を見られます。';

  @override
  String get ticketRequiredBuy => 'Pro にアップグレード';

  @override
  String get artifactNotFound => 'この展示品が見つかりません。削除されたか、まだ公開されていない可能性があります。';

  @override
  String get catalogLoadFailed => '展示品の一覧を読み込めませんでした。';

  @override
  String get catalogEmpty => '公開されている展示品はまだありません。';

  @override
  String get catalogStale => '一覧を更新できませんでした — 以前読み込んだデータを表示しています。';

  @override
  String get homeSearchHint => '展示品、展示室を検索...';

  @override
  String get homeSearchClear => '検索をクリア';

  @override
  String homeSearchResults(int count) {
    return '検索結果（$count）';
  }

  @override
  String get homeSearchNoResults => '展示品が見つかりません';

  @override
  String homeSearchNoResultsHint(String query) {
    return '「$query」に一致する結果はありません。\n展示品名、時代、展示室名で検索してみてください。';
  }

  @override
  String get qrChecking => 'QR コードを確認中…';

  @override
  String get qrNotFound => 'この QR コードが指す展示品は存在しないか、公開されていません。';

  @override
  String get qrNetworkError =>
      'QR コードを確認するためにサーバーに接続できませんでした。接続を確認してもう一度お試しください。';

  @override
  String get qrServerError => 'サーバーで QR コードの確認に問題が発生しています。もう一度お試しください。';

  @override
  String get qrScanAgain => '別のコードをスキャン';

  @override
  String indoorNavTitle(String name) {
    return '$name への経路';
  }

  @override
  String get indoorNavLoading => '経路を読み込み中…';

  @override
  String get indoorNavUnavailable => 'この施設ではまだ屋内の経路案内を利用できません。';

  @override
  String get indoorNavDestinationUnavailable => 'この展示品への経路案内はまだ利用できません。';

  @override
  String get indoorNavNoRoute => 'この出発地点から展示品までつながる歩行ルートがありません。別の出発地点を選んでください。';

  @override
  String get indoorNavInvalidStart => 'この出発地点は現在のマップでは使えません。もう一度選んでください。';

  @override
  String get indoorNavSitePassRequired => '経路案内を使うには、この施設の Pro にアップグレードしてください。';

  @override
  String get indoorNavAuthRequired =>
      'セッションの有効期限が切れました。経路案内を使うにはもう一度ログインしてください。';

  @override
  String get indoorNavNetworkError => 'サーバーから経路を読み込めませんでした。接続を確認してもう一度お試しください。';

  @override
  String get indoorNavPlanMismatch => 'マップが更新されたため、ルートが一致しなくなりました。再読み込みしてください。';

  @override
  String get indoorNavReload => '再読み込み';

  @override
  String get indoorNavChooseStart => '出発地点を選択';

  @override
  String indoorNavEntrance(int index) {
    return '入口 $index';
  }

  @override
  String get indoorNavPickOnPlan => 'マップ上で選ぶ';

  @override
  String get indoorNavPickHint => 'マップ上で、現在地に最も近い通路をタップしてください。';

  @override
  String get indoorNavPickTooFar => '通路の近くをタップしてください。';

  @override
  String get indoorNavNoEntrances => 'このマップには入口が設定されていません。';

  @override
  String indoorNavBeaconDetected(String name) {
    return 'チェックポイント $name の近くにいるようです';
  }

  @override
  String get indoorNavUseAsStart => '出発地点にする';

  @override
  String get indoorNavRecalculate => 'ルートを再計算';

  @override
  String get indoorNavDismiss => '閉じる';

  @override
  String get indoorNavBeaconOff => 'ビーコンスキャンをオンにすると、近くのチェックポイントを提案できます（任意）。';

  @override
  String get indoorNavStartScan => 'オンにする';

  @override
  String get indoorNavBeaconWaiting => '近くのビーコンのチェックポイントを探しています…';

  @override
  String indoorNavRouteSummary(int nodes, int checkpoints) {
    return '$nodes 地点を経由 · ビーコンのチェックポイント $checkpoints か所';
  }

  @override
  String get indoorNavRouteNote => 'ルートはマップ上に表示されます。ターンバイターンの案内ではありません。';

  @override
  String get indoorNavChangeStart => '出発地点を変更';

  @override
  String get indoorNavCheckpointFallback => 'ビーコン';

  @override
  String get indoorNavUnknownPlace => 'この展示品がどの施設に属するか判断できませんでした。';

  @override
  String get indoorNavStartLabel => '出発地点';

  @override
  String get indoorNavDestinationLabel => '展示品';

  @override
  String get indoorNavStartFromNode => 'マップ上で選んだ地点';

  @override
  String indoorNavStartFromBeacon(String name) {
    return 'チェックポイント $name';
  }

  @override
  String indoorNavLocation(String zone, String floor) {
    return '展示品は $zone · $floor にあります';
  }

  @override
  String indoorNavLocationZone(String zone) {
    return '展示品は $zone にあります';
  }

  @override
  String openingHoursLine(String time, String days) {
    return '開館時間: $time（$days）';
  }

  @override
  String get openingHoursEveryDay => '毎日';

  @override
  String get openingHoursPassRule =>
      'パッケージはその日の閉館時間まで有効です。開館時間外に購入した場合は、次の開館時から有効になります。';

  @override
  String get directionsTitle => '経路案内';

  @override
  String get directionsEntryTitle => '展示品への経路';

  @override
  String get directionsEntrySubtitle => '展示品を選ぶと、エリア、フロア、ルートが表示されます';

  @override
  String get directionsHint =>
      '行きたい展示品を選んでください。アプリがエリアとフロアを表示し、フロアマップにルートを描きます。';

  @override
  String get directionsSearchHint => '展示品、エリアを検索…';

  @override
  String get directionsEmpty => '経路案内用の位置が設定された展示品はまだありません。';

  @override
  String get directionsNoResults => '一致する展示品はありません。';

  @override
  String get indoorNavLockTitle => '経路案内にはフルパッケージが必要です';

  @override
  String get indoorNavLockMessage =>
      'この施設のフルパッケージのロックを解除すると、フロアマップで展示品までのルートを確認できます。';

  @override
  String get chatTitle => 'バーチャルガイド';

  @override
  String get chatOpen => 'バーチャルガイドに質問';

  @override
  String get chatSubtitle => '博物館の公式情報をもとに回答します';

  @override
  String chatAboutArtifact(String name) {
    return '$name について質問中';
  }

  @override
  String get chatDefaultGreeting => 'こんにちは！見学について何かお手伝いできることはありますか？';

  @override
  String get chatInputHint => '質問を入力…';

  @override
  String get chatSend => '送信';

  @override
  String get chatStop => '回答を停止';

  @override
  String get chatTyping => 'ガイドが回答中です';

  @override
  String get chatNewConversation => '新しい会話';

  @override
  String get chatHistory => '会話履歴';

  @override
  String get chatHistoryEmpty => '会話はまだありません。';

  @override
  String get chatUntitled => '会話';

  @override
  String get chatDeleteConfirm => 'この会話を削除しますか？削除すると元に戻せません。';

  @override
  String get chatLoadFailed => '会話を読み込めませんでした。';

  @override
  String get chatUnavailable => 'バーチャルガイドは休止中です。しばらくしてからまたお越しください。';

  @override
  String get chatQuotaExceeded => '短時間に多くの質問がありました。数分後にもう一度お試しください。';

  @override
  String get chatBudgetExhausted => 'バーチャルガイドは本日の回答数の上限に達しました。また明日お越しください。';

  @override
  String get chatAnswerRunning => 'ガイドはまだ前の質問に回答中です。少々お待ちください。';

  @override
  String get chatAnswerFailed => '回答が中断されました。';

  @override
  String get chatAskAgain => 'もう一度質問';

  @override
  String get chatStopped => '停止しました';

  @override
  String get chatSources => '出典';

  @override
  String get chatHelpful => '役に立った';

  @override
  String get chatNotHelpful => '役に立たなかった';

  @override
  String get chatSourceArtifact => '展示品';

  @override
  String get chatSourceAttraction => 'エリア';

  @override
  String get chatSourceArea => '施設';

  @override
  String get chatSourceBlog => '記事';

  @override
  String get chatSourceFaq => 'よくある質問';

  @override
  String get chatSourceDocument => '資料';

  @override
  String get chatOpenArtifact => '展示品を見る';

  @override
  String get chatOpenNews => '記事を読む';

  @override
  String get chatSuggestHours => '開館時間は？';

  @override
  String get chatSuggestHighlights => '見どころの展示品は？';

  @override
  String get chatSuggestTicket => '入場料はいくらですか？';

  @override
  String get chatSuggestArtifactHistory => 'この展示品の歴史は？';

  @override
  String get chatSuggestArtifactFact => 'この展示品の面白い話を教えて';

  @override
  String get chatLoginTitle => 'ログインしてバーチャルガイドに質問';

  @override
  String get chatLoginMessage => 'ガイドが、見学する展示品やエリア、施設についての質問に答えます。';

  @override
  String get myTicketsTitle => 'マイチケット';

  @override
  String get myTicketsBuyNew => 'チケット購入';

  @override
  String get myTicketsChooseSiteTitle => 'チケットを購入する施設を選択';

  @override
  String get myTicketsUpcomingSection => '予定・利用中';

  @override
  String get myTicketsHistorySection => '履歴';

  @override
  String get myTicketsEmpty => 'チケットはまだありません。';

  @override
  String get myTicketsEmptyUpcoming => '予定または利用中のチケットはありません。';

  @override
  String get myTicketsEmptyHistory => '履歴のチケットはありません。';

  @override
  String get ticketStatusNotActivated => '未有効化';

  @override
  String get ticketStatusActivated => '有効化済み';

  @override
  String get ticketStatusUsed => '使用済み';

  @override
  String get ticketStatusExpired => '期限切れ';

  @override
  String get ticketStatusRefunded => '返金済み';

  @override
  String get orderStatusPending => '支払い待ち';

  @override
  String get orderStatusPaid => '支払い済み';

  @override
  String get orderStatusCancelled => 'キャンセル済み';

  @override
  String get orderStatusExpired => '支払い期限切れ';

  @override
  String get visitDayReasonPast => '過ぎた日付です';

  @override
  String get visitDayReasonAfterClosing => '本日の開館時間は終了しました';

  @override
  String visitDayReasonTooFar(int maxAdvanceDays) {
    return '予約は最大$maxAdvanceDays日前までです';
  }

  @override
  String get visitDayReasonClosedWeekday => 'この日は休館日です';

  @override
  String visitDayReasonClosedDateWithNote(String note) {
    return '休館: $note';
  }

  @override
  String get visitDayReasonClosedDate => 'この日は休館です';

  @override
  String get visitDayReasonNoOpeningHours => 'この施設ではまだチケットを販売していません';

  @override
  String get ticketSelectVisitDate => '来館日を選択';

  @override
  String get ticketContinueConfirm => '次へ';

  @override
  String get ticketConfirmTitle => 'チケット購入の確認';

  @override
  String get ticketConfirmChangeDate => '日程を変更';

  @override
  String get ticketFieldSite => '施設';

  @override
  String get ticketFieldPackage => 'パッケージ';

  @override
  String get ticketFieldPrice => '料金';

  @override
  String get ticketFieldVisitDate => '来館日';

  @override
  String get ticketFieldValidityWindow => '有効時間帯';

  @override
  String get ticketNoChangeNoRefundNotice =>
      'チケットは選択した来館日のみ有効です。日程変更・返金はできません。';

  @override
  String ticketAlreadyExistsForDate(String area, String date) {
    return '$date の $area のチケットはすでにお持ちです';
  }

  @override
  String get ticketViewMyTickets => 'チケットを見る';

  @override
  String get ticketOrderExpiredMessage => '支払い期限が切れました';

  @override
  String get ticketNoAvailableDays => '現在、この施設で選択可能な来館日はありません。';

  @override
  String ticketValidUntilToday(String time) {
    return '本日 $time まで有効';
  }

  @override
  String get ticketActivateButton => '有効化する';

  @override
  String get ticketActivateDialogTitle => 'チケットの有効化';

  @override
  String ticketActivateDialogBody(String area, String closeTime) {
    return '$area の見学を開始しますか？チケットは本日 $closeTime まで有効です。';
  }

  @override
  String ticketClosingSoonWarning(String closeTime) {
    return 'まもなく閉館時間です。チケットは $closeTime に終了します。';
  }

  @override
  String get ticketActivateLater => 'あとで';

  @override
  String ticketActivatedSuccess(String area) {
    return '$area のチケットを有効化しました。';
  }

  @override
  String ticketActivationTooEarly(String date) {
    return 'このチケットの有効日は $date です。本日は有効化できません。';
  }

  @override
  String ticketActivationExpired(String date) {
    return 'このチケットは $date に期限切れとなりました。';
  }

  @override
  String ticketOutsideOpeningHours(
    String area,
    String openTime,
    String closeTime,
  ) {
    return '$area の開館時間は $openTime から $closeTime までです。';
  }

  @override
  String get ticketOutsideOpeningHoursGeneric => '現在、施設の開館時間外です。';

  @override
  String ticketWrongSite(String otherArea) {
    return 'このチケットは $otherArea 用です。';
  }

  @override
  String get ticketWrongSiteFallbackArea => '別の施設';

  @override
  String get ticketNotActivatable => 'このチケットは現在有効化できる状態ではありません。';

  @override
  String get ticketBeaconInvalid =>
      '施設のビーコンを確認できませんでした。再試行するか、アプリ内の「有効化する」ボタンをご利用ください。';

  @override
  String calendarMonthYear(int month, int year) {
    return '$year年$month月';
  }

  @override
  String tourProgressCount(int visited, int total) {
    return '見どころを $visited/$total 件見学しました';
  }

  @override
  String get tourProgressCompleted => 'すべての見どころを見学しました';

  @override
  String get tourHighlightsSheetTitle => '見どころ';

  @override
  String tourHighlightsSheetSubtitle(int visited, int total) {
    return '$visited/$total 件見学済み';
  }

  @override
  String tourNearbySingle(String name) {
    return '$name の近くにいます';
  }

  @override
  String tourNearbyZone(String beacon, int count) {
    return '$beacon エリアにいます · 展示品 $count 件';
  }

  @override
  String tourNearbyZoneBanner(String beacon) {
    return '$beacon エリアにいます';
  }

  @override
  String get tourReplayAudio => 'もう一度聴く';

  @override
  String get tourViewChoices => '見る';

  @override
  String get settingsAutoplayAudio => '音声ガイドの自動再生';
}

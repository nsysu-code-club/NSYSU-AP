///
/// Generated file. Do not edit.
///
// coverage:ignore-file
// ignore_for_file: type=lint, unused_import
// dart format off

part of 'strings.g.dart';

// Path: <root>
typedef AppLocalizationsZhHantTw = AppLocalizations; // ignore: unused_element
class AppLocalizations with BaseTranslations<AppLocale, AppLocalizations> {
	/// Returns the current translations of the given [context].
	///
	/// Usage:
	/// final app = AppLocalizations.of(context);
	static AppLocalizations of(BuildContext context) => InheritedLocaleData.of<AppLocale, AppLocalizations>(context).translations;

	/// You can call this constructor and build your own translation instance of this locale.
	/// Constructing via the enum [AppLocale.build] is preferred.
	AppLocalizations({Map<String, Node>? overrides, PluralResolver? cardinalResolver, PluralResolver? ordinalResolver, TranslationMetadata<AppLocale, AppLocalizations>? meta})
		: assert(overrides == null, 'Set "translation_overrides: true" in order to enable this feature.'),
		  $meta = meta ?? TranslationMetadata(
		    locale: AppLocale.zhHantTw,
		    overrides: overrides ?? {},
		    cardinalResolver: cardinalResolver,
		    ordinalResolver: ordinalResolver,
		  ) {
		$meta.setFlatMapFunction(_flatMapFunction);
	}

	/// Metadata for the translations of <zh-Hant-TW>.
	@override final TranslationMetadata<AppLocale, AppLocalizations> $meta;

	/// Access flat map
	dynamic operator[](String key) => $meta.getTranslation(key);

	late final AppLocalizations _root = this; // ignore: unused_field

	AppLocalizations $copyWith({TranslationMetadata<AppLocale, AppLocalizations>? meta}) => AppLocalizations(meta: meta ?? this.$meta);

	// Translations

	/// zh-Hant-TW: '登出時未能清除部分本機資料。'
	String get logoutCleanupFailed => '登出時未能清除部分本機資料。';

	/// zh-Hant-TW: '背景登入中'
	String get signingInPreview => '背景登入中';

	/// zh-Hant-TW: '背景更新中'
	String get updatingProfilePreview => '背景更新中';

	/// zh-Hant-TW: '中山校務通'
	String get appName => '中山校務通';

	/// zh-Hant-TW: '* 修正部分裝置桌面小工具無法顯示'
	String get updateNoteContent => '* 修正部分裝置桌面小工具無法顯示';

	/// zh-Hant-TW: 'https://github.com/nsysu-code-club/NSYSU-AP This project is licensed under the terms of the MIT license: The MIT License (MIT) Copyright © 2024 NSYSU Code Club This project is Permission is hereby granted, free of charge, to any person obtaining a copy of this software and associated documentation files (the "Software"), to deal in the Software without restriction, including without limitation the rights to use, copy, modify, merge, publish, distribute, sublicense, and/or sell copies of the Software, and to permit persons to whom the Software is furnished to do so, subject to the following conditions: The above copyright notice and this permission notice shall be included in all copies or substantial portions of the Software. THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY, FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM, OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE SOFTWARE.'
	String get aboutOpenSourceContent => 'https://github.com/nsysu-code-club/NSYSU-AP\n\nThis project is licensed under the terms of the MIT license:\nThe MIT License (MIT)\n\nCopyright © 2024 NSYSU Code Club\n\nThis project is Permission is hereby granted, free of charge, to any person obtaining a copy of this software and associated documentation files (the "Software"), to deal in the Software without restriction, including without limitation the rights to use, copy, modify, merge, publish, distribute, sublicense, and/or sell copies of the Software, and to permit persons to whom the Software is furnished to do so, subject to the following conditions:\n\nThe above copyright notice and this permission notice shall be included in all copies or substantial portions of the Software.\n\nTHE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY, FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM, OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE SOFTWARE.';

	/// zh-Hant-TW: '應屆畢業生成績檢核表'
	String get graduationCheckChecklist => '應屆畢業生成績檢核表';

	/// zh-Hant-TW: '學系必修課程缺修'
	String get missingRequiredCourses => '學系必修課程缺修';

	/// zh-Hant-TW: '通識課程'
	String get generalEducationCourse => '通識課程';

	/// zh-Hant-TW: '其他：請務必依各學系之專業選修規定，或加修之雙主修／輔系規定檢查'
	String get otherEducationsCourse => '其他：請務必依各學系之專業選修規定，或加修之雙主修／輔系規定檢查';

	/// zh-Hant-TW: '檢核'
	String get check => '檢核';

	/// zh-Hant-TW: '應修學分'
	String get shouldCredits => '應修學分';

	/// zh-Hant-TW: '實得學分'
	String get actualCredits => '實得學分';

	/// zh-Hant-TW: '累計學分'
	String get totalCredits => '累計學分';

	/// zh-Hant-TW: '修習情形'
	String get practiceSituation => '修習情形';

	/// zh-Hant-TW: '點擊科目名稱可看詳細資訊'
	String get courseClickHint => '點擊科目名稱可看詳細資訊';

	/// zh-Hant-TW: '本學期已選學分視同及格預審 資料僅供參考詳細請參考校務系統'
	String get graduationCheckChecklistHint => '本學期已選學分視同及格預審\n資料僅供參考詳細請參考校務系統';

	/// zh-Hant-TW: '尚未有任畢業檢核資料'
	String get graduationCheckChecklistEmpty => '尚未有任畢業檢核資料';

	/// zh-Hant-TW: '總結'
	String get graduationCheckChecklistSummary => '總結';

	/// zh-Hant-TW: '首次登入密碼預設為身分證末六碼'
	String get firstLoginHint => '首次登入密碼預設為身分證末六碼';

	/// zh-Hant-TW: '學雜費繳費狀況查詢'
	String get tuitionAndFees => '學雜費繳費狀況查詢';

	/// zh-Hant-TW: '學生請假'
	String get studentLeave => '學生請假';

	/// zh-Hant-TW: '請假紀錄'
	String get studentLeaveRecords => '請假紀錄';

	/// zh-Hant-TW: '共 ${count} 張'
	String studentLeaveRecordsCount({required Object count}) => '共 ${count} 張';

	/// zh-Hant-TW: '查詢學期'
	String get studentLeaveSelectSemester => '查詢學期';

	/// zh-Hant-TW: '重新整理假單'
	String get studentLeaveRefresh => '重新整理假單';

	/// zh-Hant-TW: '新增假單'
	String get studentLeaveAdd => '新增假單';

	/// zh-Hant-TW: '刪除假單'
	String get studentLeaveDelete => '刪除假單';

	/// zh-Hant-TW: '確定刪除？'
	String get studentLeaveDeleteConfirmTitle => '確定刪除？';

	/// zh-Hant-TW: '刪除後無法復原，是否確定刪除這張假單？'
	String get studentLeaveDeleteConfirmContent => '刪除後無法復原，是否確定刪除這張假單？';

	/// zh-Hant-TW: '假單刪除中...'
	String get studentLeaveDeleting => '假單刪除中...';

	/// zh-Hant-TW: '假單已刪除'
	String get studentLeaveDeleteSuccess => '假單已刪除';

	/// zh-Hant-TW: '假單刪除失敗'
	String get studentLeaveDeleteFailedTitle => '假單刪除失敗';

	/// zh-Hant-TW: '假單刪除失敗，請至校務系統確認後再試。'
	String get studentLeaveDeleteFailed => '假單刪除失敗，請至校務系統確認後再試。';

	/// zh-Hant-TW: '刪除結果待確認'
	String get studentLeaveDeleteUnknownTitle => '刪除結果待確認';

	/// zh-Hant-TW: '無法確認刪除結果，請先查看更新後的請假紀錄，避免重複刪除。'
	String get studentLeaveDeleteUnknownResult => '無法確認刪除結果，請先查看更新後的請假紀錄，避免重複刪除。';

	/// zh-Hant-TW: '這學期還沒有請假紀錄'
	String get studentLeaveEmpty => '這學期還沒有請假紀錄';

	/// zh-Hant-TW: '假單編號'
	String get studentLeaveNumber => '假單編號';

	/// zh-Hant-TW: '${year}學年度第${semester}學期'
	String studentLeaveYearSemester({required Object year, required Object semester}) => '${year}學年度第${semester}學期';

	/// zh-Hant-TW: '導師確認'
	String get studentLeaveTutorStatus => '導師確認';

	/// zh-Hant-TW: '主任確認'
	String get studentLeaveChairStatus => '主任確認';

	/// zh-Hant-TW: '課程審核'
	String get studentLeaveInstructorStatus => '課程審核';

	/// zh-Hant-TW: '假別'
	String get studentLeaveType => '假別';

	/// zh-Hant-TW: '假單資料'
	String get studentLeaveRequestDetails => '假單資料';

	/// zh-Hant-TW: '請假期間'
	String get studentLeavePeriod => '請假期間';

	/// zh-Hant-TW: '共 ${duration}'
	String studentLeaveDuration({required Object duration}) => '共 ${duration}';

	/// zh-Hant-TW: '開始時間'
	String get studentLeaveStart => '開始時間';

	/// zh-Hant-TW: '結束時間'
	String get studentLeaveEnd => '結束時間';

	/// zh-Hant-TW: '請假事由'
	String get studentLeaveReason => '請假事由';

	/// zh-Hant-TW: '請輸入請假事由'
	String get studentLeaveReasonHint => '請輸入請假事由';

	/// zh-Hant-TW: '證明文件'
	String get studentLeaveAttachment => '證明文件';

	/// zh-Hant-TW: '限一份，可不附加'
	String get studentLeaveAttachmentHint => '限一份，可不附加';

	/// zh-Hant-TW: '選擇檔案'
	String get studentLeavePickAttachment => '選擇檔案';

	/// zh-Hant-TW: '移除檔案'
	String get studentLeaveRemoveAttachment => '移除檔案';

	/// zh-Hant-TW: '開啟證明檔案'
	String get studentLeaveOpenAttachment => '開啟證明檔案';

	/// zh-Hant-TW: '附件大小不能超過 ${maxSize}'
	String studentLeaveAttachmentTooLarge({required Object maxSize}) => '附件大小不能超過 ${maxSize}';

	/// zh-Hant-TW: '無法讀取此附件，請重新選擇其他檔案'
	String get studentLeaveAttachmentUnavailable => '無法讀取此附件，請重新選擇其他檔案';

	/// zh-Hant-TW: '審核進度'
	String get studentLeaveReviewProgress => '審核進度';

	/// zh-Hant-TW: '已通過'
	String get studentLeaveStatusApproved => '已通過';

	/// zh-Hant-TW: '審核中'
	String get studentLeaveStatusPending => '審核中';

	/// zh-Hant-TW: '未通過'
	String get studentLeaveStatusRejected => '未通過';

	/// zh-Hant-TW: '免審核'
	String get studentLeaveStatusNoReview => '免審核';

	/// zh-Hant-TW: '未知狀態'
	String get studentLeaveStatusUnknown => '未知狀態';

	/// zh-Hant-TW: '確認假單'
	String get studentLeaveResult => '確認假單';

	/// zh-Hant-TW: '送出前確認'
	String get studentLeaveFinalCheck => '送出前確認';

	/// zh-Hant-TW: '請假注意事項'
	String get studentLeaveNoticeTitle => '請假注意事項';

	/// zh-Hant-TW: '預覽假單'
	String get studentLeaveSubmit => '預覽假單';

	/// zh-Hant-TW: '確認送出'
	String get studentLeaveFinalSubmit => '確認送出';

	/// zh-Hant-TW: '確認送出假單'
	String get studentLeaveSubmitConfirmTitle => '確認送出假單';

	/// zh-Hant-TW: '送出後會直接送到校務系統，請確認內容正確。'
	String get studentLeaveSubmitConfirmContent => '送出後會直接送到校務系統，請確認內容正確。';

	/// zh-Hant-TW: '假單送出中...'
	String get studentLeaveSubmitting => '假單送出中...';

	/// zh-Hant-TW: '假單已送出'
	String get studentLeaveSubmitSuccess => '假單已送出';

	/// zh-Hant-TW: '假單送出失敗'
	String get studentLeaveSubmitFailedTitle => '假單送出失敗';

	/// zh-Hant-TW: '假單送出失敗，請先至校務系統確認後再重新嘗試。'
	String get studentLeaveSubmitFailed => '假單送出失敗，請先至校務系統確認後再重新嘗試。';

	/// zh-Hant-TW: '送出結果待確認'
	String get studentLeaveSubmitUnknownTitle => '送出結果待確認';

	/// zh-Hant-TW: '無法確認送出結果，請先查詢請假紀錄，避免重複送出。'
	String get studentLeaveSubmitUnknownResult => '無法確認送出結果，請先查詢請假紀錄，避免重複送出。';

	/// zh-Hant-TW: '請假系統登入失敗，請確認帳號密碼或稍後再試。'
	String get studentLeaveLoginFailed => '請假系統登入失敗，請確認帳號密碼或稍後再試。';

	/// zh-Hant-TW: '結束時間需晚於開始時間'
	String get studentLeaveTimeInvalid => '結束時間需晚於開始時間';

	/// zh-Hant-TW: '學雜費與在學證明'
	String get tuitionAndCert => '學雜費與在學證明';

	/// zh-Hant-TW: '金額：${amount} 繳費日期：${date}'
	String tuitionAndFeesItemTitleFormat({required Object amount, required Object date}) => '金額：${amount}\n繳費日期：${date}';

	/// zh-Hant-TW: '入學指南'
	String get admissionGuide => '入學指南';

	/// zh-Hant-TW: '點擊可查看收據或繳費單'
	String get tuitionAndFeesPageHint => '點擊可查看收據或繳費單';

	/// zh-Hant-TW: '請選擇匯出方式'
	String get tuitionAndFeesPageDialogTitle => '請選擇匯出方式';

	/// zh-Hant-TW: '學年度'
	String get courseYear => '學年度';

	/// zh-Hant-TW: '選課小助手'
	String get courseSelector => '選課小助手';

	/// zh-Hant-TW: '碩專暑'
	String get continuingSummerEducationProgram => '碩專暑';

	/// zh-Hant-TW: '上學期'
	String get fallSemester => '上學期';

	/// zh-Hant-TW: '下學期'
	String get springSemester => '下學期';

	/// zh-Hant-TW: '暑假'
	String get summerSemester => '暑假';

	/// zh-Hant-TW: '碩專暑'
	String get continuingSummerEducationProgramShort => '碩專暑';

	/// zh-Hant-TW: '上'
	String get fallSemesterShort => '上';

	/// zh-Hant-TW: '下'
	String get springSemesterShort => '下';

	/// zh-Hant-TW: '暑'
	String get summerSemesterShort => '暑';

	/// zh-Hant-TW: 'Oops！查無任何學雜費資料哦～😋'
	String get tuitionAndFeesEmpty => 'Oops！查無任何學雜費資料哦～😋';

	/// zh-Hant-TW: '尚未載入課表，點擊查看'
	String get courseNotLoaded => '尚未載入課表，點擊查看';

	/// zh-Hant-TW: '部分科目為授課老師開放成績查詢 並非最終成績'
	String get hasPreScoreHint => '部分科目為授課老師開放成績查詢 並非最終成績';

	/// zh-Hant-TW: '請先填寫確認表單再進行登入 若填寫完畢仍無法登入 點擊右上角透過其他瀏覽器填寫(ex. Chrome)'
	String get pleaseConfirmForm => '請先填寫確認表單再進行登入\n若填寫完畢仍無法登入 點擊右上角透過其他瀏覽器填寫(ex. Chrome)';

	/// zh-Hant-TW: '開啟瀏覽器填寫'
	String get openBrowserToFill => '開啟瀏覽器填寫';

	/// zh-Hant-TW: '分'
	String get minute => '分';

	/// zh-Hant-TW: '進站中'
	String get busArriving => '進站中';

	/// zh-Hant-TW: '將到站'
	String get busComingSoon => '將到站';

	/// zh-Hant-TW: '表定 ${time}'
	String busScheduledTime({required Object time}) => '表定\n${time}';

	/// zh-Hant-TW: '已離站'
	String get busDeparted => '已離站';

	/// zh-Hant-TW: '未行駛'
	String get busNotOperating => '未行駛';

	/// zh-Hant-TW: '目前無車輛'
	String get busNoLiveBus => '目前無車輛';

	/// zh-Hant-TW: '拖車小幫手'
	String get towCarHelper => '拖車小幫手';

	/// zh-Hant-TW: '訂閱區域'
	String get subscriptionArea => '訂閱區域';

	/// zh-Hant-TW: '最新消息'
	String get towCarNews => '最新消息';

	/// zh-Hant-TW: '訂閱區域'
	String get towCarSubscriptionArea => '訂閱區域';

	/// zh-Hant-TW: '狀況回報'
	String get towCarAlertReport => '狀況回報';

	/// zh-Hant-TW: '可信度'
	String get credibility => '可信度';

	/// zh-Hant-TW: '多少人看過'
	String get viewCounts => '多少人看過';

	/// zh-Hant-TW: '發布時間'
	String get publishTime => '發布時間';

	/// zh-Hant-TW: '警報內容'
	String get alertContent => '警報內容';

	/// zh-Hant-TW: '回報區域'
	String get notificationArea => '回報區域';

	/// zh-Hant-TW: '上傳圖片'
	String get uploadImage => '上傳圖片';

	/// zh-Hant-TW: '全部區域'
	String get allArea => '全部區域';

	/// zh-Hant-TW: '處理中...'
	String get processing => '處理中...';

	/// zh-Hant-TW: '請提供照片'
	String get pleaseProvideImage => '請提供照片';

	/// zh-Hant-TW: '拖車小幫手系統 可透過此功能回報校園狀況 如果同意使用此系統 將透過中山大學校務系統的帳號密碼作為驗證機制 建立基本資料(不包含密碼)在我們的伺服器 一切將遵守雙平台商店隱私政策運作 回報時會以不具名提供資訊在此系統 影音則是公開上傳至 Imgur 任何資訊都會經過審查並非直接發佈 若同意以上資訊請點擊下方按鈕'
	String get towCarUploadPolicy => '拖車小幫手系統\n\n可透過此功能回報校園狀況\n如果同意使用此系統\n將透過中山大學校務系統的帳號密碼作為驗證機制\n建立基本資料(不包含密碼)在我們的伺服器\n一切將遵守雙平台商店隱私政策運作\n\n回報時會以不具名提供資訊在此系統\n影音則是公開上傳至 Imgur\n任何資訊都會經過審查並非直接發佈\n若同意以上資訊請點擊下方按鈕';

	/// zh-Hant-TW: '同意並開始上傳'
	String get agreeAndUpload => '同意並開始上傳';

	/// zh-Hant-TW: '尚未取得定位權限'
	String get notLocationPermissionHint => '尚未取得定位權限';

	/// zh-Hant-TW: '您的位置尚未在學校附近，無法發布'
	String get locationNotNearSchool => '您的位置尚未在學校附近，無法發布';

	/// zh-Hant-TW: '未知時間'
	String get unknownTime => '未知時間';

	/// zh-Hant-TW: '成功'
	String get success => '成功';

	/// zh-Hant-TW: '確認'
	String get optionComfirm => '確認';

	/// zh-Hant-TW: '取消'
	String get optionCancel => '取消';

	/// zh-Hant-TW: '將使用瀏覽器開啟外部網站，是否繼續？'
	String get openingBrowserContent => '將使用瀏覽器開啟外部網站，是否繼續？';

	/// zh-Hant-TW: '開啟外部網站'
	String get openingBrowserTitle => '開啟外部網站';

	/// zh-Hant-TW: '不安全的連結，請確認網址是否正確'
	String get visitingUnSafeLink => '不安全的連結，請確認網址是否正確';

	late final AppLocalizationsEnrollCertificateZhHantTw enrollCertificate = AppLocalizationsEnrollCertificateZhHantTw.internal(_root);
}

// Path: enrollCertificate
class AppLocalizationsEnrollCertificateZhHantTw {
	AppLocalizationsEnrollCertificateZhHantTw.internal(this._root);

	final AppLocalizations _root; // ignore: unused_field

	// Translations

	/// zh-Hant-TW: '在學證明'
	String get title => '在學證明';

	/// zh-Hant-TW: '重新提取'
	String get regenerate => '重新提取';

	/// zh-Hant-TW: '重新執行'
	String get retry => '重新執行';

	/// zh-Hant-TW: '下載／匯出'
	String get download => '下載／匯出';

	/// zh-Hant-TW: '在學證明'
	String get fileName => '在學證明';

	/// zh-Hant-TW: '正在讀取已儲存的在學證明...'
	String get loadingCached => '正在讀取已儲存的在學證明...';

	/// zh-Hant-TW: '正在向校方系統提取在學證明...'
	String get retrieving => '正在向校方系統提取在學證明...';

	/// zh-Hant-TW: '找不到目前帳號，請先登入 App 後再取得在學證明。'
	String get missingAccount => '找不到目前帳號，請先登入 App 後再取得在學證明。';

	/// zh-Hant-TW: '找不到目前登入帳密，請先重新登入 App 後再重新提取。'
	String get missingCredentials => '找不到目前登入帳密，請先重新登入 App 後再重新提取。';

	/// zh-Hant-TW: '已取得文件，但無法更新本機快取。'
	String get saveFailed => '已取得文件，但無法更新本機快取。';

	/// zh-Hant-TW: '尚未取得在學證明，請重新執行。'
	String get notObtained => '尚未取得在學證明，請重新執行。';

	/// zh-Hant-TW: '校方系統回應逾時，請稍後重新提取。'
	String get requestTimedOut => '校方系統回應逾時，請稍後重新提取。';

	/// zh-Hant-TW: '無法從校方系統取得在學證明，請確認網路後重試。'
	String get requestFailed => '無法從校方系統取得在學證明，請確認網路後重試。';

	/// zh-Hant-TW: '校方系統未回傳有效的在學證明 PDF，請確認帳密或稍後重試。'
	String get invalidResponse => '校方系統未回傳有效的在學證明 PDF，請確認帳密或稍後重試。';

	/// zh-Hant-TW: '無法下載／匯出在學證明，請稍後再試。'
	String get downloadFailed => '無法下載／匯出在學證明，請稍後再試。';

	/// zh-Hant-TW: '無法開啟瀏覽器，請再試一次。'
	String get openBrowserFailed => '無法開啟瀏覽器，請再試一次。';

	/// zh-Hant-TW: '網路註冊'
	String get registrationTitle => '網路註冊';

	/// zh-Hant-TW: '校方未提供在學證明。請在註冊系統確認並補填必要資料，完成後再重新提取。'
	String get registrationRequired => '校方未提供在學證明。請在註冊系統確認並補填必要資料，完成後再重新提取。';

	/// zh-Hant-TW: '無法安全地清除先前的註冊系統工作階段。為保護帳號資料，請關閉此頁後再試一次，或改用外部瀏覽器。'
	String get registrationSessionUnavailable => '無法安全地清除先前的註冊系統工作階段。為保護帳號資料，請關閉此頁後再試一次，或改用外部瀏覽器。';

	/// zh-Hant-TW: '完成填寫，重新提取'
	String get registrationComplete => '完成填寫，重新提取';
}

/// The flat map containing all translations for locale <zh-Hant-TW>.
/// Only for edge cases! For simple maps, use the map function of this library.
///
/// The Dart AOT compiler has issues with very large switch statements,
/// so the map is split into smaller functions (512 entries each).
extension on AppLocalizations {
	dynamic _flatMapFunction(String path) {
		return switch (path) {
			'logoutCleanupFailed' => '登出時未能清除部分本機資料。',
			'signingInPreview' => '背景登入中',
			'updatingProfilePreview' => '背景更新中',
			'appName' => '中山校務通',
			'updateNoteContent' => '* 修正部分裝置桌面小工具無法顯示',
			'aboutOpenSourceContent' => 'https://github.com/nsysu-code-club/NSYSU-AP\n\nThis project is licensed under the terms of the MIT license:\nThe MIT License (MIT)\n\nCopyright © 2024 NSYSU Code Club\n\nThis project is Permission is hereby granted, free of charge, to any person obtaining a copy of this software and associated documentation files (the "Software"), to deal in the Software without restriction, including without limitation the rights to use, copy, modify, merge, publish, distribute, sublicense, and/or sell copies of the Software, and to permit persons to whom the Software is furnished to do so, subject to the following conditions:\n\nThe above copyright notice and this permission notice shall be included in all copies or substantial portions of the Software.\n\nTHE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY, FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM, OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE SOFTWARE.',
			'graduationCheckChecklist' => '應屆畢業生成績檢核表',
			'missingRequiredCourses' => '學系必修課程缺修',
			'generalEducationCourse' => '通識課程',
			'otherEducationsCourse' => '其他：請務必依各學系之專業選修規定，或加修之雙主修／輔系規定檢查',
			'check' => '檢核',
			'shouldCredits' => '應修學分',
			'actualCredits' => '實得學分',
			'totalCredits' => '累計學分',
			'practiceSituation' => '修習情形',
			'courseClickHint' => '點擊科目名稱可看詳細資訊',
			'graduationCheckChecklistHint' => '本學期已選學分視同及格預審\n資料僅供參考詳細請參考校務系統',
			'graduationCheckChecklistEmpty' => '尚未有任畢業檢核資料',
			'graduationCheckChecklistSummary' => '總結',
			'firstLoginHint' => '首次登入密碼預設為身分證末六碼',
			'tuitionAndFees' => '學雜費繳費狀況查詢',
			'studentLeave' => '學生請假',
			'studentLeaveRecords' => '請假紀錄',
			'studentLeaveRecordsCount' => ({required Object count}) => '共 ${count} 張',
			'studentLeaveSelectSemester' => '查詢學期',
			'studentLeaveRefresh' => '重新整理假單',
			'studentLeaveAdd' => '新增假單',
			'studentLeaveDelete' => '刪除假單',
			'studentLeaveDeleteConfirmTitle' => '確定刪除？',
			'studentLeaveDeleteConfirmContent' => '刪除後無法復原，是否確定刪除這張假單？',
			'studentLeaveDeleting' => '假單刪除中...',
			'studentLeaveDeleteSuccess' => '假單已刪除',
			'studentLeaveDeleteFailedTitle' => '假單刪除失敗',
			'studentLeaveDeleteFailed' => '假單刪除失敗，請至校務系統確認後再試。',
			'studentLeaveDeleteUnknownTitle' => '刪除結果待確認',
			'studentLeaveDeleteUnknownResult' => '無法確認刪除結果，請先查看更新後的請假紀錄，避免重複刪除。',
			'studentLeaveEmpty' => '這學期還沒有請假紀錄',
			'studentLeaveNumber' => '假單編號',
			'studentLeaveYearSemester' => ({required Object year, required Object semester}) => '${year}學年度第${semester}學期',
			'studentLeaveTutorStatus' => '導師確認',
			'studentLeaveChairStatus' => '主任確認',
			'studentLeaveInstructorStatus' => '課程審核',
			'studentLeaveType' => '假別',
			'studentLeaveRequestDetails' => '假單資料',
			'studentLeavePeriod' => '請假期間',
			'studentLeaveDuration' => ({required Object duration}) => '共 ${duration}',
			'studentLeaveStart' => '開始時間',
			'studentLeaveEnd' => '結束時間',
			'studentLeaveReason' => '請假事由',
			'studentLeaveReasonHint' => '請輸入請假事由',
			'studentLeaveAttachment' => '證明文件',
			'studentLeaveAttachmentHint' => '限一份，可不附加',
			'studentLeavePickAttachment' => '選擇檔案',
			'studentLeaveRemoveAttachment' => '移除檔案',
			'studentLeaveOpenAttachment' => '開啟證明檔案',
			'studentLeaveAttachmentTooLarge' => ({required Object maxSize}) => '附件大小不能超過 ${maxSize}',
			'studentLeaveAttachmentUnavailable' => '無法讀取此附件，請重新選擇其他檔案',
			'studentLeaveReviewProgress' => '審核進度',
			'studentLeaveStatusApproved' => '已通過',
			'studentLeaveStatusPending' => '審核中',
			'studentLeaveStatusRejected' => '未通過',
			'studentLeaveStatusNoReview' => '免審核',
			'studentLeaveStatusUnknown' => '未知狀態',
			'studentLeaveResult' => '確認假單',
			'studentLeaveFinalCheck' => '送出前確認',
			'studentLeaveNoticeTitle' => '請假注意事項',
			'studentLeaveSubmit' => '預覽假單',
			'studentLeaveFinalSubmit' => '確認送出',
			'studentLeaveSubmitConfirmTitle' => '確認送出假單',
			'studentLeaveSubmitConfirmContent' => '送出後會直接送到校務系統，請確認內容正確。',
			'studentLeaveSubmitting' => '假單送出中...',
			'studentLeaveSubmitSuccess' => '假單已送出',
			'studentLeaveSubmitFailedTitle' => '假單送出失敗',
			'studentLeaveSubmitFailed' => '假單送出失敗，請先至校務系統確認後再重新嘗試。',
			'studentLeaveSubmitUnknownTitle' => '送出結果待確認',
			'studentLeaveSubmitUnknownResult' => '無法確認送出結果，請先查詢請假紀錄，避免重複送出。',
			'studentLeaveLoginFailed' => '請假系統登入失敗，請確認帳號密碼或稍後再試。',
			'studentLeaveTimeInvalid' => '結束時間需晚於開始時間',
			'tuitionAndCert' => '學雜費與在學證明',
			'tuitionAndFeesItemTitleFormat' => ({required Object amount, required Object date}) => '金額：${amount}\n繳費日期：${date}',
			'admissionGuide' => '入學指南',
			'tuitionAndFeesPageHint' => '點擊可查看收據或繳費單',
			'tuitionAndFeesPageDialogTitle' => '請選擇匯出方式',
			'courseYear' => '學年度',
			'courseSelector' => '選課小助手',
			'continuingSummerEducationProgram' => '碩專暑',
			'fallSemester' => '上學期',
			'springSemester' => '下學期',
			'summerSemester' => '暑假',
			'continuingSummerEducationProgramShort' => '碩專暑',
			'fallSemesterShort' => '上',
			'springSemesterShort' => '下',
			'summerSemesterShort' => '暑',
			'tuitionAndFeesEmpty' => 'Oops！查無任何學雜費資料哦～😋',
			'courseNotLoaded' => '尚未載入課表，點擊查看',
			'hasPreScoreHint' => '部分科目為授課老師開放成績查詢 並非最終成績',
			'pleaseConfirmForm' => '請先填寫確認表單再進行登入\n若填寫完畢仍無法登入 點擊右上角透過其他瀏覽器填寫(ex. Chrome)',
			'openBrowserToFill' => '開啟瀏覽器填寫',
			'minute' => '分',
			'busArriving' => '進站中',
			'busComingSoon' => '將到站',
			'busScheduledTime' => ({required Object time}) => '表定\n${time}',
			'busDeparted' => '已離站',
			'busNotOperating' => '未行駛',
			'busNoLiveBus' => '目前無車輛',
			'towCarHelper' => '拖車小幫手',
			'subscriptionArea' => '訂閱區域',
			'towCarNews' => '最新消息',
			'towCarSubscriptionArea' => '訂閱區域',
			'towCarAlertReport' => '狀況回報',
			'credibility' => '可信度',
			'viewCounts' => '多少人看過',
			'publishTime' => '發布時間',
			'alertContent' => '警報內容',
			'notificationArea' => '回報區域',
			'uploadImage' => '上傳圖片',
			'allArea' => '全部區域',
			'processing' => '處理中...',
			'pleaseProvideImage' => '請提供照片',
			'towCarUploadPolicy' => '拖車小幫手系統\n\n可透過此功能回報校園狀況\n如果同意使用此系統\n將透過中山大學校務系統的帳號密碼作為驗證機制\n建立基本資料(不包含密碼)在我們的伺服器\n一切將遵守雙平台商店隱私政策運作\n\n回報時會以不具名提供資訊在此系統\n影音則是公開上傳至 Imgur\n任何資訊都會經過審查並非直接發佈\n若同意以上資訊請點擊下方按鈕',
			'agreeAndUpload' => '同意並開始上傳',
			'notLocationPermissionHint' => '尚未取得定位權限',
			'locationNotNearSchool' => '您的位置尚未在學校附近，無法發布',
			'unknownTime' => '未知時間',
			'success' => '成功',
			'optionComfirm' => '確認',
			'optionCancel' => '取消',
			'openingBrowserContent' => '將使用瀏覽器開啟外部網站，是否繼續？',
			'openingBrowserTitle' => '開啟外部網站',
			'visitingUnSafeLink' => '不安全的連結，請確認網址是否正確',
			'enrollCertificate.title' => '在學證明',
			'enrollCertificate.regenerate' => '重新提取',
			'enrollCertificate.retry' => '重新執行',
			'enrollCertificate.download' => '下載／匯出',
			'enrollCertificate.fileName' => '在學證明',
			'enrollCertificate.loadingCached' => '正在讀取已儲存的在學證明...',
			'enrollCertificate.retrieving' => '正在向校方系統提取在學證明...',
			'enrollCertificate.missingAccount' => '找不到目前帳號，請先登入 App 後再取得在學證明。',
			'enrollCertificate.missingCredentials' => '找不到目前登入帳密，請先重新登入 App 後再重新提取。',
			'enrollCertificate.saveFailed' => '已取得文件，但無法更新本機快取。',
			'enrollCertificate.notObtained' => '尚未取得在學證明，請重新執行。',
			'enrollCertificate.requestTimedOut' => '校方系統回應逾時，請稍後重新提取。',
			'enrollCertificate.requestFailed' => '無法從校方系統取得在學證明，請確認網路後重試。',
			'enrollCertificate.invalidResponse' => '校方系統未回傳有效的在學證明 PDF，請確認帳密或稍後重試。',
			'enrollCertificate.downloadFailed' => '無法下載／匯出在學證明，請稍後再試。',
			'enrollCertificate.openBrowserFailed' => '無法開啟瀏覽器，請再試一次。',
			'enrollCertificate.registrationTitle' => '網路註冊',
			'enrollCertificate.registrationRequired' => '校方未提供在學證明。請在註冊系統確認並補填必要資料，完成後再重新提取。',
			'enrollCertificate.registrationSessionUnavailable' => '無法安全地清除先前的註冊系統工作階段。為保護帳號資料，請關閉此頁後再試一次，或改用外部瀏覽器。',
			'enrollCertificate.registrationComplete' => '完成填寫，重新提取',
			_ => null,
		};
	}
}

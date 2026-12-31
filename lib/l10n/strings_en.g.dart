///
/// Generated file. Do not edit.
///
// coverage:ignore-file
// ignore_for_file: type=lint, unused_import
// dart format off

import 'package:flutter/widgets.dart';
import 'package:intl/intl.dart';
import 'package:slang/generated.dart';
import 'strings.g.dart';

// Path: <root>
class AppLocalizationsEn extends AppLocalizations with BaseTranslations<AppLocale, AppLocalizations> {
	/// You can call this constructor and build your own translation instance of this locale.
	/// Constructing via the enum [AppLocale.build] is preferred.
	AppLocalizationsEn({Map<String, Node>? overrides, PluralResolver? cardinalResolver, PluralResolver? ordinalResolver, TranslationMetadata<AppLocale, AppLocalizations>? meta})
		: assert(overrides == null, 'Set "translation_overrides: true" in order to enable this feature.'),
		  $meta = meta ?? TranslationMetadata(
		    locale: AppLocale.en,
		    overrides: overrides ?? {},
		    cardinalResolver: cardinalResolver,
		    ordinalResolver: ordinalResolver,
		  ),
		  super(cardinalResolver: cardinalResolver, ordinalResolver: ordinalResolver) {
		super.$meta.setFlatMapFunction($meta.getTranslation); // copy base translations to super.$meta
		$meta.setFlatMapFunction(_flatMapFunction);
	}

	/// Metadata for the translations of <en>.
	@override final TranslationMetadata<AppLocale, AppLocalizations> $meta;

	/// Access flat map
	@override dynamic operator[](String key) => $meta.getTranslation(key) ?? super.$meta.getTranslation(key);

	late final AppLocalizationsEn _root = this; // ignore: unused_field

	@override 
	AppLocalizationsEn $copyWith({TranslationMetadata<AppLocale, AppLocalizations>? meta}) => AppLocalizationsEn(meta: meta ?? this.$meta);

	// Translations
	@override String get logoutCleanupFailed => 'Some local data could not be cleared during sign-out.';
	@override String get signingInPreview => 'Background sign-in…';
	@override String get updatingProfilePreview => 'Background update…';
	@override String get appName => 'NSYSU AP';
	@override String get updateNoteContent => '* Fix part of device home widget error.';
	@override String get aboutOpenSourceContent => 'https://github.com/nsysu-code-club/NSYSU-AP\n\nThis project is licensed under the terms of the MIT license:\nThe MIT License (MIT)\n\nCopyright © 2024 NSYSU Code Club\n\nThis project is Permission is hereby granted, free of charge, to any person obtaining a copy of this software and associated documentation files (the "Software"), to deal in the Software without restriction, including without limitation the rights to use, copy, modify, merge, publish, distribute, sublicense, and/or sell copies of the Software, and to permit persons to whom the Software is furnished to do so, subject to the following conditions:\n\nThe above copyright notice and this permission notice shall be included in all copies or substantial portions of the Software.\n\nTHE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY, FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM, OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE SOFTWARE.';
	@override String get graduationCheckChecklist => 'Graduation check checklist';
	@override String get missingRequiredCourses => 'Missing Required Courses';
	@override String get generalEducationCourse => 'General Education Courses';
	@override String get otherEducationsCourse => 'Other Education Courses';
	@override String get check => 'Check';
	@override String get shouldCredits => 'Should Credits';
	@override String get actualCredits => 'Actual Credits';
	@override String get totalCredits => 'Total Credits';
	@override String get practiceSituation => 'Practice Situation';
	@override String get courseClickHint => 'Click subject show more.';
	@override String get graduationCheckChecklistHint => 'The selected credits for this semester are considered as passing prequalification.\nThe information is for reference only. Please refer to the school service system.';
	@override String get graduationCheckChecklistEmpty => 'No graduation check information yet';
	@override String get graduationCheckChecklistSummary => 'Summary';
	@override String get firstLoginHint => 'For first-time login, please fill in the last six number of your ID as your password';
	@override String get tuitionAndFees => 'Tuition Payment Status';
	@override String get studentLeave => 'Student Leave';
	@override String get studentLeaveRecords => 'Leave Records';
	@override String studentLeaveRecordsCount({required Object count}) => '${count} total';
	@override String get studentLeaveSelectSemester => 'Semester';
	@override String get studentLeaveRefresh => 'Refresh leave records';
	@override String get studentLeaveAdd => 'New Leave Request';
	@override String get studentLeaveDelete => 'Delete Leave Request';
	@override String get studentLeaveDeleteConfirmTitle => 'Delete this leave request?';
	@override String get studentLeaveDeleteConfirmContent => 'This cannot be undone. Do you want to delete this leave request?';
	@override String get studentLeaveDeleting => 'Deleting leave request...';
	@override String get studentLeaveDeleteSuccess => 'Leave request deleted';
	@override String get studentLeaveDeleteFailedTitle => 'Leave deletion failed';
	@override String get studentLeaveDeleteFailed => 'Leave deletion failed. Please check the school system before trying again.';
	@override String get studentLeaveDeleteUnknownTitle => 'Deletion needs confirmation';
	@override String get studentLeaveDeleteUnknownResult => 'The deletion result is unknown. Check the refreshed list before trying again.';
	@override String get studentLeaveEmpty => 'No leave records for this semester';
	@override String get studentLeaveNumber => 'Request No.';
	@override String studentLeaveYearSemester({required Object year, required Object semester}) => 'Academic Year ${year}, Semester ${semester}';
	@override String get studentLeaveTutorStatus => 'Tutor';
	@override String get studentLeaveChairStatus => 'Department Chair';
	@override String get studentLeaveInstructorStatus => 'Instructor';
	@override String get studentLeaveType => 'Leave Type';
	@override String get studentLeaveRequestDetails => 'Request Details';
	@override String get studentLeavePeriod => 'Leave Period';
	@override String studentLeaveDuration({required Object duration}) => 'Total ${duration}';
	@override String get studentLeaveStart => 'Start Time';
	@override String get studentLeaveEnd => 'End Time';
	@override String get studentLeaveReason => 'Reason';
	@override String get studentLeaveReasonHint => 'Enter the reason for leave';
	@override String get studentLeaveAttachment => 'Proof Attachment';
	@override String get studentLeaveAttachmentHint => 'One file only, optional';
	@override String get studentLeavePickAttachment => 'Choose File';
	@override String get studentLeaveRemoveAttachment => 'Remove File';
	@override String get studentLeaveOpenAttachment => 'Open proof attachment';
	@override String studentLeaveAttachmentTooLarge({required Object maxSize}) => 'Attachment size must not exceed ${maxSize}';
	@override String get studentLeaveAttachmentUnavailable => 'Could not read this attachment. Please choose another file.';
	@override String get studentLeaveReviewProgress => 'Review Progress';
	@override String get studentLeaveStatusApproved => 'Approved';
	@override String get studentLeaveStatusPending => 'In review';
	@override String get studentLeaveStatusRejected => 'Rejected';
	@override String get studentLeaveStatusNoReview => 'No review';
	@override String get studentLeaveStatusUnknown => 'Unknown status';
	@override String get studentLeaveResult => 'Leave Confirmation';
	@override String get studentLeaveFinalCheck => 'Final Check';
	@override String get studentLeaveNoticeTitle => 'Important Leave Information';
	@override String get studentLeaveSubmit => 'Review Request';
	@override String get studentLeaveFinalSubmit => 'Confirm Submit';
	@override String get studentLeaveSubmitConfirmTitle => 'Submit Leave Request';
	@override String get studentLeaveSubmitConfirmContent => 'This will submit the request to the school system. Please confirm the details are correct.';
	@override String get studentLeaveSubmitting => 'Submitting leave request...';
	@override String get studentLeaveSubmitSuccess => 'Leave request submitted';
	@override String get studentLeaveSubmitFailedTitle => 'Leave request failed';
	@override String get studentLeaveSubmitFailed => 'Leave request submission failed. Please check the school system before trying again.';
	@override String get studentLeaveSubmitUnknownTitle => 'Submission needs confirmation';
	@override String get studentLeaveSubmitUnknownResult => 'The submission result is unknown. Check your leave records before submitting again.';
	@override String get studentLeaveLoginFailed => 'Could not log in to the leave system. Please check your account or try again later.';
	@override String get studentLeaveTimeInvalid => 'End time must be later than start time';
	@override String get tuitionAndCert => 'Tuition & Enrollment Cert';
	@override String tuitionAndFeesItemTitleFormat({required Object amount, required Object date}) => 'Amount：${amount}\nDate of Payment：${date}';
	@override String get admissionGuide => 'Admission Guide';
	@override String get tuitionAndFeesPageHint => 'Click to view the receipt or fees bill';
	@override String get tuitionAndFeesPageDialogTitle => 'Pick method of export.';
	@override String get courseYear => 'Year';
	@override String get courseSelector => 'Course Selector Helper';
	@override String get continuingSummerEducationProgram => 'Continuing Summer Education Program';
	@override String get fallSemester => 'Fall Semester';
	@override String get springSemester => 'Spring Semester';
	@override String get summerSemester => 'Summer Semester';
	@override String get continuingSummerEducationProgramShort => 'Continuing Summer';
	@override String get fallSemesterShort => 'Fall';
	@override String get springSemesterShort => 'Spring';
	@override String get summerSemesterShort => 'Summer';
	@override String get tuitionAndFeesEmpty => 'Oops！No tuition and fees data～😋';
	@override String get courseNotLoaded => 'Timetable not loaded yet, tap to view';
	@override String get hasPreScoreHint => 'Some subjects have scores available for preview, but are not final.';
	@override String get pleaseConfirmForm => 'Please fill out confirm form before login.\nIf you still can\'t log in after filling in, please click on the upper right corner to fill in through other browsers (ex. Chrome)';
	@override String get openBrowserToFill => 'Open browser to fill';
	@override String get minute => 'Min';
	@override String get busArriving => 'Arriving';
	@override String get busComingSoon => 'Coming\nSoon';
	@override String busScheduledTime({required Object time}) => 'Scheduled\n${time}';
	@override String get busDeparted => 'Departed';
	@override String get busNotOperating => 'Not\nOperating';
	@override String get busNoLiveBus => 'No live bus';
	@override String get towCarHelper => 'Tow Car Helper';
	@override String get subscriptionArea => 'Subscription Area';
	@override String get towCarNews => 'News';
	@override String get towCarSubscriptionArea => 'Subscription';
	@override String get towCarAlertReport => 'Report';
	@override String get credibility => 'Credibility';
	@override String get viewCounts => 'views';
	@override String get publishTime => 'Publish Time';
	@override String get alertContent => 'Content';
	@override String get notificationArea => 'Report Area';
	@override String get uploadImage => 'Upload Image';
	@override String get allArea => 'All Area';
	@override String get processing => 'Processing...';
	@override String get pleaseProvideImage => 'Please Provide Image';
	@override String get towCarUploadPolicy => '拖車小幫手系統\n\n可透過此功能回報校園狀況\n如果同意使用此系統\n將透過中山大學校務系統的帳號密碼作為驗證機制\n建立基本資料(不包含密碼)在我們的伺服器\n一切將遵守雙平台商店隱私政策運作\n\n回報時會以不具名提供資訊在此系統\n影音則是公開上傳至 Imgur\n任何資訊都會經過審查並非直接發佈\n若同意以上資訊請點擊下方按鈕';
	@override String get agreeAndUpload => 'Agree and Upload';
	@override String get notLocationPermissionHint => 'Not Location Permission';
	@override String get locationNotNearSchool => 'Your location not in school, can\'t publish.';
	@override String get unknownTime => 'Unknown Time';
	@override String get success => 'Success';
	@override String get optionComfirm => 'Confirm';
	@override String get optionCancel => 'Cancel';
	@override String get openingBrowserContent => 'This will open an external website in your browser. Continue?';
	@override String get openingBrowserTitle => 'Open External Website';
	@override String get visitingUnSafeLink => 'Unsafe link. Please confirm the URL is correct.';
	@override late final _AppLocalizationsEnrollCertificateEn enrollCertificate = _AppLocalizationsEnrollCertificateEn._(_root);
}

// Path: enrollCertificate
class _AppLocalizationsEnrollCertificateEn extends AppLocalizationsEnrollCertificateZhHantTw {
	_AppLocalizationsEnrollCertificateEn._(AppLocalizationsEn root) : this._root = root, super.internal(root);

	final AppLocalizationsEn _root; // ignore: unused_field

	// Translations
	@override String get title => 'Certificate of Enrollment';
	@override String get regenerate => 'Retrieve Again';
	@override String get retry => 'Try Again';
	@override String get download => 'Download / Export';
	@override String get fileName => 'Certificate of Enrollment';
	@override String get loadingCached => 'Loading the saved certificate...';
	@override String get retrieving => 'Retrieving the certificate from the university system...';
	@override String get missingAccount => 'No account was found. Sign in to the app before obtaining a certificate.';
	@override String get missingCredentials => 'No saved credentials were found. Sign in to the app again before retrieving a new certificate.';
	@override String get saveFailed => 'The document was retrieved, but the local cache could not be updated.';
	@override String get notObtained => 'The certificate has not been obtained. Please try again.';
	@override String get requestTimedOut => 'The university system timed out. Please try retrieving the certificate later.';
	@override String get requestFailed => 'The certificate could not be retrieved. Check your connection and try again.';
	@override String get invalidResponse => 'The university system did not return a valid certificate PDF. Check your credentials or try again later.';
	@override String get downloadFailed => 'The certificate could not be downloaded or exported. Please try again later.';
	@override String get openBrowserFailed => 'Could not open the browser. Please try again.';
	@override String get registrationTitle => 'Online Registration';
	@override String get registrationRequired => 'The university did not issue a certificate. Check and complete any required information in the registration system, then retrieve the certificate again.';
	@override String get registrationSessionUnavailable => 'The previous registration session could not be cleared safely. To protect your account, close this page and try again, or use an external browser.';
	@override String get registrationComplete => 'Finished — Retrieve Again';
}

/// The flat map containing all translations for locale <en>.
/// Only for edge cases! For simple maps, use the map function of this library.
///
/// The Dart AOT compiler has issues with very large switch statements,
/// so the map is split into smaller functions (512 entries each).
extension on AppLocalizationsEn {
	dynamic _flatMapFunction(String path) {
		return switch (path) {
			'logoutCleanupFailed' => 'Some local data could not be cleared during sign-out.',
			'signingInPreview' => 'Background sign-in…',
			'updatingProfilePreview' => 'Background update…',
			'appName' => 'NSYSU AP',
			'updateNoteContent' => '* Fix part of device home widget error.',
			'aboutOpenSourceContent' => 'https://github.com/nsysu-code-club/NSYSU-AP\n\nThis project is licensed under the terms of the MIT license:\nThe MIT License (MIT)\n\nCopyright © 2024 NSYSU Code Club\n\nThis project is Permission is hereby granted, free of charge, to any person obtaining a copy of this software and associated documentation files (the "Software"), to deal in the Software without restriction, including without limitation the rights to use, copy, modify, merge, publish, distribute, sublicense, and/or sell copies of the Software, and to permit persons to whom the Software is furnished to do so, subject to the following conditions:\n\nThe above copyright notice and this permission notice shall be included in all copies or substantial portions of the Software.\n\nTHE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY, FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM, OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE SOFTWARE.',
			'graduationCheckChecklist' => 'Graduation check checklist',
			'missingRequiredCourses' => 'Missing Required Courses',
			'generalEducationCourse' => 'General Education Courses',
			'otherEducationsCourse' => 'Other Education Courses',
			'check' => 'Check',
			'shouldCredits' => 'Should Credits',
			'actualCredits' => 'Actual Credits',
			'totalCredits' => 'Total Credits',
			'practiceSituation' => 'Practice Situation',
			'courseClickHint' => 'Click subject show more.',
			'graduationCheckChecklistHint' => 'The selected credits for this semester are considered as passing prequalification.\nThe information is for reference only. Please refer to the school service system.',
			'graduationCheckChecklistEmpty' => 'No graduation check information yet',
			'graduationCheckChecklistSummary' => 'Summary',
			'firstLoginHint' => 'For first-time login, please fill in the last six number of your ID as your password',
			'tuitionAndFees' => 'Tuition Payment Status',
			'studentLeave' => 'Student Leave',
			'studentLeaveRecords' => 'Leave Records',
			'studentLeaveRecordsCount' => ({required Object count}) => '${count} total',
			'studentLeaveSelectSemester' => 'Semester',
			'studentLeaveRefresh' => 'Refresh leave records',
			'studentLeaveAdd' => 'New Leave Request',
			'studentLeaveDelete' => 'Delete Leave Request',
			'studentLeaveDeleteConfirmTitle' => 'Delete this leave request?',
			'studentLeaveDeleteConfirmContent' => 'This cannot be undone. Do you want to delete this leave request?',
			'studentLeaveDeleting' => 'Deleting leave request...',
			'studentLeaveDeleteSuccess' => 'Leave request deleted',
			'studentLeaveDeleteFailedTitle' => 'Leave deletion failed',
			'studentLeaveDeleteFailed' => 'Leave deletion failed. Please check the school system before trying again.',
			'studentLeaveDeleteUnknownTitle' => 'Deletion needs confirmation',
			'studentLeaveDeleteUnknownResult' => 'The deletion result is unknown. Check the refreshed list before trying again.',
			'studentLeaveEmpty' => 'No leave records for this semester',
			'studentLeaveNumber' => 'Request No.',
			'studentLeaveYearSemester' => ({required Object year, required Object semester}) => 'Academic Year ${year}, Semester ${semester}',
			'studentLeaveTutorStatus' => 'Tutor',
			'studentLeaveChairStatus' => 'Department Chair',
			'studentLeaveInstructorStatus' => 'Instructor',
			'studentLeaveType' => 'Leave Type',
			'studentLeaveRequestDetails' => 'Request Details',
			'studentLeavePeriod' => 'Leave Period',
			'studentLeaveDuration' => ({required Object duration}) => 'Total ${duration}',
			'studentLeaveStart' => 'Start Time',
			'studentLeaveEnd' => 'End Time',
			'studentLeaveReason' => 'Reason',
			'studentLeaveReasonHint' => 'Enter the reason for leave',
			'studentLeaveAttachment' => 'Proof Attachment',
			'studentLeaveAttachmentHint' => 'One file only, optional',
			'studentLeavePickAttachment' => 'Choose File',
			'studentLeaveRemoveAttachment' => 'Remove File',
			'studentLeaveOpenAttachment' => 'Open proof attachment',
			'studentLeaveAttachmentTooLarge' => ({required Object maxSize}) => 'Attachment size must not exceed ${maxSize}',
			'studentLeaveAttachmentUnavailable' => 'Could not read this attachment. Please choose another file.',
			'studentLeaveReviewProgress' => 'Review Progress',
			'studentLeaveStatusApproved' => 'Approved',
			'studentLeaveStatusPending' => 'In review',
			'studentLeaveStatusRejected' => 'Rejected',
			'studentLeaveStatusNoReview' => 'No review',
			'studentLeaveStatusUnknown' => 'Unknown status',
			'studentLeaveResult' => 'Leave Confirmation',
			'studentLeaveFinalCheck' => 'Final Check',
			'studentLeaveNoticeTitle' => 'Important Leave Information',
			'studentLeaveSubmit' => 'Review Request',
			'studentLeaveFinalSubmit' => 'Confirm Submit',
			'studentLeaveSubmitConfirmTitle' => 'Submit Leave Request',
			'studentLeaveSubmitConfirmContent' => 'This will submit the request to the school system. Please confirm the details are correct.',
			'studentLeaveSubmitting' => 'Submitting leave request...',
			'studentLeaveSubmitSuccess' => 'Leave request submitted',
			'studentLeaveSubmitFailedTitle' => 'Leave request failed',
			'studentLeaveSubmitFailed' => 'Leave request submission failed. Please check the school system before trying again.',
			'studentLeaveSubmitUnknownTitle' => 'Submission needs confirmation',
			'studentLeaveSubmitUnknownResult' => 'The submission result is unknown. Check your leave records before submitting again.',
			'studentLeaveLoginFailed' => 'Could not log in to the leave system. Please check your account or try again later.',
			'studentLeaveTimeInvalid' => 'End time must be later than start time',
			'tuitionAndCert' => 'Tuition & Enrollment Cert',
			'tuitionAndFeesItemTitleFormat' => ({required Object amount, required Object date}) => 'Amount：${amount}\nDate of Payment：${date}',
			'admissionGuide' => 'Admission Guide',
			'tuitionAndFeesPageHint' => 'Click to view the receipt or fees bill',
			'tuitionAndFeesPageDialogTitle' => 'Pick method of export.',
			'courseYear' => 'Year',
			'courseSelector' => 'Course Selector Helper',
			'continuingSummerEducationProgram' => 'Continuing Summer Education Program',
			'fallSemester' => 'Fall Semester',
			'springSemester' => 'Spring Semester',
			'summerSemester' => 'Summer Semester',
			'continuingSummerEducationProgramShort' => 'Continuing Summer',
			'fallSemesterShort' => 'Fall',
			'springSemesterShort' => 'Spring',
			'summerSemesterShort' => 'Summer',
			'tuitionAndFeesEmpty' => 'Oops！No tuition and fees data～😋',
			'courseNotLoaded' => 'Timetable not loaded yet, tap to view',
			'hasPreScoreHint' => 'Some subjects have scores available for preview, but are not final.',
			'pleaseConfirmForm' => 'Please fill out confirm form before login.\nIf you still can\'t log in after filling in, please click on the upper right corner to fill in through other browsers (ex. Chrome)',
			'openBrowserToFill' => 'Open browser to fill',
			'minute' => 'Min',
			'busArriving' => 'Arriving',
			'busComingSoon' => 'Coming\nSoon',
			'busScheduledTime' => ({required Object time}) => 'Scheduled\n${time}',
			'busDeparted' => 'Departed',
			'busNotOperating' => 'Not\nOperating',
			'busNoLiveBus' => 'No live bus',
			'towCarHelper' => 'Tow Car Helper',
			'subscriptionArea' => 'Subscription Area',
			'towCarNews' => 'News',
			'towCarSubscriptionArea' => 'Subscription',
			'towCarAlertReport' => 'Report',
			'credibility' => 'Credibility',
			'viewCounts' => 'views',
			'publishTime' => 'Publish Time',
			'alertContent' => 'Content',
			'notificationArea' => 'Report Area',
			'uploadImage' => 'Upload Image',
			'allArea' => 'All Area',
			'processing' => 'Processing...',
			'pleaseProvideImage' => 'Please Provide Image',
			'towCarUploadPolicy' => '拖車小幫手系統\n\n可透過此功能回報校園狀況\n如果同意使用此系統\n將透過中山大學校務系統的帳號密碼作為驗證機制\n建立基本資料(不包含密碼)在我們的伺服器\n一切將遵守雙平台商店隱私政策運作\n\n回報時會以不具名提供資訊在此系統\n影音則是公開上傳至 Imgur\n任何資訊都會經過審查並非直接發佈\n若同意以上資訊請點擊下方按鈕',
			'agreeAndUpload' => 'Agree and Upload',
			'notLocationPermissionHint' => 'Not Location Permission',
			'locationNotNearSchool' => 'Your location not in school, can\'t publish.',
			'unknownTime' => 'Unknown Time',
			'success' => 'Success',
			'optionComfirm' => 'Confirm',
			'optionCancel' => 'Cancel',
			'openingBrowserContent' => 'This will open an external website in your browser. Continue?',
			'openingBrowserTitle' => 'Open External Website',
			'visitingUnSafeLink' => 'Unsafe link. Please confirm the URL is correct.',
			'enrollCertificate.title' => 'Certificate of Enrollment',
			'enrollCertificate.regenerate' => 'Retrieve Again',
			'enrollCertificate.retry' => 'Try Again',
			'enrollCertificate.download' => 'Download / Export',
			'enrollCertificate.fileName' => 'Certificate of Enrollment',
			'enrollCertificate.loadingCached' => 'Loading the saved certificate...',
			'enrollCertificate.retrieving' => 'Retrieving the certificate from the university system...',
			'enrollCertificate.missingAccount' => 'No account was found. Sign in to the app before obtaining a certificate.',
			'enrollCertificate.missingCredentials' => 'No saved credentials were found. Sign in to the app again before retrieving a new certificate.',
			'enrollCertificate.saveFailed' => 'The document was retrieved, but the local cache could not be updated.',
			'enrollCertificate.notObtained' => 'The certificate has not been obtained. Please try again.',
			'enrollCertificate.requestTimedOut' => 'The university system timed out. Please try retrieving the certificate later.',
			'enrollCertificate.requestFailed' => 'The certificate could not be retrieved. Check your connection and try again.',
			'enrollCertificate.invalidResponse' => 'The university system did not return a valid certificate PDF. Check your credentials or try again later.',
			'enrollCertificate.downloadFailed' => 'The certificate could not be downloaded or exported. Please try again later.',
			'enrollCertificate.openBrowserFailed' => 'Could not open the browser. Please try again.',
			'enrollCertificate.registrationTitle' => 'Online Registration',
			'enrollCertificate.registrationRequired' => 'The university did not issue a certificate. Check and complete any required information in the registration system, then retrieve the certificate again.',
			'enrollCertificate.registrationSessionUnavailable' => 'The previous registration session could not be cleared safely. To protect your account, close this page and try again, or use an external browser.',
			'enrollCertificate.registrationComplete' => 'Finished — Retrieve Again',
			_ => null,
		};
	}
}

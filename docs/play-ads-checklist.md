# Finzo: ads checklist before publishing (Android)

Written 4 December 2026. Menu names in AdMob and Play Console change, so read what each page says.

## 1. What the app shows

| Ad | Where | When |
| --- | --- | --- |
| Banner | Above the bottom bar on the four main tabs | Always, except during ad-free time |
| Full screen (interstitial) | After a task is finished | After every 3rd new transaction, or after an export; at least 3 minutes apart |
| Video (rewarded) | More > "Remove ads for 24 hours" | Only when the user asks for it |

There is no ad when the app opens or closes, and none on the Bank SMS screens. Nothing waits for an ad:
saving a transaction and exporting never depend on an ad.

The numbers are in `lib/services/mobile_ads_config.dart`. Showing more full-screen ads can earn more at
first, but AdMob limits how often they may appear
([guidance](https://support.google.com/admob/answer/6201362)) and users uninstall apps that interrupt them.

## 2. AdMob

- [ ] **Privacy & messaging:** create the European regulations message for Finzo and **publish** it. The app
      already asks for it; without a published message there is nothing to show. Add the privacy policy
      address when asked.
- [ ] Offer a US states message too if AdMob suggests it.
- [ ] After Finzo is live on Play, link the AdMob app to its store listing.
- [ ] Put the `app-ads.txt` line AdMob gives you on the developer website shown on the Play listing.
- [ ] Finish the payment profile and identity checks, so earnings can be paid.
- [ ] **Never tap your own real ads.** To use the release build on your own phone, add that phone's test ID
      to `testDeviceIds` in `mobile_ads_config.dart`. The ID is printed in `adb logcat` when the first ad is
      requested.

## 3. Play Console

- [ ] App content > Ads: answer **Yes, my app contains ads**.
- [ ] App content > Advertising ID: **Yes**, used for advertising (add analytics or fraud prevention if the
      form and AdMob's data disclosure call for it).
- [ ] Data safety: declare what the AdMob software collects and shares
      ([Google's list](https://developers.google.com/admob/android/privacy/play-data-disclosure)).
- [ ] Privacy policy: publish the app's current text at a public web address.
- [ ] Target audience: do not include children. Ads in apps for children have stricter rules.

## 4. Build

With automatic bank SMS reading (needs Google's approval first, see `play-sms-submission.md`):

```powershell
flutter build appbundle
```

Without the SMS permission:

```powershell
flutter build appbundle --dart-define=FINZO_SMS=false
```

Only release builds use the real ad units. `flutter run` and debug builds show Google's test ads.
Raise the version code in `pubspec.yaml` for every upload.

## 5. Check before release

- [ ] Install from a Play testing track and see that the banner appears.
- [ ] Add three transactions: a full-screen ad follows the third.
- [ ] Export to Excel with the internet off: the file is still saved.
- [ ] More > "Remove ads for 24 hours": watch the video, and the banner goes away.

New ad units can be slow to fill, so an empty banner in the first days is not always a fault.

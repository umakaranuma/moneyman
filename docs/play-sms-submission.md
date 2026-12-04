# Finzo: sending the SMS version to Google Play

Written 4 December 2026. Google changes these rules, so read the linked pages again before you send.

**Approval is not guaranteed.** Finzo also works without SMS, and Google defines core functionality as the
app's main purpose, without which the app is broken. That is the weakest part of the request.

## 1. The two builds

Version with automatic SMS reading (asks for `READ_SMS`):

```powershell
flutter build appbundle --dart-define=FINZO_SMS=true
```

Version without any SMS permission (paste and share only):

```powershell
flutter build appbundle
```

The one setting changes both the app screens and the Android permission. Debug builds (`flutter run`) read
SMS without the setting, so you can test; add `--dart-define=FINZO_SMS=false` to try the other version.
Release builds read SMS only with `FINZO_SMS=true`. Every upload needs a version code higher than the last
one (`version:` in `pubspec.yaml`).

## 2. Before you send

- [ ] Test with real bank and wallet messages on a phone you control. So far every test message was invented.
      The sender names in `lib/features/sms_import/domain/sms_senders.dart` are guesses and must be checked.
- [ ] Run the release build on a real phone. The SMS release build has only been checked for its permissions.
- [ ] Publish the privacy policy at a public web address. Use the text the **SMS build** shows in the app.
      Confirm the publisher name ("Fynux") and the contact email.
- [ ] Change the store description (section 3).
- [ ] Update the Data safety form (section 4).
- [ ] Record the video (section 6).

## 3. Store listing

Google says the app description must prominently document and promote the core feature
([policy](https://support.google.com/googleplay/android-developer/answer/9888170)). SMS tracking has to be
near the top, not one line at the end. Draft:

Short description:

> Track spending from Sri Lankan bank SMS and manage your budget in rupees.

Start of the full description:

> **Money management from your bank SMS, made for Sri Lanka.**
> Turn on automatic reading, tick your banks and wallets, and Finzo lists new transactions from their SMS
> alerts. You check each one, change what you need, and add it. Spending, budgets and charts update from
> what you add.
>
> - Reads only the senders you choose, when you open Finzo
> - Messages are read on your phone and are not uploaded or used for ads
> - You can turn it off at any time, or paste and share messages instead
> - Works with English alerts

Only list bank names after you have tested their real messages. Add a screenshot of the review screen.
Do not suggest that the banks support or approve Finzo.

## 4. Data safety form

- SMS are read and processed only on the phone. Google does not count on-device-only processing as
  "collection" ([help](https://support.google.com/googleplay/android-developer/answer/10787469)).
- Finzo shows AdMob ads. Declare what the AdMob software collects and shares.
- SMS data must never be used for advertising or other purposes. Keep it that way in later changes.

## 5. Permissions declaration form

Play Console shows it during the release, or under **App content**
([help](https://support.google.com/googleplay/android-developer/answer/9214102)).

| Item | Answer |
| --- | --- |
| Core functionality | SMS-based money management ([exception list](https://support.google.com/googleplay/android-developer/answer/10208820)) |
| Permission | `READ_SMS` only |
| Sign-in | No account is needed: "All functionality is available without special access" |
| Video | YouTube link (preferred) or a cloud storage link to the video file |
| Instructions | Section 7 |

If the form asks why, you can use this. Read it first and keep only what is true for you.

> Finzo is a money manager for users in Sri Lanka. Banks and mobile wallets there send transaction alerts by
> SMS, and Finzo turns those alerts into entries in the user's budget. READ_SMS is needed to find new alerts
> without the user copying each one. Reading is off until the user turns it on after an in-app explanation.
> Finzo lists only senders with a name (not phone numbers) and reads only the senders the user ticks:
> recent messages when the app is opened, and an older month when the user opens that month, up to 12 months
> back. Reading happens only while the app is in use. Parsing happens on the device. SMS content is not uploaded,
> shared or used for advertising. Nothing is saved until the user confirms it. We do not request
> RECEIVE_SMS or SEND_SMS. Pasting and sharing a message stay available for users who do not give SMS
> access, but they need a manual step for every transaction, so they cannot provide automatic tracking.

**Risk:** Google gives the exception only when there is no alternative method. A reviewer may decide that
paste and share is an alternative. The policy also asks apps to accommodate users who refuse a permission,
which is why Finzo keeps both.

## 6. Video

Google's page gives no length limit or required scenes. A short video showing this is a sensible choice:

1. Open Finzo. In More > Configuration > Main Currency, select LKR.
2. Open More > Bank SMS, accept the first explanation, and tap **Turn on**.
3. Show the whole explanation screen slowly, then tap **Agree and continue**.
4. Tap **Allow** on Android's SMS question.
5. Show the sender list. Tick the banks and tap **Start reading**.
6. Show the found transactions, edit one, and tap **Add**. Go back a month with the month bar and show the
   **New** and **Added** lists.
7. Show it in the Transactions list and in Analytics.
8. Show the menu: **Choose senders** and **Turn off automatic reading**.

Never record real messages. On an emulator you can create invented ones before recording:

```powershell
& "$env:LOCALAPPDATA\Android\Sdk\platform-tools\adb.exe" -s emulator-5554 emu sms send COMBANK "Purchase at CORNER SHOP KANDY for LKR 1,200.00 on 03/12/26 has been debited from your A/C ending 7710. Avl Bal LKR 18,204.10"
```

Change the date in the message to a recent one.

## 7. Instructions for the reviewer

> No account is needed.
> 1. Open Finzo, then More > Configuration > Main Currency, and select "LKR (Rs.)", even if it is already shown.
> 2. Go to More > Bank SMS and tap Continue.
> 3. Tap "Turn on", read the explanation, tap "Agree and continue", and allow SMS.
> 4. Tick the senders and tap "Start reading". Only SMS from named senders appear; phone numbers are never listed.
> 5. A test phone without Sri Lankan bank SMS will show no transactions. The video shows the full flow.
>    To see how a message is read, open the menu (top right), tap "Type a message" and enter:
>    "Purchase at CORNER SHOP KANDY for LKR 1,200.00 on 03/12/26 has been debited from your A/C ending 7710."

## 8. During review, and if Google says no

- Review can take several weeks, and the release waits as "pending publication".
- If you must publish something urgent, or Google rejects the request: remove the permission and roll out a
  new release. Here that means building **without** `FINZO_SMS`, with a higher version code, and replacing the
  SMS build on every track where you put it. Update the declaration, the store description and the public
  privacy policy to match.
- The review result goes by email to the account owner and contact address.

## 9. Not covered

- iPhone: iOS does not let apps read SMS. iPhone users can only paste or share.
- Sinhala and Tamil messages.
- Reading in the background. A new message is found when the user opens Finzo.

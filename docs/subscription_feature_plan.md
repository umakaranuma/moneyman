# Subscription Protection in Finzo: Integration Plan

Source: *SubSprint Product, UI/UX & Technical Specification v1.0*. The features are taken from it and built **inside Finzo**, not as a new app.

## 1. How the spec translates to Finzo

| Spec says | In Finzo |
|---|---|
| Kotlin + Jetpack Compose | Keep Flutter |
| Room + DataStore | Keep Hive: new boxes for subscriptions and events; preferences in the `settings` box |
| `java.time`, AlarmManager, WorkManager | Pure Dart date logic and the existing `flutter_local_notifications` |
| Own bottom nav (Home, Sprints, Add, Insights, Settings) | Keep the current 4 tabs; add a **Subscriptions** entry under More and an alert card on the Transactions tab |
| Home dashboard and Sprints list | One Subscriptions screen: summary and "Needs attention" on top, Active / Cancelled / Expired below |
| Indigo, dark-first palette | Keep `AppColors` and both themes; use amber for approaching and red for critical deadlines |
| SubSprint onboarding (3 panels) | A first-use empty state on the Subscriptions screen |
| Settings screen | A "Subscription reminders" screen for defaults, permission status and a test notification |

`AppColors.success` is blue and `AppColors.error` is orange, so the countdown badge needs its own green and red tokens.

## 2. What Finzo already has

| Need | Existing code | Verdict |
|---|---|---|
| Local storage | `services/storage_service.dart` (Hive, JSON maps) | Reuse the pattern |
| Notifications, boot receiver, exact-alarm permission | `services/notification_service.dart`, `AndroidManifest.xml`, `proguard-rules.pro` | Reuse, with a new channel |
| Tap-to-open routing | `services/notification_navigation_handler.dart`, `screens/main_navigation.dart` | Extend |
| Currencies | `CurrencyType` in `models/account.dart` | Reuse |
| Opening billing pages | `url_launcher`, https query already declared | Reuse |
| CSV export and sharing | `share_plus`, `path_provider`, the downloads channel in `MainActivity.kt` | Reuse |
| Charts | `fl_chart` | Reuse |
| `ReminderType.package` | `models/reminder.dart` | Replaced by Subscriptions; old records are converted (section 4a) |
| Backup / restore | `screens/backup_screen.dart`, hidden in More | Not usable yet |
| Pro / billing | `screens/upgrade_screen.dart`; no billing package | Not usable yet |

## 3. New module

```
lib/features/subscriptions/
  domain/        subscription.dart, subscription_event.dart,
                 billing_cycle.dart (pure date maths), reminder_config.dart
  data/          subscription_repository.dart, provider_catalog.dart
  services/      subscription_reminder_scheduler.dart
  presentation/
    screens/     subscriptions_screen.dart, add_edit_subscription_screen.dart,
                 subscription_detail_screen.dart, subscription_settings_screen.dart
    widgets/     subscription_card.dart, countdown_badge.dart,
                 provider_picker.dart, renewal_alert_card.dart
    bottom_sheets/ cancel_confirmation_sheet.dart
assets/subscriptions/providers.json
test/features/subscriptions/
```

## 4. Changes to existing files

| File | Change |
|---|---|
| `pubspec.yaml` | Register `assets/subscriptions/` |
| `lib/main.dart` | `SubscriptionRepository.init()`; reschedule reminders on start and resume |
| `core/router/app_router.dart` | Routes for list, add, edit, detail, settings |
| `screens/more_screen.dart` | "Subscriptions" tile |
| `features/home/presentation/screens/home_screen.dart` | Alert card below `SummaryCard`, shown only when a deadline is within 7 days |
| `services/notification_service.dart` | A `subscriptions` channel and a schedule method that accepts a payload |
| `services/notification_navigation_handler.dart` | Subscription ID range, checked **before** `id >= 10000` |
| `screens/main_navigation.dart` | Open the subscription detail from a tap |
| `services/storage_service.dart` | `clearAllData()` also clears the new boxes |
| Privacy policy and help screens | Describe subscription data and reminder limits |

Existing transaction, account, general reminder and loan data needs no migration. Package reminders are converted.

## 4a. Package reminders become subscriptions

A package (activation date, expiry date) is a subscription that does not renew. The current add/edit reminder screen only saves general reminders, so package records can only come from older versions. Opening one there and saving turns it into a general reminder and loses the expiry date.

| Package reminder | Subscription |
|---|---|
| `title` | `displayName`, provider "Custom" |
| `activationDate` | `purchaseDate` (creation date if empty) |
| `expiryDate` | `nextRenewalDate` |
| `note`, `label` | `notes` |
| (none) | `billingCycleType` = one-time |
| (none) | `amountMinorUnits` empty; currency = default |
| (none) | `status` = active, or expired if the date has passed |

- Add a **one-time (does not renew)** billing cycle. It becomes expired after its date and is never rolled forward.
- Price is optional, because converted records have none. Records without a price are left out of totals and cannot count as savings.
- Convert automatically at start-up. Build the subscription id from the reminder id so a repeat run creates no duplicates.
- Save the subscription and schedule its alerts first, then cancel the old notifications and delete the old reminder.
- Records without an expiry date stay as they are.
- Run the conversion only once phase 2 scheduling exists, so no one loses an alert. The one-time cycle itself belongs to phase 1.

## 5. Data model

**Subscription:** id, providerId, displayName, iconAsset, amountMinorUnits, currencyCode, purchaseDate, billingCycleType, customInterval, nextRenewalDate, cancellationDeadline, status, sprintModeEnabled, reminderConfig, billingManagementUrl, notes, createdAt, updatedAt, cancellationConfirmedAt, cancellationEvidenceNote.

**SubscriptionEvent:** id, subscriptionId, type (created, renewed, kept, cancelled, savingConfirmed, paused), date, amountMinorUnits, currencyCode, linkedTransactionId.

`pausedAt` is added to the subscription for "Pause tracking".

## 6. Rules that must hold

- **Month ends:** calculate each renewal from the original anchor date and clamp to the month's last day (31 Jan, 28 Feb, 31 Mar). Do not reuse `ReminderService._normalizeRecurringStart`: `DateTime(y, m + 1, 31)` overflows into the following month.
- **Two dates:** renewal date and cancellation deadline are stored separately; the countdown says which one it shows.
- **Reminders:** 7 days, 48 h, 24 h and 6 h before the deadline, each switchable. Schedule one-shot alerts for the next two cycles and top up on app open.
- **Notification IDs:** start at 1,000,000, with a fixed block per subscription. Put the subscription id and deadline date in the payload, because the launch de-duplication compares `id|payload`.
- **Not full-screen:** the existing `scheduleReminderNotification` is alarm style with a full-screen intent. Four of those per cycle is too aggressive.
- **Cancellation:** opening the billing page never changes status. Only the confirmation sheet does.
- **Savings:** "estimated" at confirmed cancellation; "confirmed" only after the renewal date passes and the user says no charge happened.
- **Passed deadline:** ask the user what happened. Never assume renewed or cancelled.
- **Currencies:** integer minor units (JPY has none); totals per currency, never summed together.

## 7. Link to the money manager

When a renewal is kept or charged, offer **Record as expense**.

- `Transaction` has no currency field and the ledger is shown in the default currency. If the subscription currency differs (USD plan, LKR ledger), ask for the amount actually charged. Never copy the number across.
- Store the transaction id on the event, not on `Transaction`: the edit screen rebuilds the object from its own fields and would drop a new one.
- Never post automatically.

## 8. Phases

| Phase | Contents | Done when |
|---|---|---|
| 1. Tracking | Model, date maths with tests, repository, provider catalog, add/edit, list, detail, billing link, cancel confirmation, More tile | A subscription can be added, reviewed and marked cancelled; date tests pass |
| 2. Reminders | Channel, scheduling, rescheduling, tap routing, defaults, snooze, test notification, permission states | Alerts arrive on a real device, including after reboot |
| 3. Insights | Home alert card, event history, savings, per-currency summary, record as expense, CSV export | Totals match the event history |
| 4. Pro (decide later) | Play Billing, widget, notification-based detection, usage pulse | Separate review of Play policy first |

Release after phases 1 and 2 at the earliest: without reminders the feature misses its main purpose.

## 9. Decisions and risks

- **Free limit of 2 subscriptions:** do not enforce it until billing exists, or users hit a wall they cannot pay to pass.
- **Ads:** Finzo uses AdMob, so the spec's privacy wording cannot be copied as "nothing leaves the device". Keep ads off the cancellation flow.
- **Provider links:** every billing URL in `providers.json` must be checked by hand and carry a last-verified date.
- **Notification listener and usage access:** both need native Android code and add Play review risk to an existing app.
- **Permissions at launch:** Finzo already requests notification permission at start-up, unlike the spec. Changing that is optional and separate.
- **Time zone:** `NotificationService` fixes the zone to `Asia/Colombo`. One-shot reminders built from device time keep the right moment, but the existing daily 05:30 and 21:00 reminders follow Colombo time for users elsewhere.
- **Tests:** `test/widget_test.dart` is still the Flutter counter template and does not match this app.

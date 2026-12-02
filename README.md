# OpenTracker

A judgement-free personal measurement and tracking app for Android. It stays on your phone.

- **Trackers are built from modules**: Yes/No, Number, Duration, Choice and Flag. A tracker is a title plus at least one module, so what you track is up to you.
- **Home** is a calendar and one list of every entry, newest first, with timers.
- **Statistics** shows activity on a heat calendar, trends, amounts, goals, patterns and relations between trackers.
- **Journal** is a page for each day.
- **Jalali and Gregorian** calendars, English and Persian.
- **Private**: no account, no sync, no backend, and no INTERNET permission in the release build. Entries are stored on the device. Backups are plain JSON or Excel files you save yourself.

Manual input only: there are no wearable, Health or API integrations.

## Building

Flutter (stable) and the Android SDK are needed.

```
flutter pub get
flutter build apk --debug
```

The source repository doesn't include the Flaticon icon files its license doesn't allow offering: see [ICONS.md](ICONS.md) for where to get them before building. A release build also needs your own signing key in `android/key.properties`.

## License

GPL-3.0-or-later. See [LICENSE](LICENSE) and [NOTICE.md](NOTICE.md) for what the GPL doesn't cover (third-party icons and fonts, the OpenTracker name and logo).

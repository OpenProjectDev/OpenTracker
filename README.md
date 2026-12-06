# OpenTracker

A judgement-free personal measurement and tracking app for Android. It stays on your phone.

- **Trackers are built from modules**: Yes/No, Number, Duration, Choice and Flag. A tracker is a title plus at least one module, so what you track is up to you.
- **Home** is a calendar and one list of every entry, newest first, with timers.
- **Statistics** shows activity on a heat calendar, trends, amounts, goals, patterns and relations between trackers.
- **Journal** is a page for each day.
- **Jalali and Gregorian** calendars, English and Persian.
- **Private**: no account, no sync, no backend, and no INTERNET permission in the release build. Entries are stored on the device. Backups are plain JSON or Excel files you save yourself.

Manual input only: there are no wearable, Health or API integrations.

## We're looking for testers

OpenTracker is in closed testing on Google Play, and it needs testers before it can launch. If you have an Android phone and a Google account, you can help:

1. Sign in to Google, then join the testers group: [groups.google.com/g/openprojectdev](https://groups.google.com/g/openprojectdev)
2. Opt in to the test, using the same Google account: [play.google.com/apps/testing/com.openproject.opentracker](https://play.google.com/apps/testing/com.openproject.opentracker)
3. [Install OpenTracker from Google Play](https://play.google.com/store/apps/details?id=com.openproject.opentracker), and stay opted in.

Using the app normally is all it takes. Bugs and ideas are welcome in [Issues](https://github.com/OpenProjectDev/OpenTracker/issues).

## Building

Flutter (stable) and the Android SDK are needed.

```
flutter pub get
flutter build apk --debug
```

The source repository doesn't include the Flaticon icon files its license doesn't allow offering: see [ICONS.md](ICONS.md) for where to get them before building. A release build also needs your own signing key in `android/key.properties`.

## License

GPL-3.0-or-later. See [LICENSE](LICENSE) and [NOTICE.md](NOTICE.md) for what the GPL doesn't cover (third-party icons and fonts, the OpenTracker name and logo).

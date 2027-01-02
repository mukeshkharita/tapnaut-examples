# Tapnaut examples

Real apps tested with [Tapnaut](https://mukeshkharita.github.io/tapnaut/), the agentic testing
tool for mobile apps, on GitHub's own machines. Everything here is public: the workflows, the
tests, and the reports of every run (each run's **Artifacts**, on its page under Actions, kept for
30 days: screenshots of every step, the element list on each screen, videos, the exploration report).

## Android: Sample Calls on an emulator

[`android/sample-calls`](android/sample-calls) is a small app with a bit of everything: calls and
notifications, a video, a backend to sync with, contacts, and a Device screen that shows what the app
sees (how it was opened, its permissions, location, dark mode, text size, language, rotation).
[`.github/workflows/android-sample.yml`](.github/workflows/android-sample.yml) builds it and runs
[`tests/android-sample`](tests/android-sample) on an emulator on every change, with no AI:

| Test | What it shows |
|---|---|
| [`01-notifications`](tests/android-sample/01-notifications.yaml) | A call answered from its notification, an inline reply, a notification gone |
| [`02-lock-screen`](tests/android-sample/02-lock-screen.yaml) | A full-screen call over the lock screen, Doze, lock and unlock |
| [`03-lifecycle`](tests/android-sample/03-lifecycle.yaml) | Home, recent apps, swiped away, killed, a long press |
| [`04-network`](tests/android-sample/04-network.yaml) | The network steps, seen by the app's online indicator |
| [`05-video`](tests/android-sample/05-video.yaml) | Video that moves, pauses and goes black (`check_moving`, `check_still`, `check_not_blank`) |
| [`06-backend`](tests/android-sample/06-backend.yaml) | Seed and check the backend around the app's Sync |
| [`07-basics`](tests/android-sample/07-basics.yaml) | Typing, scrolling, checks, a second screen |
| [`08-logs`](tests/android-sample/08-logs.yaml) | The app's log: text, pattern, count, tag, level, absent |
| [`09-web-and-phone`](tests/android-sample/09-web-and-phone.yaml) | A browser and the phone in one test |
| [`10-device`](tests/android-sample/10-device.yaml) | **New:** deep links, permissions, fake location, dark mode, text size, rotation, language, clipboard, performance |
| [`11-mock`](tests/android-sample/11-mock.yaml) | **New:** fake backend answers (an error, other JSON) through a mock server |
| [`12-blocks-and-checks`](tests/android-sample/12-blocks-and-checks.yaml) | **New:** `repeat`, `retry` and `if` blocks; visual and accessibility checks |
| [`13-more-steps`](tests/android-sample/13-more-steps.yaml) | **New:** `stress` (background, rotation, relaunch), `filmstrip`, `pinch`, `check_ux` |
| [`14-photo`](tests/android-sample/14-photo.yaml) | **New:** a photo put in the gallery (`add_media`) |
| [`15-game`](tests/android-sample/15-game.yaml) | **New:** text only the picture shows (`ocr`), and a pinch the app answers to |

[`tests/android-flaky`](tests/android-flaky) shows `--retries`: a test that fails once, then passes,
reported as flaky.

[`ci/check_features.py`](ci/check_features.py) checks the commands that test files can't cover, here and
on iOS: `--shard`, `--repair`, `tapnaut bug`, `--live`, `tapnaut inspect`, and on Android the MCP tools and
`--parallel` on two emulators.

The steps marked **New** are on Tapnaut's main branch and ship in 0.4.

## iOS: Sample Shop on an iPhone simulator

[`ios/sample-shop`](ios/sample-shop) is a small SwiftUI app (search, a product page with sizes, a
cart with a total, an order). [`.github/workflows/ios-sample.yml`](.github/workflows/ios-sample.yml)
builds it in a minute or two and runs [`tests/ios-sample`](tests/ios-sample) (Face ID, photos, fake backend
answers and OCR among them), `ci/check_features.py` and a crawler exploration on every change.

## iOS: Wikipedia on an iPhone simulator

[`.github/workflows/ios-wikipedia.yml`](.github/workflows/ios-wikipedia.yml) runs on a free GitHub
macOS runner:

1. builds the open-source [Wikipedia iOS app](https://github.com/wikimedia/wikipedia-ios) for the
   simulator (the 2026.10.13 release: later ones need Xcode 27, which GitHub runners don't have yet),
2. installs Tapnaut and sets up its simulator helper (`tapnaut ios setup`),
3. runs [`tests/ios-wikipedia/search.yaml`](tests/ios-wikipedia/search.yaml): skip the welcome
   screens, search for "Taj Mahal", open the article, check its text,
4. explores the app with the crawler (`tapnaut explore --explorer crawl`, no AI).

No AI, no API keys, no secrets. Reports: the run's artifact, as above.

Started by hand for now: **Actions → iOS · Wikipedia → Run workflow**, or locally on a Mac with Xcode:
`bash ci/run-ios.sh`.

`ci/tapnaut-*.tar.gz` is the Tapnaut package being tested (built from its main
branch, so it can be ahead of [PyPI](https://pypi.org/project/tapnaut/)), so a fix can be tried here before it's released.

## Licence

MIT. Wikipedia is © Wikimedia Foundation and contributors, under its own licence; it is built
from its public source and is not part of this repository.

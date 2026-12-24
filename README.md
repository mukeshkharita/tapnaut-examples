# Tapnaut examples

Real apps tested with [Tapnaut](https://mukeshkharita.github.io/tapnaut/), the agentic testing
tool for mobile apps, on GitHub's own machines. Everything here is public: the workflows, the
tests, and the reports of every run.

## iOS: Sample Shop on an iPhone simulator

[`ios/sample-shop`](ios/sample-shop) is a small SwiftUI app (search, a product page with sizes, a
cart with a total, an order). [`.github/workflows/ios-sample.yml`](.github/workflows/ios-sample.yml)
builds it in a minute or two and runs [`tests/ios-sample`](tests/ios-sample) plus a crawler
exploration on every change. Reports: `reports` branch, `ios-sample/<run number>/`.

## iOS: Wikipedia on an iPhone simulator

[`.github/workflows/ios-wikipedia.yml`](.github/workflows/ios-wikipedia.yml) runs on a free GitHub
macOS runner:

1. builds the open-source [Wikipedia iOS app](https://github.com/wikimedia/wikipedia-ios) for the
   simulator (the 2026.10.13 release: later ones need Xcode 27, which GitHub runners don't have yet),
2. installs Tapnaut and sets up its simulator helper (`tapnaut ios setup`),
3. runs [`tests/ios-wikipedia/search.yaml`](tests/ios-wikipedia/search.yaml): skip the welcome
   screens, search for "Taj Mahal", open the article, check its text,
4. explores the app with the crawler (`tapnaut explore --explorer crawl`, no AI).

No AI, no API keys, no secrets. Reports (screenshots of every step, the element list on each
screen, videos, the exploration report) are published to the
[`reports`](../../tree/reports) branch under `ios/<run number>/`.

Started by hand for now: **Actions → iOS · Wikipedia → Run workflow**, or locally on a Mac with Xcode:
`bash ci/run-ios.sh`.

`ci/tapnaut-*.tar.gz` is the Tapnaut package being tested (the same code as on
[PyPI](https://pypi.org/project/tapnaut/)), so a fix can be tried here before it's released.

## Licence

MIT. Wikipedia is © Wikimedia Foundation and contributors, under its own licence; it is built
from its public source and is not part of this repository.

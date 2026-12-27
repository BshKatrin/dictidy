#!/bin/zsh
set -euo pipefail
cd "${0:A:h:h}"
xcodegen generate
swift test --package-path ../../Packages/DictidyCore
xcodebuild -project Dictidy.xcodeproj -scheme Dictidy \
    -destination 'platform=iOS Simulator,name=iPhone 17' \
    -derivedDataPath build CODE_SIGN_IDENTITY=- test

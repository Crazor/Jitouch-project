# Jitouch
![macOS 13+](https://img.shields.io/badge/macOS-13%2B-blue?logo=Apple)
![Apple Silicon ready](https://img.shields.io/badge/Apple%20Silicon-supported-blue?logo=Apple)
[![License GPL3](https://img.shields.io/github/license/Crazor/jitouch?color=success)](LICENSE)
[![CI](https://github.com/Crazor/Jitouch-project/actions/workflows/build.yml/badge.svg)](https://github.com/Crazor/Jitouch-project/actions/workflows/build.yml)

**Jitouch** is a Mac application that expands the set of multi-touch gestures for MacBook, Magic Mouse, and Magic Trackpad. These thoughtfully designed gestures enable users to perform frequent tasks more easily such as changing tabs in web browsers, closing windows, minimizing windows, changing spaces, and a lot more.

For more details, see https://www.jitouch.com/.

## Hacking

To build or modify Jitouch, please install the necessary prerequisites and then follow the building steps below.

### Prerequisites

1. **Xcode** (necessary)
    - [Install Xcode](https://apps.apple.com/de/app/xcode/id497799835) from the Mac App Store
2. **Homebrew** (recommended):
    - Follow the [official instructions](https://brew.sh/)
    - or run `/bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"`
3. **CocoaPods** (necessary)
    - `brew install cocoapods`
    - or follow the [official instructions](https://guides.cocoapods.org/using/getting-started.html#installation)
4. **npm** (required for release builds)
    - `brew install npm`
5. **appdmg** (required for release builds)
    - `npm install -g appdmg`


### Building
1. Clone this repository:
    ```bash
    git clone https://github.com/JitouchApp/Jitouch
    cd Jitouch
    ```
2. Install the dependencies:
    ```bash
    pod install
    ```
3. Either open the project in Xcode:
    ```bash
    open Jitouch.xcworkspace
    ````

| :exclamation: Please note that you must not open `Jitouch.xcodeproj`, otherwise CocoaPods dependencies will not be built correctly. |
|-|



4. Or compile from the shell:
    ```bash
    make build
    ```
5. Run it:
    ```bash
    make run
    ```
    Then allow **Jitouch Debug** in System Settings → Privacy & Security → Accessibility.

### Code signing for development

Jitouch needs the Accessibility permission, and macOS ties that permission to the app's code signature. Without any setup, Debug and Release builds are signed ad-hoc. An ad-hoc signature changes with every build, so macOS forgets the permission after each rebuild, and the gesture engine silently gets no events.

To keep the permission across builds, sign with a stable identity:

1. Get a signing certificate. Either one works:
    - **Apple Development** (recommended): add your Apple ID in Xcode → Settings → Accounts and click *Manage Certificates… → +  → Apple Development*. A free Apple ID is enough. Look up your team ID (the `OU=` value):
        ```bash
        security find-certificate -c "Apple Development" -p | openssl x509 -noout -subject
        ```
    - **Self-signed**: in Keychain Access, choose *Certificate Assistant → Create a Certificate…*, set *Certificate Type* to *Code Signing*, and name it, e.g. `Jitouch Development`.
2. Create your local, gitignored signing config:
    ```bash
    cp Config/Local.xcconfig.example Config/Local.xcconfig
    ```
    Edit it and keep the option that matches your certificate.
3. Build as usual (Xcode, `make build` or `make release`), then grant Accessibility once. It survives rebuilds from now on. Check the signature with:
    ```bash
    codesign -dv "DerivedData/Build/Products/Debug/Jitouch Debug.app" 2>&1 | grep -E "Identifier|Authority"
    ```

Debug builds use their own bundle ID, `app.jitouch.Jitouch.debug`, and are named `Jitouch Debug.app`. They have their own Accessibility entry and their own preferences (`~/Library/Preferences/app.jitouch.Jitouch.debug.plist`), so they never interfere with an installed release of Jitouch. Quit one before running the other, though, or both will react to the same gestures. To start over with the permission, run `make reset`.

## Contributing

Fork this project, commit your changes and open a pull request.

## License
Jitouch is free software: you can redistribute it and/or modify it under
the terms of the GNU General Public License as published by the Free Software
Foundation, either version 3 of the License, or (at your option) any later
version.

Jitouch is distributed in the hope that it will be useful, but WITHOUT
ANY WARRANTY; without even the implied warranty of MERCHANTABILITY or FITNESS
FOR A PARTICULAR PURPOSE. See the GNU General Public License for more details.

You should have received a copy of the GNU General Public License along with
Jitouch. If not, see <https://www.gnu.org/licenses/>.
```

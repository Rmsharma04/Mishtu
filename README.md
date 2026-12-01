# Mochi

A tiny animated cat desktop companion for macOS.

## Requirements

- macOS 14.0 (Sonoma) or later
- Xcode 15+ (tested with Xcode 26)

## Open & Run

1. Open `Mochi.xcodeproj` in Xcode
2. Select the **Mochi** scheme
3. Press **Run** (⌘R)

Mochi launches as a **menu bar app** (no Dock icon). Look for the cat icon in the menu bar.

## Project Generation

The Xcode project is generated with [XcodeGen](https://github.com/yonaskolb/XcodeGen) from `project.yml`.  
**Do not edit `project.pbxproj` manually.**

After adding or removing source files:

```bash
# Install XcodeGen once (Homebrew)
brew install xcodegen

# Regenerate the project
xcodegen generate
```

## Build from Terminal

```bash
xcodebuild -project Mochi.xcodeproj -scheme Mochi -configuration Debug build
```

## Features

- Transparent borderless desktop window above the wallpaper
- Procedural vector cat with SpriteKit animations
- Weighted behaviour engine with personality and day/night modifiers
- Cursor proximity reactions (requires Accessibility permission)
- Click the cat for happy animation + hearts
- 173 motivational speech bubbles
- Settings: quotes, scale, speed, personality, audio, launch at login

## Project Structure

```
Mochi/
├── project.yml          XcodeGen spec (source of truth for .xcodeproj)
├── Mochi.xcodeproj      Generated — do not hand-edit
├── Mochi/
│   ├── App/             Application entry, menu bar, desktop window
│   ├── Animation/       SpriteKit scene, procedural cat
│   ├── Services/        Behaviour engine, quotes, audio, cursor
│   ├── Managers/        Window, settings, performance
│   ├── ViewModels/      MVVM coordinators
│   └── ...
└── MochiTests/
```

## Accessibility

For cursor follow / pounce, grant **Accessibility** access in  
**System Settings → Privacy & Security → Accessibility**.

## License

Copyright © 2026 Mochi. All rights reserved.

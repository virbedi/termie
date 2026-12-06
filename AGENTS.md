# Termie

Native macOS terminal grid. Read [agents/skills/termie/SKILL.md](agents/skills/termie/SKILL.md) before changing sessions or the terminal host.

```sh
swift test --package-path Packages/TermieCore
xcodebuild -project Termie.xcodeproj -scheme Termie -destination 'platform=macOS' -derivedDataPath build -skipPackagePluginValidation build
```

Keep the app unsandboxed. New behavior for titles, canvas layout, tile resize, or shell themes belongs in `Packages/TermieCore` with a test.

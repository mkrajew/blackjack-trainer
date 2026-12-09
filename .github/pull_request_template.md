Closes #

## What
<!-- What changed and why. Mention new decisions (DECISIONS.md) or layout changes. -->

## How to verify
<!-- Steps for the reviewer: what to build, which screen, what to look for. -->

## Checklist
- [ ] Logic changed: `swift test --package-path BlackjackKit` passes and new behavior has tests
- [ ] UI changed: built and run in Xcode; checked light/dark mode, large Dynamic Type, VoiceOver labels
- [ ] New screens and components have a `#Preview`
- [ ] New user-facing text is in `Localizable.xcstrings`; no strings built by concatenation
- [ ] Strategy or count data: verified against a named published reference
- [ ] `project.yml` or `Config/` changed: reviewer needs to run `xcodegen generate`
- [ ] No secrets, API keys or team IDs in the diff

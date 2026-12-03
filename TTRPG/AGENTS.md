# Warcraft Adventures releases

Publish every completed Warcraft Adventures update to `KSPress/WarcraftAdvent`. Use one version across Godot, Windows, Android, the browser bundle, and the GitHub release tag. Increment Android's version code when increasing the release version. Preserve the Android application ID and signing identity for upgrades.

- Commit the changed Godot source and version notes to GitHub. Describe why the update was made, what changed, what was verified, and any remaining gaps.
- Build and verify the Windows executable, signed Android APK, and browser export from the same source. Regenerate the browser service worker after each Web export. Verify the browser can reopen from its cache and check the APK signature.
- Publish a versioned GitHub release with the Windows executable, Android APK, and portable Web ZIP attached. Include SHA-256 checksums. Keep all three artifacts on the same release. Verify the published URLs and report any platform that is still pending.
- Keep client installs, database dumps, signing material, and generated build files out of Git history. Use GitHub release assets for distributable builds. Apply the same checks to any live browser deployment when hosting is configured.

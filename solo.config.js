// Git hooks and commit message rules, all run by Solo: https://github.com/tedem/solo#configure.
// CONTRIBUTING.md explains them.
import { defineConfig } from '@tedem/solo';

export default defineConfig({
  commitMessage: {
    style: 'strict',
    rules: {
      // What each kind of file is in this project. The app is what people run: the SwiftUI app,
      // its engine, resources, Info.plist, and entitlements. The files a release changes
      // (CONTRIBUTING.md, "Releases") are build files, so the release commit
      // may change them.
      'type-fits-files': [
        2,
        'always',
        {
          app: [
            'Zipure/**',
            'Config/**',
            // Bundle settings (identifier, copyright, signing) live here, next to the version.
            'Zipure.xcodeproj/project.xcproj',
          ],
          tests: ['Packages/ZipureKit/Tests/**'],
          build: [
            '.gitattributes',
            'Zipure.xcodeproj/**',
            'Packages/ZipureKit/Package.swift',
            'package.json',
            'package-lock.json',
            'scripts/release.sh',
            'scripts/ExportOptions-*.plist',
            'CHANGELOG.md',
          ],
          // The license is a document too, so adding or changing it is `docs`.
          docs: ['**/*.md', 'LICENSE'],
          ci: ['.github/workflows/**'],
          server: false,
        },
      ],
      'names-spelled-by-makers': [
        2,
        'always',
        {
          add: ['Zipure', 'ZipureKit', 'macOS', 'SwiftUI', 'Swift', 'Xcode', 'Icon Composer', 'Liquid Glass', 'ZIP64'],
          remove: ['Laravel', 'PHPStan', 'Wayfinder'],
        },
      ],
    },
  },

  // Before each commit.
  secrets: true,
  conflicts: true,
  debug: true,
  whitespace: true,
  fileNames: true,
  fileSize: '5 MB',
  lockfile: true,
  author: true,
  branch: { words: 5 },
  // One writing style in the lines a commit adds to Markdown and text files.
  text: { style: 'strict' },
  // Formats only the staged Swift files, with the project's `.swift-format` settings.
  staged: { '*.swift': ['xcrun swift-format format --in-place'] },

  // Before each push: swift-format, the engine tests, and the app build.
  prePush: ['npm run check'],
  // Straight to main is fine; its history stays.
  protect: { direct: true },
  history: true,
  tags: { name: true, keep: true, commit: true, verify: true },
  release: { verbs: true },

  // Written on this computer only. With `limits`, agents leave pushing to a person.
  agents: { limits: true },
});

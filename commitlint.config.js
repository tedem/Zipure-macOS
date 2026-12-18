// Commit message rules. CONTRIBUTING.md explains each one.
// The house style comes from `@tedem/commitlint-plugin-copyedit`; the lists below fit it to Zipure.

export default {
  extends: ['@tedem/commitlint-plugin-copyedit/config/strict'],
  rules: {
    // What each kind of file is in this project. The app is what people run: the SwiftUI app,
    // its engine, resources, Info.plist and entitlements. The files a release changes
    // (CONTRIBUTING.md, "Releases") are build files, so the release commit is `build: release x.y.z`.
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
    // A breaking change is marked by `!` after the type, a `BREAKING CHANGE:` footer, or both.
    'breaking-change-both': [0],
    'names-spelled-by-makers': [
      2,
      'always',
      {
        add: ['Zipure', 'ZipureKit', 'macOS', 'SwiftUI', 'Swift', 'Xcode', 'Icon Composer', 'Liquid Glass', 'ZIP64'],
        remove: ['Laravel', 'PHPStan', 'Wayfinder'],
      },
    ],
  },
};

// Runs on staged files before every commit.

export default {
  // Formats only the staged Swift files, with the project's `.swift-format` settings.
  '*.swift': ['xcrun swift-format format --in-place'],
};

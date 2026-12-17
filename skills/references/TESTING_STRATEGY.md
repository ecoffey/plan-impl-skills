# Testing Strategy

Guidelines when writing tests:

1. Prefer black box integration tests over unit tests. Integration tests give us more confidence
   per test, and allow for greater refactoring flexibility while remaining confident behavior is
   the same.
2. Mocks are ok to use for external systems, but if we're using "too many" it is a smell. Prefer
   real processes at the boundaries, falling back to manually "mocked" implementations (e.g. a
   custom HttpHandler) and finally to mocking libraries as a last resort.
3. Assertions should be as specific as possible. Think through whether an assertion may be a
   "false positive", i.e. that it passes when it should have failed because it was overly broad.
4. Test helpers that change shared state (working directory, git HEAD, environment variables,
   global configuration) must document the state they leave behind. When a test depends on that
   state, set it in the test body, where the intent is visible, rather than relying on a helper's
   side effect.

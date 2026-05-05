# Testing Strategy

Guidelines when writing tests:

1.) Prefer black box integration tests over unit tests. Integration tests give us more confidence per
test, and allow for greater refactoring flexibility while remaining confident behavior is the same.
2.) Mocks are ok to use for external systems, but if we're using "too many" it is a smell. Prefer real
processes at the boundaries, falling back to manually "mocked" implemenations (e.g. a custom HttpHandler)
and finally to mocking libraries as a last resort.
2.) "asserts" should be as specific as possible. Think through if an assert may be a "false positive", i.e.
that it passes when it should have failed because it was overly broad.
3.) Test helper functions that set up branch state must explicitly document where HEAD is left after they
return. Document this in the docstring ("Leaves HEAD on branch X" or "Returns HEAD to main"). Do NOT
silently return to main if the test's subject requires HEAD to be on a specific branch -- do the checkout
in the test body instead, where the intent is visible.

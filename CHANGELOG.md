# Changelog

## Upgrading to 0.6.4

Documentation only. Nothing changes in how snapshots are taken.

## Upgrading to 0.6.3

**Snapshots that fail to upload are now retried, then reported.** Previously a failed upload to go-snappy was dropped without a word, and the build stayed green with the snapshot missing. ExSnappy now retries up to 3 times and then logs an error naming the snapshot. Set `on_error: :raise` to fail the test instead (see [Configuration](README.md#configuration)).

## Upgrading to 0.6.2

**`playwright_options` no longer turns off full-page screenshots.** Previously, passing any `playwright_options` replaced the defaults, so `full_page` was dropped and the snapshot was cropped to the viewport. Your options are now merged over the default (`true`, or your `:full_page` config). Snapshots that passed `playwright_options` without `full_page` will be captured full page from now on. Expect diffs on those in the first build after upgrading. To keep the viewport-only capture, add `full_page: false` to their `playwright_options`.

## Upgrading to 0.6.1

**Pages from `live(...)` now get a doctype.** 0.6.0 kept an existing doctype but didn't add one where there was none. Pages from `live(...)` start at `<html>`, so they were still captured in quirks mode. ExSnappy now adds `<!DOCTYPE html>` to any page that starts at `<html>`. Expect diffs on those snapshots in the first build after upgrading, and approve them as your new baselines.

**Isolated components now get your styles.** A page with an empty `<head>`, like the shell LiveViewTest renders isolated components into, is now treated as a fragment: its `<body>` content is wrapped in your layout (or `wrapper_fn`). Previously it was sent as is, with no CSS. If you worked around this with `snap(render(view))`, you can go back to snapping the page directly.

## Upgrading to 0.6

**Expect a one-off round of visual diffs.** Earlier versions dropped `<!DOCTYPE html>` when stripping script tags, so pages with a doctype (from a `wrapper_fn` or a dead render) were captured in quirks mode. They are now captured in standards mode, which can change box sizing, line heights, and spacing around images and tables. Review the first build after upgrading and approve the changes as your new baselines. Pages from `live(...)`, which have no doctype to keep, are covered by 0.6.1.

**Optionally replace `wrapper_fn` with `layout`.** `wrapper_fn` still works, but you can delete it and point ExSnappy at your existing root layout instead (see [Configuration](README.md#configuration)). If both are set, `layout` wins.

# ExSnappy

GetSnappy is a visual regression testing tool, ExSnappy is used to generate HTML for rendering by GetSnappy.

## Installation

```elixir
def deps do
  [
    {:ex_snappy, "~> 0.6"}
  ]
end
```

## Upgrading to 0.6.3

**Snapshots that fail to upload are now retried, then reported.** Previously a failed upload to go-snappy was dropped without a word, and the build stayed green with the snapshot missing. ExSnappy now retries up to 3 times and then logs an error naming the snapshot. Set `on_error: :raise` to fail the test instead (see [Configuration](#configuration)).

## Upgrading to 0.6.2

**`playwright_options` no longer turns off full-page screenshots.** Previously, passing any `playwright_options` replaced the defaults, so `full_page` was dropped and the snapshot was cropped to the viewport. Your options are now merged over the default (`true`, or your `:full_page` config). Snapshots that passed `playwright_options` without `full_page` will be captured full page from now on. Expect diffs on those in the first build after upgrading. To keep the viewport-only capture, add `full_page: false` to their `playwright_options`.

## Upgrading to 0.6.1

**Pages from `live(...)` now get a doctype.** 0.6.0 kept an existing doctype but didn't add one where there was none. Pages from `live(...)` start at `<html>`, so they were still captured in quirks mode. ExSnappy now adds `<!DOCTYPE html>` to any page that starts at `<html>`. Expect diffs on those snapshots in the first build after upgrading, and approve them as your new baselines.

**Isolated components now get your styles.** A page with an empty `<head>`, like the shell LiveViewTest renders isolated components into, is now treated as a fragment: its `<body>` content is wrapped in your layout (or `wrapper_fn`). Previously it was sent as is, with no CSS. If you worked around this with `snap(render(view))`, you can go back to snapping the page directly.

## Upgrading to 0.6

**Expect a one-off round of visual diffs.** Earlier versions dropped `<!DOCTYPE html>` when stripping script tags, so pages with a doctype (from a `wrapper_fn` or a dead render) were captured in quirks mode. They are now captured in standards mode, which can change box sizing, line heights, and spacing around images and tables. Review the first build after upgrading and approve the changes as your new baselines. Pages from `live(...)`, which have no doctype to keep, are covered by 0.6.1.

**Optionally replace `wrapper_fn` with `layout`.** `wrapper_fn` still works, but you can delete it and point ExSnappy at your existing root layout instead (see [Configuration](#configuration)). If both are set, `layout` wins.

## Configuration

`live(...)` returns a full page, including the `<head>` that loads your CSS. `render(view)` and `render_component(...)` only return a fragment, so ExSnappy wraps fragments in your app's root layout. Point it at the layout you already have:

```elixir
# config/test.exs
config :ex_snappy,
  layout: {MyAppWeb.Layouts, :root}
```

That's it. In Phoenix 1.7 and 1.8 the app layout is already rendered inside the LiveView, so the root layout is all that's missing. `<script>` tags are stripped before the page is sent, so JavaScript (the socket, topbar, the theme toggle) never runs and can't cause flaky screenshots.

If your root layout reads assigns other than `page_title` and `flash`, supply them:

```elixir
config :ex_snappy,
  layout: {MyAppWeb.Layouts, :root},
  layout_assigns: %{current_scope: nil}
```

Both can be overridden per snapshot: `snap(html, layout: false)` or `snap(html, layout_assigns: %{current_scope: scope})`.

The older `wrapper_fn` config still works, but `layout` takes precedence when both are set.

If you're running tests locally, you likely don't want to be running the visual regression tests, so we only execute if you explicitly enable things.  Suggested way of dealing with this below

```elixir
config :ex_snappy,
  enabled: System.get_env("EX_SNAPPY_ENABLED") == "true"
```

If you don't wish your screenshots to be full_page you can turn this off globally

```elixir
config :ex_snappy,
  full_page: false
```

If a snapshot can't be delivered to go-snappy, ExSnappy retries the request up to 3 times with backoff, then logs an error naming the snapshot and the reason. `snap` returns `{:error, reason}`, which tests usually ignore, so the build stays green. To fail the test instead, raise:

```elixir
config :ex_snappy,
  on_error: :raise
```

Retry behaviour can be tuned through `req_options`, for example `req_options: [max_retries: 5]`.

If you're running tests that run in multiple environments you may want to add a prefix to differentiate tests.

```elixir
 config :ex_snappy,
   test_prefix: System.get_env("MY_TEST_PREFIX")
```

# Setup

To execute the visual regression tests, you'll need to install the binary from https://get-snappy.com/app/downloads 

And add some configuration data by creating a `.get-snappy.yml` file

The `local_dist_dir` is use to allow the rendering service to know where your static assets are.  For most Phoenix projects, this would be `priv/static`

`snappy_workers` are the number of workers per browser.  This allows faster rendering of snapshots, but can be reduced if you are resource limited.  In the example below there would be a total of 12 browser instances (4 x 3 browser).

`browsers` Are the browsers you wish to render in

`test_command` is the shell command you wish to run to execute your test suite.

```yml
local_dist_dir: "priv/static"
snappy_workers: 4
test_command: "mix do assets.build + test"
browsers: ["chrome", "webkit", "firefox"]
```

You'll also need to set some environment variables, an example of this is below, but you'd likely get the COMMIT and BRANCH from your CI provider.

```shell
COMMIT=$(git rev-parse HEAD)
BRANCH=$(git rev-parse --abbrev-ref HEAD)

export GET_SNAPPY_API_KEY="your-project-api-key"
export GET_SNAPPY_COMMIT=$COMMIT
export GET_SNAPPY_BRANCH=$BRANCH
```

Finally, execute the tests you'd run something like this (see `EX_SNAPPY_ENABLED` above):

`EX_SNAPPY_ENABLED=true  ./get-snappy snapshot-run`

## Usage

The `snap` macro can be used in three forms.  See `ExSnappy` module for further details.

Key steps: 

1. `import ExSnappy` to make the `snap` macro available

2. Use the `snap` function to capture screenshots.  **NOTE** Screenshot names are automatically generated based on the name of the `test` function, but if you take multiple screenshots in a single test, you'll need to provide an explicit name to be appended to the test name.

```elixir
defmodule MyApp.LiveIndexTest do
  use MyApp.ConnCase, async: true
  import Phoenix.LiveViewTest

  import ExSnappy
end
```

Then pass `snap` the `html` from a `live()` call, the view itself (`snap(view)` renders it for you), the result of `render(view)`, or the output of `render_component`.

### Playwright options

Pass these via `playwright_options` to `snap/2`.

- `full_page` - when `true`, takes a screenshot of the full scrollable page instead of the visible viewport. Defaults to `true`, or the `:full_page` config value.
- `locator` - CSS selector or Playwright locator string to target a specific element for the screenshot.
- `dark_mode` - enable dark mode rendering for the snapshot. Defaults to `false`.
- `animations` - when set to `false`, stops CSS animations, CSS transitions, and Web Animations. Finite animations are fast-forwarded to completion, infinite animations are canceled to initial state. Defaults to `false`.
- `mask` - array of CSS selectors to mask (hide) in the snapshot. Masked elements are overlaid with a colored box (default pink `#FF00FF`).
- `mask_color` - color to use for masked regions, in CSS color format (for example `#FF00FF`). Defaults to pink.
- `omit_background` - hides default white background and allows capturing screenshots with transparency. Not applicable to JPEG images. Defaults to `false`.
- `clip` - clip a specific region of the page: `%{x: number, y: number, width: number, height: number}`.
- `scale` - when set to `"css"`, screenshot has a single pixel per CSS pixel; `"device"` uses device pixels. Defaults to `"device"`.
- `caret` - when set to `"hide"`, screenshot will hide text caret; `"initial"` leaves caret behavior unchanged. Defaults to `"hide"`.

### Other options

- `precision_threshold` - match level below which the comparison will fail. Range: 0-100.

### Rendering from `live()`

```elixir
defmodule MyApp.LiveIndexTest do
  use MyApp.ConnCase, async: true
  import Phoenix.LiveViewTest

  import ExSnappy
  
  describe "my tests" do
    test "List projects and project builds", %{conn: conn, project: project} do
      # Visit top level builds page
      {:ok, index_live, html} = live(conn, ~p"/app/builds")

      assert html =~ "Builds"
      assert html =~ project.name

      snap(html)
    end
  end
end
```

### Using `render()`


```elixir
defmodule MyApp.LiveIndexTest do
  use MyApp.ConnCase, async: true
  import Phoenix.LiveViewTest

  import ExSnappy
  
  describe "my tests" do
    test "List projects and project builds", %{conn: conn, project: project} do
      # Visit top level builds page
      {:ok, index_live, html} = live(conn, ~p"/app/builds")

      assert html =~ "Builds"
      assert html =~ project.name

      snap(render(index_live))
    end
  end
end
```

### Using `render_component()`

```elixir
defmodule MyApp.PaginationGeneratorTest do
  use ExUnit.Case, async: true
  import Phoenix.LiveViewTest
  import ExSnappy

  test "Lists elements when no next or previous" do
    meta = %Flop.Meta{
      current_page: 1,
      total_pages: 10
    }

    rendered = render_component(&MyApp.Pagination.paginate/1, meta: meta, base_url: "/hello")

    snap(rendered)

    assert Floki.find(rendered, "a") |> length() == 10
  end
end
```

# Taking multiple screenshots in a single test

Simply provide an explicit name for all but the first call to `snap`.

```elixir
   test "multiple screenshots" do
      {:ok, index_live, html} = live(conn, ~p"/app/projects")

      snap(html)

      assert index_live |> element("a", "New Project") |> render_click() =~
               "New Project"

      render_async(index_live)

      snap(render(index_live), name: "after render" )

      assert index_live
             |> form("#project-form", project: @invalid_attrs)
             |> render_change() =~ "can&#39;t be blank"

      snap( render(index_live), name: "With errors")

      assert index_live
             |> form("#project-form",
               project:
                 @create_attrs
                 |> Map.put(:repository_full_name, "some/repo")
             )
             |> render_submit()

      snap(render(index_live), name: "With errors fixed")
   end
```
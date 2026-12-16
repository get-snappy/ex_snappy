# ExSnappy

[![Hex.pm](https://img.shields.io/hexpm/v/ex_snappy.svg)](https://hex.pm/packages/ex_snappy)
[![Docs](https://img.shields.io/badge/hexdocs-ex__snappy-blue.svg)](https://hexdocs.pm/ex_snappy)

Visual regression testing for Phoenix and LiveView. ExSnappy adds a `snap/2` macro to your ExUnit tests. [Get Snappy](https://get-snappy.com) renders each snapshot in Chrome, Firefox and WebKit, compares it with the approved baseline and reports the result as a GitHub pull request check.

Get Snappy has a flat monthly price with no per-screenshot charge: US$100/month for 500,000 screenshots, with a 30-day free trial and no credit card. It is free for genuine open source products developed in the open (50,000 screenshots a month).

## Quick start

Add the dependency:

```elixir
def deps do
  [
    {:ex_snappy, "~> 0.6", only: :test}
  ]
end
```

Enable it in tests only when you ask for it, so a plain `mix test` skips snapshots:

```elixir
# config/test.exs
config :ex_snappy,
  enabled: System.get_env("EX_SNAPPY_ENABLED") == "true"
```

Take a snapshot in any test:

```elixir
defmodule MyAppWeb.ProjectLiveTest do
  use MyAppWeb.ConnCase, async: true
  import Phoenix.LiveViewTest
  import ExSnappy

  test "lists projects", %{conn: conn} do
    {:ok, _view, html} = live(conn, ~p"/projects")

    snap(html)
  end
end
```

In CI, the [`get-snappy` CLI](https://www.npmjs.com/package/@get-snappy/cli) runs your tests, renders the snapshots and uploads them (see [Setup](#setup)).

## Links

- Website: <https://get-snappy.com>
- Getting started: <https://docs.get-snappy.com/guide/getting-started/elixir-phoenix>
- Documentation: <https://docs.get-snappy.com>
- API docs: <https://hexdocs.pm/ex_snappy>
- Changes and upgrade notes: [CHANGELOG.md](CHANGELOG.md)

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

If a snapshot can't be delivered to the `get-snappy` CLI, ExSnappy retries the request up to 3 times with backoff, then logs an error naming the snapshot and the reason. `snap` returns `{:error, reason}`, which tests usually ignore, so the build stays green. To fail the test instead, raise:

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

To execute the visual regression tests, install the `get-snappy` CLI from npm (it needs Node.js 22.12 or later) and download its browsers:

```shell
npm install -g @get-snappy/cli
get-snappy install-browsers
```

Then add some configuration data by creating a `.get-snappy.yml` file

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

`EX_SNAPPY_ENABLED=true  get-snappy snapshot-run`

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
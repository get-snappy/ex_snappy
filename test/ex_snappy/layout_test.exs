defmodule ExSnappy.LayoutTest.Layouts do
  use Phoenix.Component

  def root(assigns) do
    ~H"""
    <!DOCTYPE html>
    <html lang="en">
      <head>
        <meta charset="utf-8" />
        <.live_title default="App">{assigns[:page_title]}</.live_title>
        <link phx-track-static rel="stylesheet" href="/assets/css/app.css" />
        <script defer phx-track-static type="text/javascript" src="/assets/js/app.js"></script>
      </head>
      <body>
        {@inner_content}
      </body>
    </html>
    """
  end

  def needs_user(assigns) do
    ~H"""
    <html><head></head><body><p>{@current_user}</p>{@inner_content}</body></html>
    """
  end
end

defmodule ExSnappy.LayoutTest do
  use ExUnit.Case, async: false
  import Phoenix.Component, only: [sigil_H: 2]

  alias ExSnappy.LayoutTest.Layouts
  alias ExSnappy.Utils

  setup do
    on_exit(fn ->
      Application.delete_env(:ex_snappy, :layout)
      Application.delete_env(:ex_snappy, :layout_assigns)
      Application.delete_env(:ex_snappy, :wrapper_fn)
    end)
  end

  test "wraps fragments in the configured root layout without escaping" do
    Application.put_env(:ex_snappy, :layout, {Layouts, :root})

    html = Utils.maybe_wrap_html(~s(<div class="card">Hi &amp; bye</div>))

    assert html =~ ~s(href="/assets/css/app.css")
    assert html =~ ~s(<div class="card">Hi &amp; bye</div>)
    assert html =~ "<title"
  end

  test "scripts from the layout are stripped" do
    Application.put_env(:ex_snappy, :layout, {Layouts, :root})

    html = "<p>x</p>" |> Utils.maybe_wrap_html() |> Utils.strip_script_tags()

    refute html =~ "<script"
    assert html =~ "app.css"
  end

  test "documents that already have a <head> are left alone" do
    Application.put_env(:ex_snappy, :layout, {Layouts, :root})
    doc = "<html><head><title>x</title></head><body></body></html>"

    assert Utils.maybe_wrap_html(doc) == doc
  end

  test "a document with an empty <head> is wrapped like a fragment" do
    # Phoenix.LiveViewTest's isolated components render inside this bare shell.
    Application.put_env(:ex_snappy, :layout, {Layouts, :root})
    shell = ~s(<html><head></head><body><div class="card">Hi</div></body></html>)

    html = Utils.maybe_wrap_html(shell)

    assert html =~ ~s(href="/assets/css/app.css")
    assert html =~ ~s(<div class="card">Hi</div>)
    assert length(Regex.scan(~r/<html/, html)) == 1
  end

  test "per-snapshot layout overrides and disables" do
    Application.put_env(:ex_snappy, :layout, {Layouts, :root})

    assert Utils.maybe_wrap_html("<p>x</p>", layout: false) == "<p>x</p>"

    assert Utils.maybe_wrap_html("<p>x</p>",
             layout: {Layouts, :needs_user},
             layout_assigns: %{current_user: "martin"}
           ) =~ "<p>martin</p>"
  end

  test "layout takes precedence over legacy wrapper_fn" do
    Application.put_env(:ex_snappy, :wrapper_fn, fn _ -> "legacy" end)
    assert Utils.maybe_wrap_html("<p>x</p>") == "legacy"

    Application.put_env(:ex_snappy, :layout, {Layouts, :root})
    assert Utils.maybe_wrap_html("<p>x</p>") =~ "app.css"
  end

  test "missing assigns give a helpful error" do
    Application.put_env(:ex_snappy, :layout, {Layouts, :needs_user})

    assert_raise ArgumentError, ~r/layout_assigns: %\{current_user: nil\}/, fn ->
      Utils.maybe_wrap_html("<p>x</p>")
    end

    Application.put_env(:ex_snappy, :layout_assigns, %{current_user: "anon"})
    assert Utils.maybe_wrap_html("<p>x</p>") =~ "anon"
  end

  test "accepts rendered HEEx as well as strings" do
    assigns = %{}
    assert Utils.to_html(~H"<span>ok</span>") == "<span>ok</span>"
  end

  test "snap/2 sends the wrapped page" do
    Application.put_env(:ex_snappy, :layout, {Layouts, :root})

    Req.Test.stub(ExSnappy, fn conn ->
      {:ok, body, conn} = Plug.Conn.read_body(conn)
      decoded = Jason.decode!(body)

      assert decoded["html"] =~ "app.css"
      assert decoded["html"] =~ "<button>Go</button>"
      refute Map.has_key?(decoded["options"], "layout")
      Req.Test.text(conn, "OK")
    end)

    import ExSnappy
    assert snap("<button>Go</button>") == :ok
  end

  test "snap/2 sends live/2 pages with a doctype, with or without script stripping" do
    require ExSnappy

    live_html =
      ~s(<html lang="en"><head><link rel="stylesheet" href="/app.css"/></head><body><p>x</p></body></html>)

    for strip <- [true, false] do
      Req.Test.stub(ExSnappy, fn conn ->
        {:ok, body, conn} = Plug.Conn.read_body(conn)
        assert Jason.decode!(body)["html"] =~ ~r/\A<!DOCTYPE html>\n<html lang="en">/
        Req.Test.text(conn, "OK")
      end)

      assert ExSnappy.snap(live_html, strip_script_tags: strip) == :ok
    end
  end
end

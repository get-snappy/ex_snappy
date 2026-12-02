defmodule ExSnappy.Utils do
  @moduledoc false

  @default_layout_assigns %{page_title: nil, flash: %{}}

  @doctype ~r/\A\s*(<!DOCTYPE[^>]*>)/i

  def strip_script_tags(html) do
    # Remove script tags from the HTML
    cleansed =
      Floki.parse_document!(html)
      |> Floki.traverse_and_update(fn
        {"script", _, _} -> nil
        el -> el
      end)

    # Convert the modified HTML back to a string
    restore_doctype(html, Floki.raw_html(cleansed))
  end

  # Floki's default parser discards the doctype, and a document without one is
  # rendered in quirks mode, which changes layout in the screenshot.
  defp restore_doctype(original, cleansed) do
    case Regex.run(@doctype, original, capture: :all_but_first) do
      [doctype] -> doctype <> "\n" <> cleansed
      nil -> cleansed
    end
  end

  @doc """
  Converts the supported inputs to an HTML string.

  Accepts a binary, a `Phoenix.LiveViewTest.View` (rendered with `render/1`),
  or anything implementing `Phoenix.HTML.Safe` such as `%Phoenix.LiveView.Rendered{}`.
  """
  def to_html(html) when is_binary(html), do: html

  if Code.ensure_loaded?(Phoenix.LiveViewTest.View) do
    def to_html(%Phoenix.LiveViewTest.View{} = view), do: Phoenix.LiveViewTest.render(view)
  end

  if Code.ensure_loaded?(Phoenix.HTML.Safe) do
    def to_html(other) do
      other |> Phoenix.HTML.Safe.to_iodata() |> IO.iodata_to_binary()
    end
  else
    def to_html(other) do
      raise ArgumentError, "ExSnappy.snap/2 expects HTML, got: #{inspect(other)}"
    end
  end

  @doc """
  Wraps HTML fragments (anything without a `<head>`) so the page has styles.

  Resolution order:

    1. `:layout` option passed to `snap/2` (`false` disables wrapping)
    2. `:layout` application config, e.g. `{MyAppWeb.Layouts, :root}`
    3. `:wrapper_fn` application config (legacy)
  """
  def maybe_wrap_html(html, options \\ []) do
    if has_head?(html) do
      html
    else
      case wrapper(options) do
        nil -> html
        {:layout, layout} -> render_layout(layout, html, options)
        {:fun, fun} -> fun.(html)
      end
    end
  end

  defp has_head?(html) do
    Floki.parse_document!(html) |> Floki.find("head") != []
  end

  defp wrapper(options) do
    case Keyword.fetch(options, :layout) do
      {:ok, false} -> nil
      {:ok, layout} -> {:layout, layout}
      :error -> configured_wrapper()
    end
  end

  defp configured_wrapper do
    layout = Application.get_env(:ex_snappy, :layout)
    wrapper_fn = Application.get_env(:ex_snappy, :wrapper_fn)

    cond do
      layout -> {:layout, layout}
      is_function(wrapper_fn, 1) -> {:fun, wrapper_fn}
      true -> nil
    end
  end

  @doc false
  def render_layout({module, template}, html, options)
      when is_atom(module) and is_atom(template) do
    assigns =
      @default_layout_assigns
      |> Map.merge(Map.new(Application.get_env(:ex_snappy, :layout_assigns, %{})))
      |> Map.merge(Map.new(Keyword.get(options, :layout_assigns, %{})))
      |> Map.put(:inner_content, {:safe, html})

    try do
      module |> apply(template, [assigns]) |> to_html()
    rescue
      e in KeyError ->
        reraise ArgumentError,
                """
                ExSnappy could not render layout #{inspect(module)}.#{template}/1: \
                missing assign #{inspect(e.key)}.

                Provide it via config or per snapshot, e.g.

                    config :ex_snappy, layout_assigns: %{#{e.key}: nil}
                """,
                __STACKTRACE__
    end
  end

  def render_layout(other, _html, _options) do
    raise ArgumentError,
          "ExSnappy :layout must be {Module, :template} or false, got: #{inspect(other)}"
  end

  def generate_test_name(caller, nil) do
    case caller do
      {test_name, _arity} ->
        test_name
        |> to_string()
        |> String.trim_leading("test ")
        |> maybe_add_test_prefix()

      _ ->
        raise("TestSnapshot.snapshot/1 must be called from a test function")
    end
  end

  def generate_test_name(caller, name) do
    case caller do
      {test_name, _arity} ->
        trimmed_name = test_name |> to_string() |> String.trim_leading("test ")

        "#{trimmed_name} - #{name}"
        |> maybe_add_test_prefix()

      _ ->
        raise("TestSnapshot.snapshot/1 must be called from a test function")
    end
  end

  def maybe_add_test_prefix(name) do
    prefix = Application.get_env(:ex_snappy, :test_prefix)

    if prefix do
      "(#{prefix}) #{name}"
    else
      name
    end
  end
end

defmodule ExSnappy.MixProject do
  use Mix.Project
  @source_url "https://github.com/get-snappy/ex_snappy"
  @homepage_url "https://get-snappy.com"
  @docs_url "https://docs.get-snappy.com"

  def project do
    [
      app: :ex_snappy,
      description:
        "Visual regression testing for Phoenix and LiveView. Snap HTML in ExUnit tests; Get Snappy renders it in Chrome, Firefox and WebKit and reports changes as a GitHub pull request check.",
      version: "0.6.3",
      elixir: "~> 1.15",
      start_permanent: Mix.env() == :prod,
      deps: deps(),
      name: "ExSnappy",
      source_url: @source_url,
      homepage_url: @homepage_url,
      docs: &docs/0,
      package: package()
    ]
  end

  # Run "mix help compile.app" to learn about applications.
  def application do
    [
      extra_applications: [:logger],
      mod: {ExSnappy.Application, []}
    ]
  end

  defp docs do
    [
      extras: ["README.md", "CHANGELOG.md"]
    ]
  end

  defp package do
    [
      licenses: ["MIT"],
      maintainers: ["Martin Feckie"],
      links: %{
        "Website" => @homepage_url,
        "Docs" => @docs_url,
        "GitHub" => @source_url,
        "Changelog" => "#{@source_url}/blob/main/CHANGELOG.md"
      }
    ]
  end

  # Run "mix help deps" to learn about dependencies.
  defp deps do
    [
      {:elixir_uuid, "~> 1.2.1"},
      {:ex_doc, "> 0.0.0", only: :dev, runtime: false},
      {:floki, "> 0.0.0"},
      {:jason, "~> 1.4"},
      {:req, "~> 0.5 or ~> 0.6 or ~> 0.7"},
      {:plug, "> 0.0.0", optional: true},
      {:phoenix_live_view, ">= 0.20.0", optional: true}
    ]
  end
end

defmodule AlignWeb.ErrorView do
  @moduledoc false

  def render(template, assigns) do
    reason = assigns[:reason]
    "<h1>#{template}</h1><pre>#{inspect(reason, pretty: true)}</pre>"
  end
end

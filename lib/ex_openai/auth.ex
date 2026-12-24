defmodule ExOpenAI.Auth do
  @moduledoc """
  Req plugin for OpenAI Bearer token authentication.

  Attaches `Authorization: Bearer <api_key>` to each request, plus the
  optional `OpenAI-Organization` and `OpenAI-Project` headers for keys that
  belong to several organizations/projects. The optional headers are only
  set when configured, so requests without them carry no org/project
  headers.

  ## Usage

  Typically used via `ExOpenAI.Client.new/2`, but can be attached manually:

      Req.new(base_url: "https://api.openai.com/v1")
      |> ExOpenAI.Auth.attach("sk-...", organization: "org_...", project: "proj_...")

  ## Per-request overrides

  The registered options can be overridden per request, since `Req` merges
  request-level options over the client's:

      Req.get(client,
        url: "/models",
        openai_organization: "org_other",
        openai_project: "proj_other"
      )
  """

  @doc """
  Attaches Bearer token authentication (and optional org/project headers)
  to a Req request.

  ## Options

    - `:organization` - value for the `OpenAI-Organization` header (optional)
    - `:project` - value for the `OpenAI-Project` header (optional)
  """
  @spec attach(Req.Request.t(), String.t() | nil, keyword()) :: Req.Request.t()
  def attach(request, api_key, opts \\ []) do
    request
    |> Req.Request.register_options([:openai_api_key, :openai_organization, :openai_project])
    |> Req.Request.merge_options(
      openai_api_key: api_key,
      openai_organization: Keyword.get(opts, :organization),
      openai_project: Keyword.get(opts, :project)
    )
    |> Req.Request.append_request_steps(openai_auth: &sign_request/1)
  end

  defp sign_request(request) do
    request
    |> put_header_if("authorization", api_key(request), fn key -> "Bearer #{key}" end)
    |> put_header_if("openai-organization", organization(request), fn value -> value end)
    |> put_header_if("openai-project", project(request), fn value -> value end)
  end

  defp api_key(request), do: request.options[:openai_api_key]
  defp organization(request), do: request.options[:openai_organization]
  defp project(request), do: request.options[:openai_project]

  defp put_header_if(request, _name, nil, _format), do: request

  defp put_header_if(request, name, value, format) do
    Req.Request.put_header(request, name, format.(value))
  end
end

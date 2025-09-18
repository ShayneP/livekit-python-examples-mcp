require "sinatra/base"
require "json"
require_relative "server"

class MCPHTTPServer < Sinatra::Base
  configure do
    set :protection, except: [:json_csrf]
  end

  # Health check endpoint for readiness/liveness checks
  get "/health" do
    content_type :json
    JSON.generate({ status: "ok", name: SERVER.name })
  end

  # MCP JSON-RPC over HTTP (non-streaming)
  post "/mcp" do
    request.body.rewind
    body = request.body.read

    begin
      result = SERVER.handle_json(body)
      content_type :json
      # handle_json returns a Ruby Hash; serialize to JSON
      result.is_a?(String) ? result : JSON.generate(result)
    rescue => e
      status 500
      content_type :json
      JSON.generate({ error: "internal_server_error", message: e.message })
    end
  end
end

require "rubygems"
ruby_version = RUBY_VERSION
unless ENV["GEM_HOME"]
  possible_homes = [
    File.expand_path("~/.gem/ruby/#{ruby_version}"),
    File.expand_path("~/.gem/ruby/#{ruby_version.split('.')[0..1].join('.')}.0")
  ]
  gem_home = possible_homes.find { |path| Dir.exist?(path) }

  if gem_home
    ENV["GEM_HOME"] = gem_home
    gem_paths = ENV["GEM_PATH"] ? ENV["GEM_PATH"].split(File::PATH_SEPARATOR) : []
    gem_paths |= [gem_home, Gem.default_dir]
    ENV["GEM_PATH"] = gem_paths.join(File::PATH_SEPARATOR)
    Gem.use_paths(ENV["GEM_HOME"], gem_paths)
  end
end

require "json"
require_relative "server"
require_relative "transports/content_length_stdio_transport"

# CLI entrypoint: choose HTTP or stdio transport
if __FILE__ == $0
  require "optparse"

  options = {
    transport: (ENV["MCP_TRANSPORT"] || "http"),
    port: (ENV["PORT"] && ENV["PORT"].to_i),
    bind: ENV["BIND"]
  }

  parser = OptionParser.new do |opts|
    opts.banner = "Usage: ruby app.rb [options]"

    opts.on("-t", "--transport TRANSPORT", ["http", "stdio"], "Choose transport: http or stdio (default: http)") do |t|
      options[:transport] = t
    end

    opts.on("--stdio", "Shortcut for --transport stdio") do
      options[:transport] = "stdio"
    end

    opts.on("--http", "Shortcut for --transport http") do
      options[:transport] = "http"
    end

    opts.on("-p", "--port PORT", Integer, "HTTP port (default Sinatra port or $PORT)") do |p|
      options[:port] = p
    end

    opts.on("-b", "--bind HOST", String, "HTTP bind address (default Sinatra bind or $BIND)") do |b|
      options[:bind] = b
    end

    opts.on("-h", "--help", "Show this help") do
      puts opts
      exit 0
    end
  end

  # Parse known options, ignore unknown to avoid breaking Rack runners
  begin
    parser.order!(ARGV)
  rescue OptionParser::InvalidOption => e
    warn e.message
    # Continue; unknown flags may be for Rack/Sinatra
  end

  case options[:transport]
  when "stdio"
    transport = MCP::Server::Transports::ContentLengthStdioTransport.new(SERVER)
    transport.open
  when "http"
    begin
      require_relative "http_server"
    rescue LoadError => e
      warn "Failed to load HTTP server dependencies: #{e.message}"
      exit 1
    end

    MCPHTTPServer.set :port, options[:port] if options[:port]
    MCPHTTPServer.set :bind, options[:bind] if options[:bind]
    MCPHTTPServer.run!
  else
    warn "Unknown transport '#{options[:transport]}'. Use 'http' or 'stdio'."
    exit 1
  end
end

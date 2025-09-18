require "mcp"
require "yaml"
require "pathname"

# Base directory for examples
EXAMPLES_BASE_DIR = Pathname.new(__dir__).join("python-agents-examples")

# Create tools for reading example files
class ReadExampleIndexFile < MCP::Tool
  description "Read the index file containing metadata about all available LiveKit Agent examples"
  input_schema(
    properties: {},
    required: []
  )

  class << self
    def call(server_context:)
      index_path = EXAMPLES_BASE_DIR.join("docs", "index.yaml")
      
      unless index_path.exist?
        return MCP::Tool::Response.new([{
          type: "text",
          text: "Error: Index file not found at #{index_path}"
        }])
      end

      begin
        content = YAML.load_file(index_path)
        MCP::Tool::Response.new([{
          type: "text", 
          text: content.to_yaml
        }])
      rescue => e
        MCP::Tool::Response.new([{
          type: "text",
          text: "Error reading index file: #{e.message}"
        }])
      end
    end
  end
end

class ReadExampleFile < MCP::Tool
  description "Read the content of a specific LiveKit Agent example file by its path"
  input_schema(
    properties: {
      file_path: { 
        type: "string",
        description: "The file path from the index (e.g., 'basics/listen_and_respond.py')"
      },
    },
    required: ["file_path"]
  )

  class << self
    def call(file_path:, server_context:)
      # Ensure the path doesn't try to escape the examples directory
      sanitized_path = file_path.gsub(/\.\./, "").gsub(/^\//, "")
      full_path = EXAMPLES_BASE_DIR.join(sanitized_path)
      
      # Security check: ensure the resolved path is within the examples directory
      unless full_path.to_s.start_with?(EXAMPLES_BASE_DIR.to_s)
        return MCP::Tool::Response.new([{
          type: "text",
          text: "Error: Invalid file path - must be within the examples directory"
        }])
      end
      
      unless full_path.exist?
        return MCP::Tool::Response.new([{
          type: "text",
          text: "Error: File not found at #{sanitized_path}"
        }])
      end

      begin
        content = File.read(full_path)
        MCP::Tool::Response.new([{
          type: "text",
          text: content
        }])
      rescue => e
        MCP::Tool::Response.new([{
          type: "text",
          text: "Error reading file: #{e.message}"
        }])
      end
    end
  end
end

class ListExampleCategories < MCP::Tool
  description "List all available categories of LiveKit Agent examples"
  input_schema(
    properties: {},
    required: []
  )

  class << self
    def call(server_context:)
      index_path = EXAMPLES_BASE_DIR.join("docs", "index.yaml")
      
      unless index_path.exist?
        return MCP::Tool::Response.new([{
          type: "text",
          text: "Error: Index file not found"
        }])
      end

      begin
        content = YAML.load_file(index_path)
        categories = content["examples"].map { |ex| ex["category"] }.uniq.sort
        
        MCP::Tool::Response.new([{
          type: "text",
          text: "Available categories:\n#{categories.map { |c| "- #{c}" }.join("\n")}"
        }])
      rescue => e
        MCP::Tool::Response.new([{
          type: "text",
          text: "Error processing index: #{e.message}"
        }])
      end
    end
  end
end

class SearchExamples < MCP::Tool
  description "Search for LiveKit Agent examples by keyword in title, description, tags, or demonstrates"
  input_schema(
    properties: {
      keyword: { 
        type: "string",
        description: "Keyword to search for in example metadata"
      },
    },
    required: ["keyword"]
  )

  class << self
    def call(keyword:, server_context:)
      index_path = EXAMPLES_BASE_DIR.join("docs", "index.yaml")
      
      unless index_path.exist?
        return MCP::Tool::Response.new([{
          type: "text",
          text: "Error: Index file not found"
        }])
      end

      begin
        content = YAML.load_file(index_path)
        keyword_lower = keyword.downcase
        
        matching_examples = content["examples"].select do |ex|
          searchable_text = [
            ex["title"],
            ex["description"],
            ex["tags"]&.join(" "),
            ex["demonstrates"]&.join(" ")
          ].compact.join(" ").downcase
          
          searchable_text.include?(keyword_lower)
        end
        
        if matching_examples.empty?
          MCP::Tool::Response.new([{
            type: "text",
            text: "No examples found matching '#{keyword}'"
          }])
        else
          results = matching_examples.map do |ex|
            "- #{ex['title']} (#{ex['file_path']})\n  #{ex['description']}"
          end.join("\n\n")
          
          MCP::Tool::Response.new([{
            type: "text",
            text: "Found #{matching_examples.length} examples:\n\n#{results}"
          }])
        end
      rescue => e
        MCP::Tool::Response.new([{
          type: "text",
          text: "Error searching examples: #{e.message}"
        }])
      end
    end
  end
end

# Set up the server (exposed as a constant for HTTP app)
SERVER = MCP::Server.new(
  name: "livekit_examples_server",
  tools: [
    ReadExampleIndexFile,
    ReadExampleFile,
    ListExampleCategories,
    SearchExamples
  ],
)

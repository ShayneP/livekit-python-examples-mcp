# frozen_string_literal: true

require "mcp/server/transports/stdio_transport"

module MCP
  class Server
    module Transports
      class ContentLengthStdioTransport < StdioTransport
        def open
          @open = true
          headers = nil

          while @open
            line = $stdin.gets
            break unless line

            line = line.encode("UTF-8", invalid: :replace, undef: :replace)
            stripped = line.strip

            if headers
              if stripped.empty?
                length_header = headers["content-length"]
                if length_header
                  length = length_header.to_i
                  payload = read_exact_bytes(length)
                  break unless payload

                  handle_json_request(payload)
                end

                headers = nil
                next
              end

              header_match = stripped.match(/\A([A-Za-z0-9\-]+):\s*(.*)\z/)
              if header_match
                headers[header_match[1].downcase] = header_match[2]
                next
              else
                headers = nil
                handle_json_request(stripped) unless stripped.empty?
                next
              end
            end

            if stripped.empty?
              next
            end

            header_match = stripped.match(/\A([A-Za-z0-9\-]+):\s*(.*)\z/)
            if header_match
              headers = { header_match[1].downcase => header_match[2] }
              next
            end

            handle_json_request(stripped)
          end
        rescue Interrupt
          warn("\nExiting...")
          exit(STATUS_INTERRUPTED)
        end

        def send_response(message)
          json_message = message.is_a?(String) ? message : JSON.generate(message)
          write_with_newline(json_message)
        end

        def send_notification(method, params = nil)
          notification = {
            jsonrpc: "2.0",
            method: method,
          }
          notification[:params] = params if params

          json_message = JSON.generate(notification)
          write_with_newline(json_message)
          true
        rescue => e
          MCP.configuration.exception_reporter.call(e, { error: "Failed to send notification" })
          false
        end

        private

        def read_exact_bytes(length)
          return "" if length.zero?

          data = +""
          while data.bytesize < length
            chunk = $stdin.read(length - data.bytesize)
            return nil unless chunk

            data << chunk
          end
          data
        end

        def write_with_newline(payload)
          $stdout.write(payload)
          $stdout.write("\n")
          $stdout.flush
        end
      end
    end
  end
end

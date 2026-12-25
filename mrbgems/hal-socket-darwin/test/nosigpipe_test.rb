require "socket"
require "open3"
require "tempfile"

picoruby = ARGV.fetch(0)

server = TCPServer.new("127.0.0.1", 0)
Thread.new { loop { server.accept.close } }

script = Tempfile.new(["nosigpipe", ".rb"])
script.write(<<~RUBY)
  require "socket"
  s = TCPSocket.new("127.0.0.1", #{server.addr[1]})
  20.times do |i|
    begin
      s.write("x" * 4096)
    rescue => e
      puts "write \#{i}: \#{e.class}: \#{e.message}"
      break
    end
    sleep_ms 50
  end
  puts "survived"
RUBY
script.close

out, status = Open3.capture2e(picoruby, script.path)
puts out

def check(out, status, what)
  if status.signaled?
    puts "FAIL #{what}: killed by SIG#{Signal.signame(status.termsig)}"
    exit 1
  elsif !status.success? || !out.include?("survived")
    puts "FAIL #{what}: #{status.inspect}"
    exit 1
  end
  puts "PASS #{what} raises instead of killing the process"
end
check(out, status, "writing to a peer-closed TCP socket")

accepting = Tempfile.new(["nosigpipe_accept", ".rb"])
accepting.write(<<~RUBY)
  require "socket"
  server = TCPServer.new("127.0.0.1", ARGV[0].to_i)
  puts "ready"
  $stdout.flush
  sleep_ms 500
  s = server.accept
  begin
    s.write("x")
  rescue => e
    puts "write: \#{e.class}: \#{e.message}"
  end
  puts "survived"
RUBY
accepting.close

port = TCPServer.open("127.0.0.1", 0) { |s| s.addr[1] }
out, status = Open3.popen2e(picoruby, accepting.path, port.to_s) do |_in, io, thread|
  first = io.gets.to_s
  client = TCPSocket.new("127.0.0.1", port)
  client.setsockopt(Socket::SOL_SOCKET, Socket::SO_LINGER, [1, 0].pack("ii"))
  client.close
  [first + io.read, thread.value]
end
puts out
check(out, status, "writing to a TCP socket reset before accept")

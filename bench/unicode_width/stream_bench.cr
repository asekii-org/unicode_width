require "../bench_helper"

CHUNKS = {64, 16, 1}

Bench::SAMPLES.each do |name, line|
  bytes = line.to_slice
  chars = line.chars
  Bench.group(Bench.title(name, line)) do |job|
    job.report("advance(Bytes)") { Bench.keep(UnicodeWidth::Stream.new.advance(bytes)) }
    CHUNKS.each do |size|
      job.report("advance(Bytes) in #{size}-byte chunks") do
        stream = UnicodeWidth::Stream.new
        offset = 0
        while offset < bytes.size
          Bench.keep(stream.advance(bytes[offset, Math.min(size, bytes.size &- offset)]))
          offset &+= size
        end
      end
    end
    job.report("advance(Char)") do
      stream = UnicodeWidth::Stream.new
      chars.each { |char| Bench.keep(stream.advance(char)) }
    end
    job.report("write(Bytes) + flush") do
      stream = UnicodeWidth::Stream.new
      stream.write(bytes) { |width| Bench.keep(width) }
      stream.flush { |width| Bench.keep(width) }
    end
    job.report("write(Char) + flush") do
      stream = UnicodeWidth::Stream.new
      chars.each { |char| stream.write(char) { |width| Bench.keep(width) } }
      stream.flush { |width| Bench.keep(width) }
    end
  end
end

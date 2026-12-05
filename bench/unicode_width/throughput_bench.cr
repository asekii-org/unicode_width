require "../bench_helper"

SIZES = {64, 1024, 64 * 1024, 1024 * 1024}

mixed = Bench::SAMPLES.values.join('\n')

SIZES.each do |size|
  text = String.build(size) do |io|
    while io.bytesize < size
      io << mixed << '\n'
    end
  end
  bytes = text.to_slice
  Bench.group("mixed: #{bytes.size} bytes, #{UnicodeWidth.of(text)} cells") do |job|
    job.report("of(Bytes)") { Bench.keep(UnicodeWidth.of(bytes)) }
    job.report("each_cluster(Bytes)") do
      UnicodeWidth.each_cluster(bytes) { |offset, cluster, width| Bench.keep(offset &+ cluster &+ width) }
    end
    job.report("Stream#advance in 4 KiB chunks") do
      stream = UnicodeWidth::Stream.new
      offset = 0
      while offset < bytes.size
        Bench.keep(stream.advance(bytes[offset, Math.min(4096, bytes.size &- offset)]))
        offset &+= 4096
      end
    end
  end
end

require "../bench_helper"

Bench::SAMPLES.each do |name, line|
  bytes = line.to_slice
  chars = line.chars
  Bench.group(Bench.title(name, line)) do |job|
    job.report("of(String)") { Bench.keep(UnicodeWidth.of(line)) }
    job.report("of(Array(Char))") { Bench.keep(UnicodeWidth.of(chars)) }
    job.report("each_cluster") do
      UnicodeWidth.each_cluster(bytes) { |offset, size, width| Bench.keep(offset &+ size &+ width) }
    end
    job.report("Stream#advance") { Bench.keep(UnicodeWidth::Stream.new.advance(bytes)) }
    job.report("chars.sum of(Char)") { Bench.keep(chars.sum { |char| UnicodeWidth.of(char) }) }
    job.report("stdlib each_grapheme (no widths)") do
      count = 0
      line.each_grapheme { count &+= 1 }
      Bench.keep(count)
    end
  end
end

require "../bench_helper"

Bench::SAMPLES.each do |name, line|
  bytes = line.to_slice
  cells = UnicodeWidth.of(line)
  half = cells // 2
  tabbed = line.gsub(' ', '\t')
  io = IO::Memory.new
  Bench.group(Bench.title(name, line)) do |job|
    job.report("fit(Bytes, half)") { Bench.keep(UnicodeWidth.fit(bytes, half)[0]) }
    job.report("offset_at(Bytes, half)") { Bench.keep(UnicodeWidth.offset_at(bytes, half)) }
    job.report("column(Bytes) spaces as tabs") { Bench.keep(UnicodeWidth.column(tabbed.to_slice)) }
    job.report("truncate(String, half)") { Bench.keep(UnicodeWidth.truncate(line, half).bytesize) }
    job.report("truncate(IO, String, half)") do
      io.clear
      UnicodeWidth.truncate(io, line, half)
      Bench.keep(io.pos)
    end
    job.report("pad(String, +20, center)") { Bench.keep(UnicodeWidth.pad(line, cells &+ 20, :center).bytesize) }
    job.report("pad(IO, String, +20, center)") do
      io.clear
      UnicodeWidth.pad(io, line, cells &+ 20, :center)
      Bench.keep(io.pos)
    end
    job.report("expand_tabs(String) spaces as tabs") { Bench.keep(UnicodeWidth.expand_tabs(tabbed).bytesize) }
    job.report("expand_tabs(IO, String) spaces as tabs") do
      io.clear
      UnicodeWidth.expand_tabs(io, tabbed)
      Bench.keep(io.pos)
    end
  end
end

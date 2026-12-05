require "../bench_helper"

Bench::SAMPLES.each do |name, line|
  chars = line.chars
  props = chars.map { |char| UnicodeWidth.props(char) }
  Bench.group(Bench.title(name, line)) do |job|
    job.report("put(Char)") do
      placer = UnicodeWidth::Placer.new
      chars.each { |char| Bench.keep(placer.put(char).value &+ placer.width) }
    end
    job.report("put(Char, Props)") do
      placer = UnicodeWidth::Placer.new
      chars.each_with_index { |char, i| Bench.keep(placer.put(char, props.unsafe_fetch(i)).value &+ placer.width) }
    end
    job.report("plain! where plain?, else put") do
      placer = UnicodeWidth::Placer.new
      chars.each_with_index do |char, i|
        prop = props.unsafe_fetch(i)
        width = placer.policy.cells(prop)
        if prop.plain? && width > 0 && placer.plain?
          placer.plain!(char, width)
          Bench.keep(width)
        else
          Bench.keep(placer.put(char, prop).value &+ placer.width)
        end
      end
    end
  end
end

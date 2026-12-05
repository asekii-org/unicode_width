require "../bench_helper"

random = Random.new(42)
sets = {
  "ASCII"         => (0x20..0x7E).to_a,
  "BMP"           => (0x0..0xFFFF).step(16).to_a,
  "supplementary" => (0x10000..0x10FFFF).step(256).to_a,
  "random"        => Array.new(4096) { random.rand(0x110000) },
}

sets.each do |name, codepoints|
  chars = codepoints.map(&.unsafe_chr)
  props = codepoints.map { |cp| UnicodeWidth.props(cp) }
  policy = UnicodeWidth::Policy.new
  Bench.group("#{name}: #{codepoints.size} code points") do |job|
    job.report("of(Int32)") { codepoints.each { |cp| Bench.keep(UnicodeWidth.of(cp)) } }
    job.report("of(Char)") { chars.each { |char| Bench.keep(UnicodeWidth.of(char)) } }
    job.report("props") { codepoints.each { |cp| Bench.keep(UnicodeWidth.props(cp).plain? ? 1 : 0) } }
    job.report("Policy#cells") { props.each { |prop| Bench.keep(policy.cells(prop)) } }
  end
end

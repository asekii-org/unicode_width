require "../bench_helper"

POLICIES = {
  "default"          => UnicodeWidth::Policy.new,
  "ambiguous: 2"     => UnicodeWidth::Policy.new(ambiguous: 2),
  "graphemes: false" => UnicodeWidth::Policy.new(graphemes: false),
  "escapes: false"   => UnicodeWidth::Policy.new(escapes: false),
}

Bench::SAMPLES.each do |name, line|
  Bench.group(Bench.title(name, line)) do |job|
    POLICIES.each do |label, policy|
      job.report("of(String) #{label}") { Bench.keep(UnicodeWidth.of(line, policy)) }
    end
  end
end

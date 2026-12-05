require "benchmark"
require "../src/unicode_width"

module Bench
  WARMUP      = 500.milliseconds
  CALCULATION = 2.seconds

  # One line of each kind of text the benches measure.
  SAMPLES = {
    "ASCII" => "  def render(screen : Screen, row : Int32) : Nil # draws one status line, 80 columns ",
    "Latin" => "Größenänderung für Fenster: Überschrift, Säulen, Zwischenräume und Ränder neu",
    "CJK"   => "漢字とかなの混じった文章を端末に表示するときの幅を計算します。全角文字が多い。",
    "emoji" => "\u{1F469}\u{200D}\u{1F4BB} ok \u{1F1F3}\u{1F1F1} \u{1F44B}\u{1F3FD} \u{263A}\u{FE0F} \u{231A}\u{FE0E} " \
               "1\u{FE0F}\u{20E3} \u{1F3F4}\u{E0067}\u{E0062}\u{E0073}\u{E0063}\u{E0074}\u{E007F} deploy \u{1F680} " \
               "done \u{2705} \u{1F468}\u{200D}\u{1F469}\u{200D}\u{1F467}\u{200D}\u{1F466} \u{1F389}",
    "combining" => "e\u{0301} a\u{0308} \u{0915}\u{094D}\u{0937} \u{0E01}\u{0E33} \u{1100}\u{1161}\u{11A8} " \
                   "n\u{0303}o\u{0302} Z\u{0335}a\u{0336}l\u{0337}g\u{0338}o",
    "ambiguous" => "±×÷ 25°C ½ ¼ ← → ↑ ↓ ① ② ③ Ω α β γ ★ ☆ ○ ● ◎ ※ … — ‘quoted’ “text” §3 ¶2",
    "styled"    => "\e[1;34mINFO\e[0m \e]8;;https://ci.example.org/builds/1234\e\\build #1234\e]8;;\e\\ " \
                "finished in \e[32m12.3s\e[0m with \e[33m2 warnings\e[0m and \e[31m0 errors\e[0m",
  }

  class_property sink = 0_u64

  def self.group(title : String, & : Benchmark::IPS::Job ->) : Nil
    puts
    puts title
    Benchmark.ips(warmup: WARMUP, calculation: CALCULATION) { |job| yield job }
  end

  def self.keep(value : Int) : Nil
    @@sink &+= value.to_u64!
  end

  # Returns the header of a group over *text*.
  def self.title(name : String, text : String) : String
    "#{name}: #{text.bytesize} bytes, #{UnicodeWidth.of(text)} cells"
  end
end

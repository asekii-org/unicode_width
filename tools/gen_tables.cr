# Generates src/unicode_width/data/tables.bin (the per-code-point `UnicodeWidth::Props`, embedded
# by src/unicode_width/tables.cr) from the Unicode Character Database files vendored in .ucd/.
# Cell widths follow kitty's rules (docs/text-sizing-protocol, gen/wcwidth.py).
#
# tables.bin: the ASCII header line "UNICODE-WIDTH <version> <shift> <stage-1 entry bytes>
# <props>\n", then the distinct props (little-endian UInt16 each), stage 1 (the block of every
# 2**shift code points, little-endian, 1 or 2 bytes each) and stage 2 (a props index per code
# point of each block).
#
# .ucd/ mirrors FILES of Public/<version>/; .ucd/VERSION names the version it holds.
#
# usage: crystal run tools/gen_tables.cr              (generate from .ucd/)
#        crystal run tools/gen_tables.cr -- --fetch   (replace .ucd/ with FILES from unicode.org)
require "http/client"
require "../src/unicode_width/props"

UNICODE_VERSION = "18.0.0"
SOURCE          = "https://www.unicode.org/Public/#{UNICODE_VERSION}"
UCD             = ".ucd"
UCD_VERSION     = File.join(UCD, "VERSION")
OUT_TABLES      = "src/unicode_width/data/tables.bin"
MAGIC           = "UNICODE-WIDTH"
SIZE            = 0x110000
SHIFTS          = 4..10
WIDE_RANGES     = {0x3400..0x4DBF, 0x4E00..0x9FFF, 0xF900..0xFAFF, 0x20000..0x2FFFD, 0x30000..0x3FFFD}
SKIN_TONES      = 0x1F3FB..0x1F3FF
INDICATORS      = 0x1F1E6..0x1F1FF

# Every file vendored in .ucd/: those the generator reads and those the conformance specs read.
FILES = {
  "ucd/extracted/DerivedGeneralCategory.txt",
  "ucd/PropList.txt",
  "ucd/EastAsianWidth.txt",
  "ucd/auxiliary/GraphemeBreakProperty.txt",
  "ucd/auxiliary/GraphemeBreakTest.txt",
  "ucd/DerivedCoreProperties.txt",
  "ucd/emoji/emoji-data.txt",
  "ucd/emoji/emoji-variation-sequences.txt",
  "emoji/emoji-sequences.txt",
  "emoji/emoji-test.txt",
}

# Downloads every file of FILES before writing any, so a failed fetch leaves .ucd/ untouched.
def fetch_all : Nil
  bodies = FILES.map do |path|
    STDERR.puts "fetching #{path}"
    response = HTTP::Client.get("#{SOURCE}/#{path}")
    abort "#{path}: HTTP #{response.status_code}" unless response.success?
    response.body
  end
  FILES.zip(bodies) do |path, body|
    target = File.join(UCD, path)
    Dir.mkdir_p(File.dirname(target))
    File.write(target, body)
  end
  File.write(UCD_VERSION, "#{UNICODE_VERSION}\n")
  STDERR.puts "#{UCD}: Unicode #{UNICODE_VERSION}, #{FILES.size} files"
end

def read(path : String) : String
  abort "#{path}: not in FILES" unless FILES.includes?(path)
  File.read(File.join(UCD, path))
end

def codepoints(spec : String) : Range(Int32, Int32)
  first, _, last = spec.partition("..")
  first.to_i(16)..(last.empty? ? first : last).to_i(16)
end

def each_record(text : String, & : Array(String) ->) : Nil
  text.each_line do |line|
    data = line.partition('#')[0].strip
    yield data.split(';').map(&.strip) unless data.empty?
  end
end

def each_range(text : String, & : Range(Int32, Int32), Array(String) ->) : Nil
  each_record(text) { |fields| yield codepoints(fields[0]), fields }
end

if ARGV[0]? == "--fetch"
  fetch_all
  exit
end

vendored = File.exists?(UCD_VERSION) ? File.read(UCD_VERSION).strip : "missing"
abort "#{UCD}: Unicode #{vendored}, expected #{UNICODE_VERSION} (run make ucd)" unless vendored == UNICODE_VERSION

category = Array(String).new(SIZE, "Cn")
ignorable = Bytes.new(SIZE)
eaw_wide = Bytes.new(SIZE)
eaw_ambiguous = Bytes.new(SIZE)
gcb = Array(UnicodeWidth::Break).new(SIZE, UnicodeWidth::Break::Other)
incb = Array(UnicodeWidth::Conjunct).new(SIZE, UnicodeWidth::Conjunct::None)
pictographic = Bytes.new(SIZE)
emoji_base = Bytes.new(SIZE)
emoji_wide = Bytes.new(SIZE)

each_range(read("ucd/extracted/DerivedGeneralCategory.txt")) do |range, fields|
  range.each { |cp| category[cp] = fields[1] }
end

each_range(read("ucd/PropList.txt")) do |range, fields|
  range.each { |cp| ignorable[cp] = 1 } if fields[1] == "Other_Default_Ignorable_Code_Point"
end

each_range(read("ucd/EastAsianWidth.txt")) do |range, fields|
  case fields[1]
  when "W", "F" then range.each { |cp| eaw_wide[cp] = 1 }
  when "A"      then range.each { |cp| eaw_ambiguous[cp] = 1 }
  end
end
WIDE_RANGES.each { |range| range.each { |cp| eaw_wide[cp] = 1 unless eaw_ambiguous[cp] == 1 } }

each_range(read("ucd/auxiliary/GraphemeBreakProperty.txt")) do |range, fields|
  value = UnicodeWidth::Break.parse?(fields[1]) || abort "unknown Grapheme_Cluster_Break #{fields[1]}"
  range.each { |cp| gcb[cp] = value }
end

each_range(read("ucd/DerivedCoreProperties.txt")) do |range, fields|
  next unless fields[1] == "InCB"
  value = UnicodeWidth::Conjunct.parse?(fields[2]) || abort "unknown Indic_Conjunct_Break #{fields[2]}"
  range.each { |cp| incb[cp] = value }
end

each_range(read("ucd/emoji/emoji-data.txt")) do |range, fields|
  range.each { |cp| pictographic[cp] = 1 } if fields[1] == "Extended_Pictographic"
end

each_record(read("emoji/emoji-sequences.txt")) do |fields|
  sequence = fields[0].split
  case fields[1]
  when "Basic_Emoji"
    codepoints(sequence[0]).each do |cp|
      emoji_base[cp] = 1
      emoji_wide[cp] = 1 if sequence.size == 1
    end
  when "Emoji_Keycap_Sequence"
    emoji_base[sequence[0].to_i(16)] = 1
  when "RGI_Emoji_Flag_Sequence"
    sequence.each do |hex|
      emoji_base[hex.to_i(16)] = 1
      emoji_wide[hex.to_i(16)] = 1
    end
  when "RGI_Emoji_Tag_Sequence", "RGI_Emoji_Modifier_Sequence"
    emoji_base[sequence[0].to_i(16)] = 1
    emoji_wide[sequence[0].to_i(16)] = 1
  end
end

def mark?(cp : Int32, category : String, ignorable : Bool) : Bool
  cp == 0 || category.starts_with?('M') || category == "Cf" || ignorable || cp.in?(SKIN_TONES)
end

def noncharacter?(cp : Int32) : Bool
  cp & 0xFFFE == 0xFFFE || 0xFDD0 <= cp <= 0xFDEF
end

props = Array(UInt16).new(SIZE) do |cp|
  cells = if cp.in?(INDICATORS) || eaw_wide[cp] == 1 || emoji_wide[cp] == 1
            UnicodeWidth::Cells::Two
          elsif mark?(cp, category[cp], ignorable[cp] == 1)
            UnicodeWidth::Cells::Zero
          elsif eaw_ambiguous[cp] == 1
            UnicodeWidth::Cells::Ambiguous
          else
            UnicodeWidth::Cells::One
          end
  invalid = category[cp].in?("Cc", "Cs") || noncharacter?(cp)
  UnicodeWidth::Props.pack(gcb[cp], incb[cp], pictographic[cp] == 1, emoji_base[cp] == 1, cells, invalid).bits
end

distinct = props.uniq.sort!
abort "too many distinct props (#{distinct.size})" if distinct.size > 256
index = distinct.each_with_index.to_h

record Layout, shift : Int32, entry : Int32, stage1 : Array(Int32), stage2 : Array(Bytes) do
  def bytesize(props : Int32) : Int32
    2 * props + entry * stage1.size + stage2.size * (1 << shift)
  end
end

layouts = SHIFTS.map do |shift|
  blocks = [] of Bytes
  ids = {} of Bytes => Int32
  stage1 = (0...SIZE).step(1 << shift).map do |base|
    block = Bytes.new(1 << shift) { |i| index[props[base + i]].to_u8 }
    ids[block] ||= (blocks << block; blocks.size - 1)
  end.to_a
  Layout.new(shift, blocks.size > 256 ? 2 : 1, stage1, blocks)
end
layout = layouts.min_by(&.bytesize(distinct.size))
abort "too many blocks (#{layout.stage2.size})" if layout.stage2.size > 0x10000

Dir.mkdir_p(File.dirname(OUT_TABLES))
File.open(OUT_TABLES, "wb") do |io|
  io << MAGIC << ' ' << UNICODE_VERSION << ' ' << layout.shift << ' ' << layout.entry << ' ' << distinct.size << '\n'
  distinct.each { |value| io.write_bytes(value, IO::ByteFormat::LittleEndian) }
  layout.stage1.each do |block|
    io.write_byte((block & 0xFF).to_u8)
    io.write_byte((block >> 8).to_u8) if layout.entry == 2
  end
  layout.stage2.each { |block| io.write(block) }
end

STDERR.puts "#{OUT_TABLES}: #{layout.bytesize(distinct.size)} bytes, #{distinct.size} props, " \
            "#{layout.stage2.size} blocks of #{1 << layout.shift}"

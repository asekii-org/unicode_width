require "spec"
require "../src/unicode_width"

UCD = File.expand_path("../.ucd", __DIR__)

LEGACY = UnicodeWidth::Policy.new(graphemes: false)
WIDE   = UnicodeWidth::Policy.new(ambiguous: 2)
RAW    = UnicodeWidth::Policy.new(escapes: false)

def clusters(text : String | Bytes, policy = UnicodeWidth::Policy.new) : Array({Int32, Int32, Int32})
  found = [] of {Int32, Int32, Int32}
  UnicodeWidth.each_cluster(text, policy) { |offset, size, width| found << {offset, size, width} }
  found
end

def hex(sequence : String) : String
  String.build { |io| sequence.split.each { |code| io << code.to_i(16).chr } }
end

# The widths *stream* yields for what the block writes with `write`, then at flush. The stream is a
# struct: `write` closes over this copy, so every chunk reaches the stream that is flushed.
def widths(stream : UnicodeWidth::Stream = UnicodeWidth::Stream.new, & : Proc(String | Bytes | UnicodeWidth::Codepoint, Nil), Array(Int32) ->) : Array(Int32)
  found = [] of Int32
  write = ->(input : String | Bytes | UnicodeWidth::Codepoint) do
    stream.write(input) { |width| found << width }
    nil
  end
  yield write, found
  stream.flush { |width| found << width }
  found
end

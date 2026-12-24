require "../spec_helper"

describe "UnicodeWidth.fit" do
  it "finds the longest start that fits" do
    UnicodeWidth.fit("hello", 3).should eq({3, 3})
    UnicodeWidth.fit("hello", 10).should eq({5, 5})
    UnicodeWidth.fit("", 3).should eq({0, 0})
    UnicodeWidth.fit("abc", 0).should eq({0, 0})
  end

  it "leaves out a wide cluster that does not fit" do
    UnicodeWidth.fit("漢字abc", 3).should eq({3, 2})
    UnicodeWidth.fit("漢字abc", 4).should eq({6, 4})
  end

  it "keeps clusters whole" do
    UnicodeWidth.fit("e\u{0301}x", 1).should eq({3, 1})
    UnicodeWidth.fit("\u{1F469}\u{200D}\u{1F4BB}x", 1).should eq({0, 0})
  end

  it "takes in zero-width clusters before the first that does not fit" do
    UnicodeWidth.fit("ab\e[0mcd", 2).should eq({6, 2})
    UnicodeWidth.fit("\e[1mab", 0).should eq({4, 0})
  end

  it "measures Bytes alike" do
    UnicodeWidth.fit("漢字".to_slice, 3).should eq({3, 2})
  end
end

describe "UnicodeWidth.truncate" do
  it "cuts text that does not fit and ends it in the tail" do
    UnicodeWidth.truncate("hello world", 8).should eq("hello w…")
    UnicodeWidth.truncate("hello world", 8, "...").should eq("hello...")
    UnicodeWidth.truncate("hello world", 5, "").should eq("hello")
  end

  it "returns text that fits as it is" do
    text = "hello"
    UnicodeWidth.truncate(text, 5).should be(text)
    UnicodeWidth.truncate(text, 9).should be(text)
  end

  it "does not split a wide cluster" do
    UnicodeWidth.truncate("漢字漢字", 6).should eq("漢字…")
    UnicodeWidth.truncate("漢字漢字", 7).should eq("漢字漢…")
  end

  it "leaves out a tail that does not fit by itself" do
    UnicodeWidth.truncate("hello", 0).should eq("")
    UnicodeWidth.truncate("hello", 2, "...").should eq("he")
    UnicodeWidth.truncate("hello", 3, "...").should eq("...")
  end

  it "keeps the escape sequences after the cut" do
    UnicodeWidth.truncate("\e[31mred alert\e[0m", 4).should eq("\e[31mred…\e[0m")
    link = "\e]8;;https://x.org\e\\docs here\e]8;;\e\\"
    UnicodeWidth.truncate(link, 5).should eq("\e]8;;https://x.org\e\\docs…\e]8;;\e\\")
    UnicodeWidth.truncate("a\e[1mb\e[2mc\e[0m", 1, "").should eq("a\e[1m\e[2m\e[0m")
  end

  it "keeps escape sequences after the cut that clusters take in" do
    UnicodeWidth.truncate("\e[31mcafe\e[0m\u{0301} au lait", 4).should eq("\e[31mcaf…\e[0m")
    link = "ab \e]8;;https://x.org\e\\\u{2764}\e]8;;\e\\\u{FE0F} cd"
    UnicodeWidth.truncate(link, 3).should eq("ab…\e]8;;https://x.org\e\\\e]8;;\e\\")
  end

  it "leaves out controls an escape sequence executes after the cut" do
    UnicodeWidth.truncate("abc\e[3\t1m", 1, "").should eq("a\e[31m")
  end

  it "takes a negative number of cells as 0" do
    UnicodeWidth.truncate("", -1).should eq("")
    UnicodeWidth.truncate("abc", -1).should eq("")
    String.build { |io| UnicodeWidth.truncate(io, "", -1) }.should eq("")
  end

  it "keeps nothing after the cut when the policy turns escape sequences off" do
    UnicodeWidth.truncate("abc\e[0m", 2, "", RAW).should eq("ab")
  end

  it "writes to an IO" do
    String.build { |io| UnicodeWidth.truncate(io, "hello world", 8) }.should eq("hello w…")
    String.build { |io| UnicodeWidth.truncate(io, "hello", 8) }.should eq("hello")
  end

  it "follows the policy" do
    UnicodeWidth.truncate("±±±", 3, "", WIDE).should eq("±")
  end
end

describe "UnicodeWidth.pad" do
  it "pads to a number of cells" do
    UnicodeWidth.pad("漢", 4).should eq("漢  ")
    UnicodeWidth.pad("漢", 4, :right).should eq("  漢")
    UnicodeWidth.pad("ab", 5, :center).should eq(" ab  ")
    UnicodeWidth.pad("e\u{0301}", 3).should eq("e\u{0301}  ")
  end

  it "returns text that takes the cells or more as it is" do
    text = "hello"
    UnicodeWidth.pad(text, 5).should be(text)
    UnicodeWidth.pad(text, 3).should be(text)
  end

  it "pads after escape sequences" do
    UnicodeWidth.pad("\e[1mab\e[0m", 4).should eq("\e[1mab\e[0m  ")
  end

  it "takes the cells where a space would join the text" do
    UnicodeWidth.pad("\u{0600}123", 6, :right).should eq("    \u{0600}123")
    UnicodeWidth.pad("ab\e[", 5).should eq("ab   \e[")
    UnicodeWidth.pad("ab\e", 5, :center).should eq(" ab  \e")
    ["\u{0600}1", "x\e]8;;u", "\u{0600}\e["].each do |text|
      {UnicodeWidth::Align::Left, UnicodeWidth::Align::Right, UnicodeWidth::Align::Center}.each do |align|
        UnicodeWidth.of(UnicodeWidth.pad(text, 6, align)).should eq(6)
      end
    end
  end

  it "writes to an IO" do
    String.build { |io| UnicodeWidth.pad(io, "ab", 4, :right) }.should eq("  ab")
    String.build { |io| UnicodeWidth.pad(io, "hello", 3, :center) }.should eq("hello")
  end

  it "follows the policy" do
    UnicodeWidth.pad("±", 3, policy: WIDE).should eq("± ")
  end
end

describe "UnicodeWidth.offset_at" do
  it "finds the cluster that covers a column" do
    UnicodeWidth.offset_at("a漢b", 0).should eq(0)
    UnicodeWidth.offset_at("a漢b", 1).should eq(1)
    UnicodeWidth.offset_at("a漢b", 2).should eq(1)
    UnicodeWidth.offset_at("a漢b", 3).should eq(4)
  end

  it "gives the size of the text past its last cell" do
    UnicodeWidth.offset_at("a漢b", 4).should eq(5)
    UnicodeWidth.offset_at("", 0).should eq(0)
  end

  it "skips zero-width clusters" do
    UnicodeWidth.offset_at("\e[1mab", 0).should eq(4)
    UnicodeWidth.offset_at("a\tb", 1).should eq(2)
  end

  it "raises on a negative column" do
    expect_raises(ArgumentError, "column must not be negative, not -1") { UnicodeWidth.offset_at("ab", -1) }
  end

  it "measures Bytes alike" do
    UnicodeWidth.offset_at("a漢b".to_slice, 2).should eq(1)
  end
end

describe "UnicodeWidth.column" do
  it "moves a tab to the next tab stop" do
    UnicodeWidth.column("a\tb").should eq(9)
    UnicodeWidth.column("\t\t").should eq(16)
    UnicodeWidth.column("abcdefgh\tx").should eq(17)
    UnicodeWidth.column("漢\t").should eq(8)
  end

  it "starts from a column" do
    UnicodeWidth.column("\tx", from: 3).should eq(9)
    UnicodeWidth.column("ab", from: 5).should eq(7)
  end

  it "takes the tab stop interval" do
    UnicodeWidth.column("a\tb", tab: 4).should eq(5)
    UnicodeWidth.column("a\tb", tab: 1).should eq(3)
  end

  it "moves a carriage return to column 0 and a backspace back one column" do
    UnicodeWidth.column("abc\rde").should eq(2)
    UnicodeWidth.column("ab\bc").should eq(2)
    UnicodeWidth.column("\b\bx", from: 1).should eq(1)
    UnicodeWidth.column("ab\rx", from: 5).should eq(1)
  end

  it "leaves other controls and escape sequences in place" do
    UnicodeWidth.column("ab\n").should eq(2)
    UnicodeWidth.column("\e[1m\tx\e[0m").should eq(9)
    UnicodeWidth.column("\e[3\t1mX").should eq(9)
  end

  it "raises on a tab stop interval below 1" do
    expect_raises(ArgumentError, "tab stops must be at least 1 column apart, not 0") { UnicodeWidth.column("a", tab: 0) }
  end

  it "measures Bytes alike" do
    UnicodeWidth.column("a\tb".to_slice).should eq(9)
  end
end

describe "UnicodeWidth.expand_tabs" do
  it "replaces tabs with spaces to the next tab stop" do
    UnicodeWidth.expand_tabs("a\tb").should eq("a       b")
    UnicodeWidth.expand_tabs("漢\tb", tab: 4).should eq("漢  b")
    UnicodeWidth.expand_tabs("\tx", from: 6).should eq("  x")
    UnicodeWidth.expand_tabs("\e[1m\tx\e[0m", tab: 2).should eq("\e[1m  x\e[0m")
  end

  it "returns text without tabs as it is" do
    text = "hello"
    UnicodeWidth.expand_tabs(text).should be(text)
  end

  it "measures as column does" do
    ["a\tb", "漢\t\tx", "ab\rc\td", "e\u{0301}\tx"].each do |text|
      UnicodeWidth.of(UnicodeWidth.expand_tabs(text, tab: 4)).should eq(UnicodeWidth.column(text, tab: 4)) unless text.includes?('\r')
    end
  end

  it "writes to an IO" do
    String.build { |io| UnicodeWidth.expand_tabs(io, "a\tb", 4) }.should eq("a   b")
  end

  it "raises on a tab stop interval below 1" do
    expect_raises(ArgumentError) { UnicodeWidth.expand_tabs("a\tb", tab: 0) }
  end
end

describe "UnicodeWidth layout" do
  texts = [
    "", "\t", "hello world", "a\tb\t\tc", "漢字\tかな", "e\u{0301}\t\u{1F469}\u{200D}\u{1F4BB}x",
    "\e[1mbold\t\e[31mred\e[0m tail\e[0m", "\e]8;;http://x\e\\li\tnk\e]8;;\e\\", "a\e[3\t1mb", "ab\e[",
    "\u{0600}123", "ab\b\b\t\tc\rd\t", String.new(Bytes[0x61, 0xFF, 0x09, 0xE6, 0xBC]),
  ]
  policies = [
    UnicodeWidth::Policy.new, UnicodeWidth::Policy.new(ambiguous: 2),
    UnicodeWidth::Policy.new(graphemes: false), UnicodeWidth::Policy.new(escapes: false),
  ]

  it "returns the bytes it writes to an IO" do
    texts.each_cartesian(policies) do |text, policy|
      {-1, 0, 1, 3, 8, 40}.each do |cells|
        {"", "…", "漢字"}.each do |tail|
          written = String.build { |io| UnicodeWidth.truncate(io, text, cells, tail, policy) }
          UnicodeWidth.truncate(text, cells, tail, policy).to_slice.should eq(written.to_slice)
        end
        UnicodeWidth::Align.each do |align|
          written = String.build { |io| UnicodeWidth.pad(io, text, cells, align, policy) }
          UnicodeWidth.pad(text, cells, align, policy).to_slice.should eq(written.to_slice)
        end
      end
      {1, 4, 8, 64, 65, 1000}.each do |tab|
        {0, 3, 63}.each do |from|
          written = String.build { |io| UnicodeWidth.expand_tabs(io, text, tab, from, policy) }
          UnicodeWidth.expand_tabs(text, tab, from, policy).to_slice.should eq(written.to_slice)
        end
      end
    end
  end

  it "returns strings that know their size" do
    UnicodeWidth.truncate("漢字かな", 5).size.should eq(3)
    UnicodeWidth.pad("漢字", 6).size.should eq(4)
    UnicodeWidth.expand_tabs("漢\t字", tab: 4).size.should eq(4)
  end
end

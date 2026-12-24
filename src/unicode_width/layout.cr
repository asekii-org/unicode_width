require "./engine"

module UnicodeWidth
  private TAB   = 0x09_u8
  private BS    = 0x08_u8
  private CR    = 0x0D_u8
  private SPACE =    0x20

  # The widest tab stops `.expand_tabs` sizes its string for up front. Tabs that take less than
  # they could, as after a backspace, waste up to this many bytes each.
  private MAX_BOUNDED_TAB = 64

  # Sets where `UnicodeWidth.pad` places text in its cells.
  enum Align
    Left
    Right
    Center
  end

  # Returns the longest start of *text* that takes at most *cells* cells, as `{bytes, width}`. It
  # ends at a cluster boundary, and takes in the zero-width clusters (escape sequences, controls)
  # before the first cluster that does not fit.
  #
  # ```
  # UnicodeWidth.fit("漢字abc", 3) # => {3, 2}
  # UnicodeWidth.fit("ab", 5)    # => {2, 2}
  # ```
  def self.fit(text : String, cells : Int32, policy : Policy = Policy.new) : {Int32, Int32}
    fit(text.to_slice, cells, policy)
  end

  # :ditto:
  def self.fit(bytes : Bytes, cells : Int32, policy : Policy = Policy.new) : {Int32, Int32}
    used = 0
    Engine.walk(bytes, policy) do |offset, _, width|
      return {offset, used} if used &+ width > cells
      used &+= width
    end
    {bytes.size, used}
  end

  # Returns *text* cut to at most *cells* cells, ending in *tail* where it was cut. Text that fits
  # comes back as it is. Every escape sequence after the cut is kept, after *tail*, so styles and
  # hyperlinks end as they would have; *tail* is left out when it does not fit by itself. A negative
  # *cells* counts as 0.
  #
  # ```
  # UnicodeWidth.truncate("hello world", 8)               # => "hello w…"
  # UnicodeWidth.truncate("漢字漢字", 6)                      # => "漢字…"
  # UnicodeWidth.truncate("\e[1mhello world\e[0m", 6, "") # => "\e[1mhello \e[0m"
  # ```
  def self.truncate(text : String, cells : Int32, tail : String = "…", policy : Policy = Policy.new) : String
    bytes = text.to_slice
    cut, tail = cut(bytes, cells, tail, policy)
    return text if cut < 0
    size = cut.to_i64 + tail.bytesize
    each_escape(bytes, cut) { |_, escape| size += escape } if policy.escapes?
    build(size) { |buffer| cut_off(buffer, bytes, cut, tail, policy) }
  end

  # Writes *text* to *io*, cut as `.truncate` cuts it.
  def self.truncate(io : IO, text : String, cells : Int32, tail : String = "…", policy : Policy = Policy.new) : Nil
    bytes = text.to_slice
    cut, tail = cut(bytes, cells, tail, policy)
    if cut < 0
      io.write(bytes)
    else
      cut_off(io, bytes, cut, tail, policy)
    end
  end

  # Returns *text* padded with spaces to *cells* cells, placed by *align*; `Align::Center` puts an
  # odd space on the right. Text that takes *cells* or more comes back as it is. The result takes
  # *cells* cells even where a space would join the text: spaces go before an escape sequence that
  # *text* leaves open, and one more is added where a leading space joins a prepended mark.
  #
  # ```
  # UnicodeWidth.pad("漢", 4)           # => "漢  "
  # UnicodeWidth.pad("漢", 4, :right)   # => "  漢"
  # UnicodeWidth.pad("ab", 5, :center) # => " ab  "
  # ```
  def self.pad(text : String, cells : Int32, align : Align = Align::Left, policy : Policy = Policy.new) : String
    left, right, split = padding(text, cells, align, policy)
    return text if left == 0 && right == 0
    build(text.bytesize.to_i64 + left + right) { |buffer| padded(buffer, text, left, right, split) }
  end

  # Writes *text* to *io*, padded as `.pad` pads it.
  def self.pad(io : IO, text : String, cells : Int32, align : Align = Align::Left, policy : Policy = Policy.new) : Nil
    left, right, split = padding(text, cells, align, policy)
    padded(io, text, left, right, split)
  end

  # Returns the byte offset of the cluster that covers *column* (from 0) when *text* is drawn from
  # column 0, or the size of *text* when *column* is past its last cell. Zero-width clusters cover
  # no column. Raises `ArgumentError` when *column* is negative.
  #
  # ```
  # UnicodeWidth.offset_at("a漢b", 2) # => 1
  # UnicodeWidth.offset_at("a漢b", 3) # => 4
  # UnicodeWidth.offset_at("a漢b", 9) # => 5
  # ```
  def self.offset_at(text : String, column : Int32, policy : Policy = Policy.new) : Int32
    offset_at(text.to_slice, column, policy)
  end

  # :ditto:
  def self.offset_at(bytes : Bytes, column : Int32, policy : Policy = Policy.new) : Int32
    raise ArgumentError.new("column must not be negative, not #{column}") if column < 0
    reached = 0
    Engine.walk(bytes, policy) do |offset, _, width|
      reached &+= width
      return offset if column < reached
    end
    bytes.size
  end

  # Returns the column the cursor reaches when one line of *text* is drawn from column *from*: a
  # cluster moves it by its width, a tab to the next multiple of *tab*, a carriage return to column
  # 0 and a backspace back one column, not past column 0. Other controls leave it in place. Raises
  # `ArgumentError` when *tab* is less than 1.
  #
  # ```
  # UnicodeWidth.column("a\tb")         # => 9
  # UnicodeWidth.column("\tx", from: 3) # => 9
  # UnicodeWidth.column("a\tb", tab: 4) # => 5
  # UnicodeWidth.column("abc\rd")       # => 1
  # ```
  def self.column(text : String, from : Int32 = 0, tab : Int32 = 8, policy : Policy = Policy.new) : Int32
    column(text.to_slice, from, tab, policy)
  end

  # :ditto:
  def self.column(bytes : Bytes, from : Int32 = 0, tab : Int32 = 8, policy : Policy = Policy.new) : Int32
    check_tab(tab)
    at = from
    Engine.walk(bytes, policy) do |offset, _, width|
      at = advance(at, bytes.unsafe_fetch(offset), width, tab)
    end
    at
  end

  # Returns *text* with every tab replaced by the spaces that reach the next multiple of *tab*,
  # drawn from column *from* as `.column` draws it. Text without tabs comes back as it is. Raises
  # `ArgumentError` when *tab* is less than 1.
  #
  # ```
  # UnicodeWidth.expand_tabs("a\tb")         # => "a       b"
  # UnicodeWidth.expand_tabs("漢\tb", tab: 4) # => "漢  b"
  # UnicodeWidth.expand_tabs("\tx", from: 6) # => "  x"
  # ```
  def self.expand_tabs(text : String, tab : Int32 = 8, from : Int32 = 0, policy : Policy = Policy.new) : String
    check_tab(tab)
    bytes = text.to_slice
    first = bytes.index(TAB)
    return text unless first
    return String.build(bytes.size) { |io| expanded(io, bytes, tab, from, policy) } if tab > MAX_BOUNDED_TAB
    tabs = bytes[first..].count(TAB)
    build(bytes.size + tabs.to_i64 * (tab &- 1)) { |buffer| expanded(buffer, bytes, tab, from, policy) }
  end

  # Writes *text* to *io*, with tabs expanded as `.expand_tabs` expands them.
  def self.expand_tabs(io : IO, text : String, tab : Int32 = 8, from : Int32 = 0, policy : Policy = Policy.new) : Nil
    check_tab(tab)
    bytes = text.to_slice
    if text.byte_index(TAB)
      expanded(io, bytes, tab, from, policy)
    else
      io.write(bytes)
    end
  end

  private def self.check_tab(tab : Int32) : Nil
    raise ArgumentError.new("tab stops must be at least 1 column apart, not #{tab}") if tab < 1
  end

  # Moves the cursor at *at* past a cluster of *width* that starts with *byte*.
  @[AlwaysInline]
  private def self.advance(at : Int32, byte : UInt8, width : Int32, tab : Int32) : Int32
    return at &+ width if width > 0
    case byte
    when TAB then (at // tab &+ 1) &* tab
    when CR  then 0
    when BS  then at > 0 ? at &- 1 : 0
    else          at
    end
  end

  # The output of a method that returns a `String`: takes the calls the writers below make on an
  # `IO`, and raises rather than write past its end. A struct, so the writers return it.
  private struct Buffer
    def initialize(@bytes : Bytes)
      @size = 0
    end

    getter size : Int32

    def write(bytes : Bytes) : Nil
      bytes.copy_to(@bytes[@size, bytes.size])
      @size &+= bytes.size
    end

    def <<(text : String) : self
      write(text.to_slice)
      self
    end

    def <<(char : Char) : self
      @bytes[@size] = char.ord.to_u8
      @size &+= 1
      self
    end
  end

  # Returns the text the block writes to a `Buffer` of *capacity* bytes. An exact *capacity* makes
  # the string in one allocation; a larger one adds a shrinking one.
  private def self.build(capacity : Int64, & : Buffer -> Buffer) : String
    String.new(capacity) do |ptr|
      buffer = yield Buffer.new(ptr.to_slice(capacity.to_i32))
      {buffer.size, 0}
    end
  end

  # Finds where `.truncate` cuts *bytes*: `{offset, tail}`, or an offset of -1 when they fit.
  # One walk that stops at the first cluster past *cells*.
  private def self.cut(bytes : Bytes, cells : Int32, tail : String, policy : Policy) : {Int32, String}
    cells = 0 if cells < 0
    tail_width = of(tail, policy)
    tail, tail_width = "", 0 if tail_width > cells
    budget = cells &- tail_width
    cut = -1
    used = 0
    Engine.walk(bytes, policy) do |offset, _, width|
      cut = offset if cut < 0 && used &+ width > budget
      used &+= width
      return {cut, tail} if used > cells
    end
    {-1, tail}
  end

  private def self.cut_off(io : T, bytes : Bytes, cut : Int32, tail : String, policy : Policy) : T forall T
    io.write(bytes[0, cut])
    io << tail
    each_escape(bytes, cut) { |start, size| io.write(bytes[start, size]) } if policy.escapes?
    io
  end

  # Yields `{offset, size}` of every escape sequence in *bytes* from *from* on, wherever clusters
  # put it. Controls a sequence executes are left out. Returns the offset of a sequence still open
  # at the end, or the size of *bytes*.
  private def self.each_escape(bytes : Bytes, from : Int32, & : Int32, Int32 ->) : Int32
    ptr = bytes.to_unsafe
    size = bytes.size
    escape = Escape.new
    while esc = bytes.index(Escape::ESC.to_u8, from)
      escape.start
      start = esc
      i = esc &+ 1
      until escape.ground? || i >= size
        n = escape.scan(ptr + i, size &- i)
        if n > 0
          i &+= n
          next
        end
        codepoint, length = UTF8.decode(ptr + i, size &- i)
        length = -length if length < 0
        unless escape.step(codepoint)
          yield start, i &- start
          start = i &+ length
        end
        i &+= length
      end
      yield start, i &- start if i > start
      return esc unless escape.ground?
      from = i
    end
    size
  end

  # Returns the spaces `.pad` puts left and right of *text*, and the offset they split it at.
  private def self.padding(text : String, cells : Int32, align : Align, policy : Policy) : {Int32, Int32, Int32}
    bytes = text.to_slice
    space = cells &- of(bytes, policy)
    return {0, 0, bytes.size} if space <= 0
    left = case align
           in .left?   then 0
           in .right?  then space
           in .center? then space // 2
           end
    right = space &- left
    return {left, right, bytes.size} if text.ascii_only? && !bytes.includes?(Escape::ESC.to_u8)
    split = policy.escapes? ? each_escape(bytes, 0) { } : bytes.size
    width = 0
    loop do
      last, width = width, padded_width(bytes, left, right, split, policy)
      short = cells &- width
      break if short <= 0 || width <= last
      if align.right? || right == 0 && left > 0
        left &+= short
      else
        right &+= short
      end
    end
    {left, right, split}
  end

  private def self.padded_width(bytes : Bytes, left : Int32, right : Int32, split : Int32, policy : Policy) : Int32
    engine = Engine.new(policy)
    ptr = bytes.to_unsafe
    left.times { engine.put(SPACE, 0) { } }
    engine.feed(ptr, split, true) { }
    right.times { engine.put(SPACE, 0) { } }
    engine.feed(ptr + split, bytes.size &- split, true) { }
    engine.total
  end

  private def self.padded(io : T, text : String, left : Int32, right : Int32, split : Int32) : T forall T
    bytes = text.to_slice
    left.times { io << ' ' }
    io.write(bytes[0, split])
    right.times { io << ' ' }
    io.write(bytes[split, bytes.size &- split])
    io
  end

  private def self.expanded(io : T, bytes : Bytes, tab : Int32, from : Int32, policy : Policy) : T forall T
    at = from
    run = 0
    Engine.walk(bytes, policy) do |offset, _, width|
      byte = bytes.unsafe_fetch(offset)
      to = advance(at, byte, width, tab)
      if byte == TAB && width == 0
        io.write(bytes[run, offset &- run])
        (to &- at).times { io << ' ' }
        run = offset &+ 1
      end
      at = to
    end
    io.write(bytes[run, bytes.size &- run])
    io
  end
end

Streams
=======

``UnicodeWidth::Stream`` measures text arriving in pieces: UTF-8 chunks split
anywhere (even mid-sequence or mid-escape), or single code points. It offers
two views of the same state.

Cluster widths
--------------

``write`` yields each cluster's width once finished, i.e. when the next one
starts. ``flush`` ends the text: it yields the open cluster, and an unfinished
UTF-8 sequence becomes U+FFFD.

.. code-block:: crystal

   stream = UnicodeWidth::Stream.new
   stream.write(Bytes[0xE6]) { |w| p w }             # nothing finished yet
   stream.write(Bytes[0xBC, 0xA2, 0x61]) { |w| p w } # 2  "漢"
   stream.flush { |w| p w }                          # 1  "a"
   stream.write('\u{1F469}') { |w| p w }             # code points work too

Cursor movement
---------------

``advance`` returns how far the input moved the cursor, as a terminal moves
it: a cluster's cells when it starts, then +1 or −1 when a later code point
resizes it.

.. code-block:: crystal

   cursor = UnicodeWidth::Stream.new
   cursor.advance('\u{231A}')                       # => 2   ⌚
   cursor.advance('\u{FE0E}')                       # => -1  text presentation
   cursor.advance('\u{0E01}')                       # => 1   ก
   cursor.advance('\u{0E33}')                       # => 1   SARA AM widens the cell
   cursor.advance("\u{1F469}\u{200D}\u{1F4BB} ok") # => 5
   cursor.advance("\e]8;;https://exa")              # => 0
   cursor.advance("mple.org\e\\link")               # => 4

Rules
-----

- After ``flush``, input starts fresh: no cell to join, outside any escape
  sequence.
- ``Stream`` is a struct and allocates nothing. Keep it in a local or instance
  variable and call methods on it there: a copy (argument, block parameter,
  getter result) diverges from the original.

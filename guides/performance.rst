Performance
===========

Lines of about 80 columns, Intel i5-1240P, pinned to one performance core. The
styled line holds ten escape sequences (styles and an OSC 8 hyperlink).

.. list-table::
   :header-rows: 1

   * - Line (bytes)
     - ``of(String)``
     - ``each_cluster``
     - ``Stream#advance``
   * - ASCII (85)
     - 16 ns
     - 42 ns
     - 17 ns
   * - Latin (85)
     - 73 ns
     - 103 ns
     - 78 ns
   * - CJK (117)
     - 206 ns
     - 211 ns
     - 238 ns
   * - emoji (135)
     - 295 ns
     - 336 ns
     - 322 ns
   * - combining (55)
     - 172 ns
     - 258 ns
     - 238 ns
   * - styled (149)
     - 197 ns
     - 223 ns
     - 195 ns

No allocations. For comparison, the standard library's
``String#each_grapheme`` takes 1.4–6.3 µs on the same lines without measuring
widths.

The tables add about 34 KB to the binary, embedded at compile time.

Escape sequences
================

Escape sequences take no cells. They are parsed as kitty parses them:

.. list-table::
   :header-rows: 1
   :widths: 35 40 25

   * - Starts with
     - Ends with
     - For example
   * - ``ESC [`` (CSI)
     - the first code point after its parameter and intermediate bytes
       (U+0020 to U+003F)
     - styles ``\e[1;31m``, modes ``\e[?2027h``, cursor moves
   * - ``ESC ]`` (OSC), ``ESC P`` (DCS), ``ESC X``, ``ESC ^``, ``ESC _`` (APC)
     - BEL or ST (``ESC \``)
     - hyperlinks, titles, kitty graphics
   * - ``ESC`` and one of ``% ( ) * + - . / #`` or space
     - the code point after that
     - character sets ``\e(B``
   * - ``ESC`` and anything else
     - that code point
     - ``\e7``, ``\e8``, ``\eM``

A hyperlink's URI sits inside its two OSC 8 sequences, its label between them:

.. code-block:: crystal

   link = "\e]8;;https://example.org\e\\docs\e]8;;\e\\"
   UnicodeWidth.of(link) # => 4
   UnicodeWidth.each_cluster(link) { |o, s, w| p({o, s, w}) }
   # {0, 26, 0}
   # {26, 1, 1}
   # {27, 1, 1}
   # {28, 1, 1}
   # {29, 1, 1}
   # {30, 7, 0}

Rules
-----

- The cell before a sequence stays open: a mark, variation selector or joiner
  after it still joins that cell (kitty rebuilds segmentation state from the
  cell before the cursor). ``"\u{263A}\e[0m\u{FE0F}"`` is 2 cells, one
  cluster.
- Otherwise a run of sequences is its own zero-width cluster.
- Inside a CSI, BEL, BS, HT, LF, VT, FF, CR, SO and SI act without ending the
  sequence; each is its own cluster. Any other code point that cannot continue
  a CSI ends it and is dropped with it, as in kitty: ``"\e[31\e[0m"`` takes 3
  cells (``[0m``).
- An unterminated sequence takes the rest of the text.
- 8-bit C1 controls (U+009B, ...) start no sequence; kitty reads only 7-bit
  ones.
- Cursor movement is not tracked: measure the text between cursor moves.

kitty is stricter about CSI parameter byte order and gives up after 256 KiB,
so malformed or oversized sequences may measure differently there.

``Policy.new(escapes: false)`` makes ESC a plain C0 control and the rest text.

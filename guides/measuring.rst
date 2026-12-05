Measuring text
==============

Code points
-----------

``UnicodeWidth.of(codepoint)`` returns the cells of one code point alone. A
code point is a ``Char``, ``Int32`` or ``UInt32`` (``UnicodeWidth::Codepoint``).

.. code-block:: crystal

   UnicodeWidth.of('a')        # => 1
   UnicodeWidth.of(0x1F600)    # => 2  😀
   UnicodeWidth.of('\u{0301}') # => 0  combining acute accent
   UnicodeWidth.of('\n')       # => 0
   UnicodeWidth.of(0xD800)     # => 0  surrogate

Clusters change widths: ``'\u{263A}'`` (☺) takes 1 cell,
``"\u{263A}\u{FE0F}"`` takes 2. Measure sequences as sequences.

Text
----

``UnicodeWidth.of(text)`` returns the summed cluster widths of a ``String``,
``Bytes``, or ``Enumerable`` of ``Char``, ``Int32`` or ``UInt32``.

.. code-block:: crystal

   UnicodeWidth.of("Größe")                      # => 5
   UnicodeWidth.of("漢字".to_slice)               # => 4
   UnicodeWidth.of([0x1F469, 0x200D, 0x1F4BB])    # => 2  👩‍💻
   UnicodeWidth.of(['1', '\u{FE0F}', '\u{20E3}']) # => 2  1️⃣
   UnicodeWidth.of("\e[31mred\e[0m")             # => 3

Ill-formed UTF-8 counts as U+FFFD, one per maximal subpart (as kitty and the
Unicode Standard do).

Clusters
--------

``UnicodeWidth.each_cluster(text) { |offset, size, width| }`` yields every
cluster in order, without gaps. ``offset`` and ``size`` count bytes for
``String`` and ``Bytes``, code points otherwise.

A cluster is one of:

- code points sharing one cell, ``width`` 1 or 2;
- one C0 control (``\t``, ``\n``, ``\r``, ...), ``width`` 0;
- zero-width code points with no cell to join (at the start, or after a
  control), ``width`` 0;
- a run of escape sequences (see `Escape sequences <escape_sequences.rst>`_),
  ``width`` 0.

.. code-block:: crystal

   UnicodeWidth.each_cluster("a\tb") { |o, s, w| p({o, s, w}) }
   # {0, 1, 1}
   # {1, 1, 0}
   # {2, 1, 1}

The `column helpers <columns.rst>`_ build on these clusters.

Policy
------

``UnicodeWidth::Policy`` describes the target terminal. Every method takes one
as its last argument, default ``Policy.new``.

.. list-table::
   :header-rows: 1
   :widths: 12 10 78

   * - Argument
     - Default
     - Effect
   * - ``ambiguous``
     - ``1``
     - Cells of an East Asian Ambiguous code point (``±``, ``§``, private use,
       U+FFFD): 1, or 2 as CJK terminals draw them. Marks stay at 0.
   * - ``graphemes``
     - ``true``
     - ``true`` follows kitty's algorithm (mode 2027 terminals). ``false``
       follows terminals without grapheme support: every code point with a
       width starts a cell, and variation selectors change nothing.
   * - ``escapes``
     - ``true``
     - ``true`` reads escape sequences as kitty does: they take no cells.
       ``false`` makes ESC a plain C0 control, and what follows it text.

.. code-block:: crystal

   cjk    = UnicodeWidth::Policy.new(ambiguous: 2)
   legacy = UnicodeWidth::Policy.new(graphemes: false)
   raw    = UnicodeWidth::Policy.new(escapes: false)

   UnicodeWidth.of("±", cjk)                             # => 2
   UnicodeWidth.of("\u{1F469}\u{200D}\u{1F4BB}", legacy) # => 4
   UnicodeWidth.of("\u{263A}\u{FE0F}", legacy)           # => 1
   UnicodeWidth.of("\e[1mbold\e[0m", raw)                # => 10

``Policy.new`` raises ``ArgumentError`` unless ``ambiguous`` is 1 or 2.

Columns
=======

These measure as ``of`` does, so a tab takes no cells; ``column`` and
``expand_tabs`` count tab stops. Run ``expand_tabs`` first on text with tabs
that ``truncate`` or ``pad`` should measure.

.. list-table::
   :header-rows: 1
   :widths: 40 60

   * - Method
     - Returns
   * - ``fit(text, cells)``
     - ``{bytes, width}`` of the longest start of ``text`` that takes at most
       ``cells``
   * - ``truncate(text, cells, tail = "…")``
     - ``text`` cut to at most ``cells``, ending in ``tail``
   * - ``pad(text, cells, align = :left)``
     - ``text`` padded with spaces to ``cells``: ``:left``, ``:right`` or
       ``:center``
   * - ``offset_at(text, column)``
     - the byte offset of the cluster that covers ``column`` (from 0)
   * - ``column(text, from = 0, tab = 8)``
     - the column the cursor reaches after one line of ``text``, from ``from``
   * - ``expand_tabs(text, tab = 8, from = 0)``
     - ``text`` with each tab replaced by spaces to the next tab stop

.. code-block:: crystal

   UnicodeWidth.fit("漢字abc", 3)               # => {3, 2}
   UnicodeWidth.truncate("hello world", 8)    # => "hello w…"
   UnicodeWidth.truncate("漢字漢字", 6)          # => "漢字…"
   UnicodeWidth.pad("漢", 4, :right)           # => "  漢"
   UnicodeWidth.pad("ab", 5, :center)          # => " ab  "
   UnicodeWidth.offset_at("a漢b", 2)           # => 1
   UnicodeWidth.column("a\tb")                 # => 9
   UnicodeWidth.column("\tx", from: 3, tab: 4) # => 5
   UnicodeWidth.column("abc\rd")             # => 1
   UnicodeWidth.expand_tabs("a\tb", tab: 4)  # => "a   b"

Rules
-----

- ``fit``, ``offset_at`` and ``column`` take ``String`` or ``Bytes``.
  ``truncate``, ``pad`` and ``expand_tabs`` take ``String``, with ``IO``
  overloads that write the result: ``truncate(io, text, cells, tail)``,
  ``pad(io, text, cells, align)``, ``expand_tabs(io, text, tab, from)``.
- A wide cluster that does not fit is dropped whole; the result may be a cell
  short.
- ``fit`` includes zero-width clusters before the first cluster that does not
  fit.
- ``truncate``, ``pad`` and ``expand_tabs`` return ``text`` itself when there
  is nothing to change.
- ``truncate`` keeps every escape sequence after the cut, after the tail, so
  styles and hyperlinks still close; with many sequences after the cut the
  result stays long. It omits a tail that does not fit by itself and treats a
  negative ``cells`` as 0.
- ``pad`` always reaches ``cells``: spaces go before an escape sequence that
  ``text`` leaves open, and one more is added where a space joins the text
  (a leading prepended mark such as U+0600).
- ``offset_at`` skips zero-width clusters; past the last cell it returns the
  size of ``text``. It raises ``ArgumentError`` when ``column`` < 0.
- ``column`` moves the cursor to column 0 on a carriage return and back one
  column on a backspace. Other controls leave it in place: one line only.
- ``column`` and ``expand_tabs`` raise ``ArgumentError`` when ``tab`` < 1.

.. code-block:: crystal

   link = "\e]8;;https://example.org\e\\docs here\e]8;;\e\\"
   UnicodeWidth.truncate(link, 5) # => "\e]8;;https://example.org\e\\docs…\e]8;;\e\\"

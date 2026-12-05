Placing code points
===================

For terminal emulators that draw code points as they arrive and parse escape
sequences themselves. ``UnicodeWidth::Placer`` reports what each code point
does to the cells, by the same rules as ``of`` and ``each_cluster``. ``put``
returns a ``Placer::Step``; ``width`` is then the open cluster's width:

.. list-table::
   :header-rows: 1
   :widths: 12 88

   * - Step
     - What the code point did
   * - ``Start``
     - Opened a cluster of ``width`` cells. With a ``width`` of 0 it has no
       cell: drop it
   * - ``Join``
     - Joined the open cluster; ``width`` may have changed (VS16, VS15,
       SARA AM). If 0, drop it
   * - ``Skip``
     - Discarded: an invalid code point while a cluster is open

.. code-block:: crystal

   placer = UnicodeWidth::Placer.new
   placer.put('\u{2764}') # => Start, placer.width == 1: a cell of one column
   placer.put(0xFE0F)     # => Join, placer.width == 2: widen that cell
   placer.reset           # the cursor moved: nothing joins that cell any more
   placer.put(0x301)      # => Start, placer.width == 0: no cell to join, drop it

Call ``reset`` whenever its cell stops being the one before the cursor.
``policy=`` switches policies (for mode 2027) from the next code point on.

Fast path
---------

- ``UnicodeWidth.props(codepoint)`` returns a code point's ``Props``;
  ``Policy#cells(props)`` its cells.
- ``put(codepoint, props)`` places a code point with known ``Props``.
- While ``Placer#plain?``, a code point with ``Props#plain?`` (and not
  ``Props#invalid?``) starts its own cell; ``Placer#plain!(codepoint, width)``
  records it without a full step.

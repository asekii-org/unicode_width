How cells are counted
=====================

Code points
-----------

Width of one code point, by kitty's rules, highest priority first:

.. list-table::
   :header-rows: 1
   :widths: 10 90

   * - Width
     - Code points
   * - 2
     - Regional indicators; East Asian Wide and Fullwidth (and the CJK
       ideograph planes); wide emoji from ``emoji-sequences.txt``
   * - 0
     - Marks (``M*``), format characters (``Cf``),
       ``Other_Default_Ignorable_Code_Point`` (U+3099, a wide mark, stays 2)
   * - 1 or 2
     - East Asian Ambiguous, by ``Policy#ambiguous``
   * - 1
     - Everything else, including unassigned and private use code points

C0 controls take 0 cells and form their own cluster. DEL, C1 controls,
surrogates and noncharacters are discarded: no cells, they join the preceding
cluster and leave segmentation untouched.

Clusters
--------

- A code point that does not start a grapheme cluster (UAX #29) joins the
  current cell; so does a zero-width code point that does.
- A zero-width code point with no cell to join (text start, or after a
  control) takes no cells. Text is measured as if it started a line.
- U+FE0F (VS16) after an emoji presentation base widens a 1-cell cell to 2;
  U+FE0E (VS15) after one narrows a 2-cell cell to 1.
- A spacing mark with its own width (Thai and Lao SARA AM) widens a 1-cell
  cell to 2.
- Escape sequences take no cells and leave the current cell open.

Differences from kitty's ``wcswidth``
-------------------------------------

- It lets a cluster starting with a zero-width code point absorb what follows,
  where kitty's drawing code and this shard start a new cell (e.g.
  ``"\u{0600}a"``).
- It predates Unicode 18's revised rule GB9c.

See `kitty's algorithm
<https://sw.kovidgoyal.net/kitty/text-sizing-protocol/#the-algorithm-for-splitting-text-into-cells>`_.

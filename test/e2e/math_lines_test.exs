defmodule Expresso.E2E.MathLinesTest do
  use Expresso.E2E, async: false

  # The slide opens at step 0 with no line. The first line shows at step 1, and
  # each later line at its own step. The
  # browser tests run in Node, so Temml can make the MathML of the lines.
  defmodule LinesDeck do
    use Expresso

    slide "proof" do
      math do
        reveal true
        line tex: "a + a"
        line "=", tex: "2a", why: "add"
        line "=", tex: "a \\cdot 2", why: "turn"
      end
    end
  end

  # Each slide shows a formula in LaTeX for each relation, and then the lines
  # with these relations.
  defmodule RelationDeck do
    use Expresso

    @relations ["=", ~S"\to_\beta", ~S"\le", ~S"\Rightarrow", ~S"\iff", ":="]

    slide "lines" do
      for relation <- @relations do
        math tex: "a #{relation} b"
      end

      math do
        line tex: "a"

        for relation <- @relations do
          line relation, tex: "b"
        end
      end
    end

    # A relation with its own space, a text and a relation in a part.
    slide "other relations" do
      math tex: ~S"a =\; b"
      math tex: ~S"a \mathrel{\text{is}} b"
      math tex: "a = b"

      math do
        line tex: "a"
        line ~S"=\;", tex: "b"
        line ~S"\text{is}", tex: "b"
        line ~S"\part{eq}{=}", tex: "b", why: "a reason"
      end
    end

    slide "rewrites" do
      math tex: ~S"a \to_\beta b"
      math tex: "a = b"

      math do
        reveal true
        line tex: ~S"(\lambda x.\,x)\,b"
        reduce :leftmost
        rewrite replace: "b", by_tex: "c"
      end
    end
  end

  defmodule CopyDeck do
    use Expresso

    slide "copy" do
      math do
        line tex: "a"
        line "=", tex: "b + c"

        part "line2" do
          on 2, copy_to: ["line1"]
        end
      end
    end
  end

  # The space between the relation and the term, in thousandths of the size of
  # the font: of each formula in LaTeX, and of each row with a relation. The
  # value `lefts` holds the left edge of the term of each row.
  @spaces """
  (() => {
    const slide = Array.from(document.querySelectorAll('.screen section'))
      .find((section) => section.getClientRects().length > 0);
    const symbols = (root) => {
      const walk = document.createTreeWalker(root, NodeFilter.SHOW_TEXT);
      const boxes = [];
      while (walk.nextNode()) {
        const range = document.createRange();
        range.selectNodeContents(walk.currentNode);
        boxes.push(range.getBoundingClientRect());
      }
      return boxes;
    };
    const space = (node, relation, term) => {
      const size = Number.parseFloat(getComputedStyle(node).fontSize);
      const right = Math.max(...relation.map((box) => box.right));
      return Math.round((term.left - right) / size * 1000);
    };
    const latex = Array.from(slide.querySelectorAll('.math math'))
      .filter((node) => !node.matches('.math-copy') && node.querySelector('mtable') === null)
      .map((node) => {
        const boxes = symbols(node);
        return space(node, boxes.slice(1, -1), boxes.at(-1));
      });
    const cells = Array.from(slide.querySelectorAll('mtr'))
      .map((row) => [row, ...Array.from(row.children).map(symbols)]);
    return {
      latex,
      lines: cells.slice(1).map(([row, relation, term]) => space(row, relation, term[0])),
      lefts: cells.map(([, , term]) => Math.round(term[0].left * 10) / 10),
    };
  })()
  """

  defp opacities do
    """
    ['line1', 'line2', 'line3'].map((name) =>
      getComputedStyle(document.querySelector(`.screen .math [data-line="${name}"]`)).opacity
    ).join(' ')
    """
  end

  # The opacity of each line on each page of the handout view, a page for each
  # step, also step 0.
  defp handout do
    """
    Array.from(document.querySelectorAll('.handout-page')).map((page) =>
      ['line1', 'line2', 'line3'].map((name) =>
        getComputedStyle(page.querySelector(`.math [data-line="${name}"]`)).opacity
      ).join(' ')
    ).join(' / ')
    """
  end

  test "the handout view gives each step of the lines a page, and the last page shows each line",
       %{page: page, tmp_dir: tmp_dir} do
    page = open(page, render(LinesDeck, tmp_dir))
    wait_for(page, "(#{handout()}) === '0 0 0 / 1 0 0 / 1 1 0 / 1 1 1'")
  end

  test "reveal shows each line of a derivation at its own step", %{page: page, tmp_dir: tmp_dir} do
    page = open(page, render(LinesDeck, tmp_dir))
    wait_for(page, "(#{opacities()}) === '0 0 0'")

    press(page, "ArrowRight")
    wait_for(page, "(#{opacities()}) === '1 0 0'")

    press(page, "ArrowRight")
    wait_for(page, "(#{opacities()}) === '1 1 0'")

    press(page, "ArrowRight")
    wait_for(page, "(#{opacities()}) === '1 1 1'")
  end

  for {number, name} <- [
        {1, "a line"},
        {2, "a relation with a space, a text or a part"},
        {3, "a rewrite and a reduce"}
      ] do
    test "the relation has the space of LaTeX before the term: #{name}", %{
      page: page,
      tmp_dir: tmp_dir
    } do
      page = open(page, render(RelationDeck, tmp_dir) <> "#" <> unquote("#{number}"))
      wait_for(page, "document.fonts.status === 'loaded'")
      %{"latex" => latex, "lines" => lines, "lefts" => lefts} = js(page, @spaces)

      assert Enum.min(latex) > 270
      assert length(lines) == length(latex)

      for {line, formula} <- Enum.zip(lines, latex) do
        assert_in_delta line,
                        formula,
                        5,
                        "the spaces are #{inspect(lines)}, not #{inspect(latex)}"
      end

      # The terms align, also the term of the first line, which has no relation.
      assert [_left] = Enum.uniq(lefts)
    end
  end

  test "a copy of a line keeps the size of its symbols", %{page: page, tmp_dir: tmp_dir} do
    page = open(page, render(CopyDeck, tmp_dir))
    press(page, "ArrowRight")
    wait_for(page, "document.querySelector('.screen math.math-copy[data-placed]') !== null")

    assert js(page, """
           getComputedStyle(document.querySelector('.screen math.math-copy')).fontSize ===
             getComputedStyle(document.querySelector('.screen .math math:not(.math-copy)')).fontSize
           """)
  end
end

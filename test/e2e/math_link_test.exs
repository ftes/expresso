defmodule Expresso.E2E.MathLinkTest do
  use Expresso.E2E, async: true

  # The second line shows at step 2, and a copy of g moves from the first line
  # into each linked sub-term of the second line.
  defmodule Deck do
    use Expresso

    slide "link" do
      math do
        reveal true
        line tex: ~S"(\lambda f.\,f\,(f\,x))\,\part{arg}{g}"
        line ~S"\to_\beta", tex: ~S"\from{arg}{g}\,(\from{arg}{g}\,x)", why: "f := g"
      end
    end
  end

  # With steps: 2, the copies move at step 2, and the rest of the second line
  # shows at step 3.
  defmodule TwoStepDeck do
    use Expresso

    slide "two steps" do
      math do
        reveal true
        line tex: ~S"(\lambda f.\,f\,x)\,\part{arg}{g}"
        line ~S"\to_\beta", tex: ~S"\from{arg}{g}\,x", why: "f := g", steps: 2
      end
    end
  end

  defp center(page, selector) do
    js(page, """
    (() => {
      const b = document.querySelector('.screen .math #{selector}').getBoundingClientRect();
      return [b.left + b.width / 2, b.top + b.height / 2];
    })()
    """)
  end

  defp gap([x1, y1], [x2, y2]), do: :math.sqrt(:math.pow(x1 - x2, 2) + :math.pow(y1 - y2, 2))

  test "a copy moves from the source in an earlier line to each linked sub-term", %{
    page: page,
    tmp_dir: tmp_dir
  } do
    page = open(page, render(Deck, tmp_dir))
    first = ~s(math.math-copy[data-part="arg@link-1"])
    wait_for(page, "document.querySelector('.screen .math #{first}').hasAttribute('data-placed')")

    # The slide opens at step 0, and step 1 shows the first line.
    press(page, "j")
    wait_for(page, "document.querySelector('.screen .slide').dataset.step === '1'")

    source = center(page, ~s([data-part="arg"]))
    assert gap(center(page, first), source) < 1

    # The script hides each linked sub-term under its copy.
    assert js(page, "document.querySelectorAll('.screen .math [data-covered]').length") == 2

    press(page, "j")
    wait_for(page, "document.querySelector('.screen .slide').dataset.step === '2'")

    assert gap(center(page, first), center(page, ".link-1")) < 1

    assert gap(center(page, ~s(math.math-copy[data-part="arg@link-2"])), center(page, ".link-2")) <
             1

    assert gap(center(page, ~s([data-part="arg"])), source) < 1
  end

  test "with steps: 2, the copy moves first, and the rest of the line shows at the next step",
       %{page: page, tmp_dir: tmp_dir} do
    page = open(page, render(TwoStepDeck, tmp_dir, "two"))
    copy = ~s(math.math-copy[data-part="arg@link-1"])

    line =
      "getComputedStyle(document.querySelector('.screen .math [data-line=\"line2\"]')).opacity"

    wait_for(page, "document.querySelector('.screen .math #{copy}').hasAttribute('data-placed')")

    press(page, "j")
    wait_for(page, "document.querySelector('.screen .slide').dataset.step === '1'")

    press(page, "j")
    wait_for(page, "document.querySelector('.screen .slide').dataset.step === '2'")
    assert gap(center(page, copy), center(page, ".link-1")) < 1
    assert js(page, line) == "0"

    press(page, "j")
    wait_for(page, "#{line} === '1'")
    assert gap(center(page, copy), center(page, ".link-1")) < 1
  end
end

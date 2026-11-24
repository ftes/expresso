defmodule Expresso.E2E.MathCopyTest do
  use Expresso.E2E, async: true

  # At step 2, a copy of g goes to each hole, and a copy of the exponent n
  # goes to the m at the end. The formula keeps its layout.
  defmodule Deck do
    use Expresso

    slide "copies" do
      math ~S(<math display="block"><mrow><msup><mi>x</mi><mi data-part="exp">n</mi></msup><mo>+</mo><mi data-part="arg">g</mi><mo>+</mo><mi class="hole1">f</mi><mo>+</mo><mi class="hole2">f</mi><mo>+</mo><mi data-part="end">m</mi></mrow></math>) do
        part "arg" do
          on 2, copy_to: ["hole1", "hole2"]
        end

        part "exp" do
          copy "end", at: [from: 2]
        end
      end
    end
  end

  # A copy of a copy: g goes to the first hole at step 2, and a copy of that
  # copy goes from the first hole to the second hole at step 3.
  defmodule ChainDeck do
    use Expresso

    slide "chain" do
      math ~S(<math display="block"><mrow><mi data-part="arg">g</mi><mo>+</mo><mi class="hole1">f</mi><mo>+</mo><mi class="hole2">f</mi></mrow></math>) do
        part "arg" do
          copy "hole1", at: [from: 2]
        end

        part "arg@hole1" do
          copy "hole2", at: [from: 3]
        end
      end
    end
  end

  defp box(page, selector) do
    js(page, """
    (() => {
      const b = document.querySelector('.screen .math #{selector}').getBoundingClientRect();
      return {x: b.left + b.width / 2, y: b.top + b.height / 2, w: b.width};
    })()
    """)
  end

  defp gap(a, b),
    do: Float.round(:math.sqrt(:math.pow(a["x"] - b["x"], 2) + :math.pow(a["y"] - b["y"], 2)), 2)

  @copy ~s(math.math-copy[data-part="arg@hole1"])

  test "a copy of a part of a formula starts on its source and goes to its target", %{
    page: page,
    tmp_dir: tmp_dir
  } do
    page = open(page, render(Deck, tmp_dir))
    wait_for(page, "document.querySelector('.screen .math #{@copy}').hasAttribute('data-placed')")

    # Before its step, the copy is on its source, with the width of the
    # source, and it does not show.
    assert gap(box(page, @copy), box(page, ~s([data-part="arg"]))) < 1

    assert js(page, "getComputedStyle(document.querySelector('.screen .math #{@copy}')).opacity") ==
             "0"

    exponent = box(page, ~s([data-part="exp"]))
    copy = box(page, ~s(math.math-copy[data-part="exp@end"]))
    assert gap(copy, exponent) < 1
    # The font size changes in steps, so the width of the copy can differ
    # from the width of its source by one pixel.
    assert abs(copy["w"] - exponent["w"]) <= 1.5

    arg = box(page, ~s([data-part="arg"]))

    press(page, "j")
    wait_for(page, "document.querySelector('.screen .slide').dataset.step === '2'")
    assert gap(box(page, @copy), box(page, ".hole1")) < 1
    assert gap(box(page, ~s(math.math-copy[data-part="arg@hole2"])), box(page, ".hole2")) < 1

    assert gap(
             box(page, ~s(math.math-copy[data-part="exp@end"])),
             box(page, ~s([data-part="end"]))
           ) < 1

    assert box(page, ~s([data-part="arg"])) == arg
    assert js(page, "document.querySelectorAll('.math-measure').length") == 0
  end

  test "a copy of a copy of a part of a formula waits at the first hole, then moves", %{
    page: page,
    tmp_dir: tmp_dir
  } do
    page = open(page, render(ChainDeck, tmp_dir, "chain"))
    second = ~s(math.math-copy[data-part="arg@hole1@hole2"])

    wait_for(
      page,
      "document.querySelector('.screen .math #{second}').hasAttribute('data-placed')"
    )

    assert js(page, "document.querySelector('.screen .math #{second} mi').textContent") == "g"

    press(page, "j")
    wait_for(page, "document.querySelector('.screen .slide').dataset.step === '2'")
    assert gap(box(page, second), box(page, ".hole1")) < 1

    press(page, "j")
    wait_for(page, "document.querySelector('.screen .slide').dataset.step === '3'")
    assert gap(box(page, second), box(page, ".hole2")) < 1
    assert gap(box(page, ~s(math.math-copy[data-part="arg@hole1"])), box(page, ".hole1")) < 1
  end

  # The handout is hidden in the present view, and paper changes the root font.
  # Each copy of the handout still has its place, so a printed page shows the
  # copy on its target.
  test "a printed page shows each copy of a part of a formula on its target", %{
    page: page,
    tmp_dir: tmp_dir
  } do
    page = open(page, render(Deck, tmp_dir))
    emulate(page, "print")

    page_gap = fn selector ->
      js(page, """
      (() => {
        const sheet = Array.from(document.querySelectorAll('.handout-page')).at(-1);
        const center = (element) => {
          const b = element.getBoundingClientRect();
          return [b.left + b.width / 2, b.top + b.height / 2];
        };
        const a = center(sheet.querySelector('math.math-copy[data-part="arg@hole1"]'));
        const b = center(sheet.querySelector(#{JSON.encode!(selector)}));
        return Math.hypot(a[0] - b[0], a[1] - b[1]);
      })()
      """)
    end

    assert js(page, """
           Array.from(document.querySelectorAll('.handout math.math-copy'))
             .every((copy) => copy.hasAttribute('data-placed'))
           """)

    assert page_gap.(".hole1") < 1
    emulate(page, "screen")
  end
end

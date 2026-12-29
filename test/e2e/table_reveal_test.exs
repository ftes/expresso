defmodule Expresso.E2E.TableRevealTest do
  use Expresso.E2E, async: true

  # Issue #770. A table with a header and `reveal true`, so the header shows
  # at step 0 and each of the two rows shows at its own step.
  defmodule Deck do
    use Expresso

    slide "keys" do
      table do
        header true
        reveal true

        row ["Key", "Action"]
        row ["j", "The next step"]
        row ["k", "The step before"]
      end
    end
  end

  # The alpha of the color of the line under each cell, for each row of the
  # table. The browser writes a mixed color as `color(srgb r g b / alpha)`.
  @alphas """
  [...document.querySelectorAll("#slide-1 .table tr")].map((row) =>
    [...row.children].map((cell) => {
      const color = getComputedStyle(cell).borderBottomColor;
      const alpha = color.match(/\\/ ([0-9.]+)\\)$|^rgba\\(.*, ([0-9.]+)\\)$/);
      return alpha ? Number(alpha[1] ?? alpha[2]) : 1;
    }))
  """

  test "a row that is not shown yet has no line, and the line shows with the row",
       %{page: page, tmp_dir: tmp_dir} do
    page = open(page, render(Deck, tmp_dir))
    assert position(page) == "1.0"
    assert js(page, @alphas) == [[1, 1], [0, 0], [0, 0]]

    press(page, "j")
    assert position(page) == "1.1"
    wait_for(page, "#{@alphas}[1].every((alpha) => alpha === 1)")
    assert js(page, @alphas) == [[1, 1], [1, 1], [0, 0]]
  end
end

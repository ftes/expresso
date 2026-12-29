defmodule Expresso.E2E.HighlightRowTest do
  use Expresso.E2E, async: false

  # Issue #834. The bar of the state `highlight` was a pseudo-element of the
  # `tr`, and the browser put it into an anonymous cell. That cell took the
  # first column. Each row with an `on` entity has the pseudo-element, so a row
  # of a table with `dim true` moved too. The bar is now on the first cell.
  defmodule Deck do
    use Expresso

    slide "rows" do
      table do
        row ["One", "Two"]

        row ["Three", "Four"] do
          on 2, state: :highlight
        end

        row ["Five<br>and six", "Seven"] do
          at from: 2
          on 3, state: :highlight
        end
      end
    end

    slide "headers" do
      table do
        caption "The keys"
        header true
        row_header true
        reveal true

        row ["Key", "Action"] do
          on 1, state: :highlight
        end

        row ["j", "The next step"]

        row ["", "The step before"] do
          on 2, state: :highlight
        end
      end
    end

    slide "other states" do
      table do
        reveal true
        dim true

        row ["One", "Two"]

        row ["Three", "Four"] do
          on 2, state: :alert
        end

        row ["Five", "Six"]
      end
    end
  end

  # The left edge and the width of each cell, for each row of the table in a
  # part of the page. The numbers are in tenths of a pixel.
  defp cells(page, scope) do
    js(page, """
    [...document.querySelectorAll(#{JSON.encode!(scope <> " .table tr")})].map((row) =>
      [...row.children].map((cell) => {
        const box = cell.getBoundingClientRect();
        return [box.x, box.width].map((value) => Math.round(value * 10));
      }))
    """)
  end

  # The bar of each row of the table in a part of the page, or `nil` for a row
  # with no bar. The place is the distance from the row, in pixels.
  defp bars(page, scope) do
    js(page, """
    [...document.querySelectorAll(#{JSON.encode!(scope <> " .table tr")})].map((row) => {
      const cell = row.firstElementChild;
      const bar = getComputedStyle(cell, "::before");
      if (bar.content === "none") return null;
      const box = cell.getBoundingClientRect();
      const top = box.top + cell.clientTop + parseFloat(bar.top);
      const own = row.getBoundingClientRect();
      return {
        shows: bar.opacity === "1" && bar.visibility === "visible",
        left: box.left + parseFloat(bar.left) - own.left,
        top: top - own.top,
        bottom: top + parseFloat(bar.height) - own.bottom,
        width: parseFloat(bar.width),
        cell: getComputedStyle(cell).position
      };
    })
    """)
  end

  # Tell for each row whether its bar shows.
  defp shown(page, scope), do: for(bar <- bars(page, scope), do: bar != nil and bar["shows"])

  defp assert_same_columns(page, scope) do
    assert [first | rows] = cells(page, scope)
    assert [[_x, width], [_, _]] = first
    assert width > 0
    for row <- rows, do: assert(row == first)
  end

  test "the cells of a row with an on entity are in the columns of the table at each step",
       %{page: page, tmp_dir: tmp_dir} do
    page = open(page, render(Deck, tmp_dir))

    assert position(page) == "1.1"
    assert_same_columns(page, "#slide-1")

    for position <- ["1.2", "1.3", "2.0", "2.1", "2.2", "3.0", "3.1", "3.2", "3.3"] do
      page |> press("j") |> wait_for_position(position)
      assert_same_columns(page, "#slide-" <> String.first(position))
    end

    press(page, "p")

    # The handout view shows no page for step 0.
    for {slide, steps} <- [{1, 1..3}, {2, 1..2}, {3, 1..3}], step <- steps do
      assert_same_columns(page, handout(slide, step))
    end
  end

  test "the bar is at the left of the row and has the height of the row",
       %{page: page, tmp_dir: tmp_dir} do
    page = open(page, render(Deck, tmp_dir))
    page |> press("j") |> wait_for_position("1.2")
    assert_places(page, "#slide-1", 1)

    page |> press("j") |> wait_for_position("1.3")
    assert_places(page, "#slide-1", 2)

    press(page, "p")
    assert_places(page, handout(1, 2), 1)
    assert_places(page, handout(1, 3), 2)
  end

  test "only a row that shows has a bar, and only at a step of its state",
       %{page: page, tmp_dir: tmp_dir} do
    page = open(page, render(Deck, tmp_dir))
    assert shown(page, "#slide-1") == [false, false, false]

    steps = [
      {"1.2", [false, true, false]},
      {"1.3", [false, false, true]},
      {"2.0", [false, false, false]},
      {"2.1", [true, false, false]},
      {"2.2", [false, false, true]}
    ]

    for {position, bars} <- steps do
      page |> press("j") |> wait_for_position(position)
      assert shown(page, "#slide-" <> String.first(position)) == bars, position
    end

    press(page, "p")

    for {position, bars} <- steps, position != "2.0" do
      [slide, step] = String.split(position, ".")
      assert shown(page, handout(slide, step)) == bars, "page " <> position
    end
  end

  defp handout(slide, step), do: ~s(.handout-page[data-slide="#{slide}"][data-step="#{step}"])

  # The bar has the place and the width of the bar of a line of code: 0.4rem
  # at the left of the row, and 0.15rem wide. 1rem is 48px in this window.
  # One half of the line of a row is 0.5px, so a tolerance of 1px is enough.
  # WebKit does not make a `tr` a containing block, so the cell is one.
  defp assert_places(page, scope, row) do
    bar = page |> bars(scope) |> Enum.at(row)

    assert bar["shows"]
    assert bar["cell"] == "relative"
    assert_in_delta bar["left"], -19.2, 0.1
    assert_in_delta bar["width"], 7.2, 0.1
    assert_in_delta bar["top"], 0, 1
    assert_in_delta bar["bottom"], 0, 1
  end
end

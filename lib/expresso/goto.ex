defmodule Expresso.Goto do
  @moduledoc """
  Defines a link from an element to a slide and a step of the deck

  The `goto` option of a text area, an image or an item takes a keyword list,
  such as `goto: [slide: 5]` or `goto: [slide: 5, step: 2]`. The slide is a
  number or the name of a slide, such as `goto: [slide: "summary"]`. Without
  a step, the link goes to the first step of the slide, which is step 0 for a
  slide with a step 0. A `step` is 1 or more. The render function of the element then puts its content
  into a link:

  ```html
  <a class="goto" href="#5.2" data-link="0">
  ```

  A link with no step has the address `#5`.

  `data-link` holds the number of the link in the deck. `json/1` returns the
  commands of each link, and the renderer writes them one time into the
  element `expresso-links`. A click on the link in the present view runs the
  commands of the link with the program of the presenter. The presenter thus
  goes to the slide and the step of the link. The link is an HTML link, so the
  keyboard and a screen reader can use it. In the handout view and in the
  speaker view, the script does not run the commands.

  The link holds no commands itself. Thus raw HTML in a text area can refer to
  the commands of a link in the deck, but it cannot give new commands. The
  compiler makes each command, and `Expresso.Presenter.Schema` defines the
  form of the list.

  A name must belong to one slide of the deck. A link by name stays correct
  when a slide is put in front of its target, and a link by number does not.

  A link can only go to a slide and a step of the deck. Thus the handout view
  and the print show each state that a link can go to. `Expresso.GotoVerifier`
  refuses a slide or a step that the deck does not have, and a name that no
  slide or more than one slide has. A deck from the imperative API can put a
  struct into the `goto` field of the element, and `resolve/1` raises for such
  a slide or step.
  """

  alias Expresso.{Deck, Steps}
  alias Expresso.Element.Tree
  alias Expresso.Overlay.Render
  alias Expresso.Presenter.Program

  @typedoc """
  A link

  `index` holds the number of the link in the deck, from 0, and `commands`
  holds its commands. `resolve/1` writes the two fields, and they are `nil`
  before. `resolve/1` also replaces a name in `slide` with the number of the
  slide.
  """
  @type t :: %__MODULE__{
          slide: pos_integer() | String.t(),
          step: pos_integer() | nil,
          index: non_neg_integer() | nil,
          commands: [Expresso.Presenter.Definition.command()] | nil
        }

  @enforce_keys [:slide]
  defstruct [:slide, :index, :commands, :step]

  @doc """
  Make a link from the value of the `goto` option

      iex> Expresso.Goto.new(slide: 5, step: 2)
      {:ok, %Expresso.Goto{slide: 5, step: 2}}

      iex> Expresso.Goto.new(slide: "summary")
      {:ok, %Expresso.Goto{slide: "summary", step: nil}}

      iex> Expresso.Goto.new(slide: 0)
      {:error, "goto takes [slide: n] or [slide: n, step: n], with positive integers or the name of a slide"}
  """
  @spec new(term()) :: {:ok, t()} | {:error, String.t()}
  def new(value) do
    with true <- Keyword.keyword?(value),
         [] <- Keyword.keys(value) -- [:slide, :step],
         slide when (is_integer(slide) and slide >= 1) or (is_binary(slide) and slide != "") <-
           value[:slide],
         step when is_nil(step) or (is_integer(step) and step >= 1) <- value[:step] do
      {:ok, %__MODULE__{slide: slide, step: step}}
    else
      _invalid ->
        {:error,
         "goto takes [slide: n] or [slide: n, step: n], with positive integers or the name of a slide"}
    end
  end

  @doc """
  Return the fragment of the address of a link, such as `#5.2`, or `#5` with no step

  A fragment with no step goes to the first step of the slide.

  The browser follows this address when the program does not use the click,
  such as in the handout view.
  """
  @spec href(t()) :: String.t()
  def href(%__MODULE__{slide: slide, step: nil}), do: "##{slide}"
  def href(%__MODULE__{slide: slide, step: step}), do: "##{slide}.#{step}"

  @doc """
  Make sure that a slide and a step of a link are in the deck

  `slides` holds the name and the maximum step number of each slide, in slide
  order. The function returns the number of the slide of the link.
  """
  @spec check(t(), [{String.t() | nil, pos_integer()}]) ::
          {:ok, pos_integer()} | {:error, String.t()}
  def check(%__MODULE__{slide: slide, step: step}, slides) do
    with {:ok, number} <- number(slide, slides) do
      case Enum.at(slides, number - 1) do
        nil ->
          {:error, "goto names the slide #{slide}, and the deck has #{length(slides)} slides"}

        {_name, max} when is_integer(step) and step > max ->
          {:error,
           "goto names the step #{step} of the slide #{inspect_slide(slide)}, and it has #{max} steps"}

        _slide ->
          {:ok, number}
      end
    end
  end

  defp number(slide, _slides) when is_integer(slide), do: {:ok, slide}

  defp number(name, slides) do
    numbers =
      for {{^name, _max}, index} <- Enum.with_index(slides, 1), do: index

    case numbers do
      [number] ->
        {:ok, number}

      [] ->
        {:error, "goto names the slide #{inspect(name)}, and no slide has that name"}

      numbers ->
        {:error,
         "goto names the slide #{inspect(name)}, and #{length(numbers)} slides have that name: " <>
           "the slides #{Enum.join(numbers, ", ")}"}
    end
  end

  defp inspect_slide(slide) when is_integer(slide), do: slide
  defp inspect_slide(name), do: inspect(name)

  @doc """
  Give each link of a deck its number and its commands

  The number is the position of the link in the deck, in document order, from
  0. The commands go to the index of the step in the list of the steps.
  `Expresso.Renderer` calls this function before it renders the deck. The
  function raises an `ArgumentError` for a link to a slide or a step that the
  deck does not have.
  """
  @spec resolve(Deck.t()) :: Deck.t()
  def resolve(%Deck{slides: slides} = deck) do
    places = deck |> Steps.slides() |> Enum.map(&{&1.first, &1.first_step})
    link = &commands(&1, &2, places, targets(slides))

    {deck, _count} = Tree.map_reduce_deck(deck, 0, &resolve_one(&1, &2, link))
    deck
  end

  @doc """
  Write the commands of the links of a deck as JSON, or return `nil`

  The value is a list with the commands of each link, in the order of their
  numbers, such as `[[["goto",7]]]`. `resolve/1` must give the numbers first.
  The renderer writes the value into the element `expresso-links`, so the
  function escapes each `<`. A deck with no link gets `nil`, and the document
  then holds no such element.
  """
  @spec json(Deck.t()) :: String.t() | nil
  def json(%Deck{slides: slides}) do
    links =
      for slide <- slides,
          %{goto: %__MODULE__{index: index, commands: commands}} <-
            Tree.descendants(slide.elements),
          do: {index, commands}

    case links do
      [] ->
        nil

      links ->
        links
        |> Enum.sort()
        |> Enum.map(fn {_index, commands} -> Program.commands_value(commands) end)
        |> Expresso.Json.for_script()
    end
  end

  @doc """
  Return the name and the maximum step number of each slide, in slide order

  `check/2` takes this list.
  """
  @spec targets([Expresso.Slide.t()]) :: [{String.t() | nil, pos_integer()}]
  def targets(slides), do: Enum.map(slides, &{&1.name, Render.max_step(&1)})

  defp commands(goto, number_of_link, places, slides) do
    case check(goto, slides) do
      {:ok, number} ->
        {first, first_step} = Enum.at(places, number - 1)
        index = index(first, first_step, goto.step)

        %__MODULE__{
          goto
          | slide: number,
            index: number_of_link,
            commands: Program.link(index)
        }

      {:error, message} ->
        raise ArgumentError, message
    end
  end

  # With no step, the index of the first entry of the slide.
  defp index(first, _first_step, nil), do: first
  defp index(first, first_step, step), do: first + step - first_step

  # An element with the number and the commands of its link, and the number
  # of the next link.
  defp resolve_one(%{goto: goto} = element, count, link) when goto != nil,
    do: {%{element | goto: link.(goto, count)}, count + 1}

  defp resolve_one(element, count, _link), do: {element, count}
end

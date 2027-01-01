defmodule Expresso.Presenter.Default do
  @moduledoc """
  Writes the definition of the presenter in the presenter DSL

  Each document holds the program that `Expresso.Presenter.Program` makes from
  this definition. The modes are in the order that the interpreter examines
  them: the list of keys, the black screen, the overview, the menu, then the
  views. The bindings of a mode are in the order of the rows in its list of
  keys. The projections tell how the script writes a state to the document.
  `Expresso.Presenter.Definition` tells what each part of a mode does, and
  `Expresso.Presenter.Projection` tells what each projection does.
  """

  use Expresso.Presenter.Dsl

  @digits ~w(0 1 2 3 4 5 6 7 8 9)
  @help "The search of the keys and commands. Esc closes it."

  # The groups of the rows in the list of keys of the present view and of the
  # speaker view.
  @move "Move through the talk"
  @find "Find a slide"
  @screen "Change the screen"
  @views "Views and windows"
  @pointer "Mouse and touch"

  # The laser pointer. While it is on, the script moves the dot for each
  # movement of the mouse or of a finger, and a click or a swipe does not
  # change the step. `docs/laser-pointer.md` gives the design.
  @laser "Laser pointer on or off, in the two windows. A red dot goes with the mouse or with " <>
           "your finger until the next step, and a click does not change the step."

  # The drawing. While the field `draw` is true, the script draws a line for
  # each drag of the mouse or of a finger, and a click or a swipe does not
  # change the step. The laser pointer, the drawing and the zoom each use the
  # click, so each key turns the other two off. `docs/drawing.md` gives the
  # design.
  @draw "Drawing on or off, in the two windows. A drag of the mouse or of your finger draws " <>
          "a line on the slide, and a click does not change the step."
  @highlighter "Highlighter or pen for the next line of the drawing"
  @clear "Remove the drawing of the slide, in the two windows"

  # The zoom. While the field `zoom` is true, a click makes the part of the
  # slide under the mouse fill the window, and the next click shows the full
  # slide again. A click with the Alt key does the same with the field at
  # `false`, and the script reads that click itself. `docs/zoom.md` gives the
  # design.
  @zoom "Zoom on or off, in the two windows. A click then makes the part of the slide under " <>
          "the mouse fill the window, and the next click shows the full slide. A click with " <>
          "the Alt key does the same while the zoom is off."
  @zoom_out "Show the full slide again after a zoom, in the two windows"

  # The clock of the steps. A step with a time of the option `advance` goes
  # to the next step when its time ends. While the field `paused` is true,
  # the clock does not run. `docs/timed-advance.md` gives the design.
  @clock "Stop or start the clock of the steps, in the two windows. A step with a time of " <>
           "the advance option goes to the next step only while the clock runs."

  # The speaker view records the time of each step while its timer runs.
  # `docs/rehearsal.md` gives the design.
  @times "The time of each slide of this talk, with the lines of the advance option for the deck"

  state index: 0,
        view: :present,
        blank: false,
        white: false,
        help: false,
        digits: "",
        overview: false,
        selected: 1,
        progress: true,
        every: false,
        undim: false,
        menu: false,
        cursor: 0,
        laser: false,
        draw: false,
        highlighter: false,
        zoom: false,
        paused: false

  sync [:blank, :white, :undim, :laser, :draw, :highlighter, :zoom, :paused]
  reset [:undim, :laser, :zoom]

  # The attributes of the `body`. The style sheet reads them.
  attribute :view, "data-view"
  attribute :blank, "data-blank", flag: true
  attribute :white, "data-white", flag: true
  attribute :progress, "data-progress"
  attribute :every, "data-every"
  attribute :overview, "data-overview", flag: true
  attribute :help, "data-help", flag: true
  attribute :digits, "data-digits"
  attribute :undim, "data-undim", flag: true
  attribute :menu, "data-menu", flag: true
  attribute :laser, "data-laser", flag: true
  attribute :draw, "data-draw", flag: true
  attribute :highlighter, "data-highlighter", flag: true
  attribute :zoom, "data-zoom", flag: true
  attribute :paused, "data-paused", flag: true

  # The style sheet sets the width of the progress bar from the part of the
  # deck before the current step.
  property "--fraction", :fraction

  # The overview marks the page of the selected slide. The speaker view marks
  # the page of the current step and the page of the next step.
  mark "data-selected", ".handout-page[data-thumbnail]", :slide, [{"", :selected, 0}]
  mark "data-speaker", ".handout-page", :index, [{"current", :index, 0}, {"next", :index, 1}]

  # The menu marks the row of its cursor and the row of the current step. The
  # script keeps the row of the cursor in view.
  mark "data-cursor", ".menu-step[data-index]", :index, [{"", :cursor, 0}], scroll: true
  mark "data-current", ".menu-step[data-index]", :index, [{"", :index, 0}]

  # A black screen, a white screen or the list of keys closes at the next
  # event, and the event does no more. A white screen is a black screen with
  # the field `white`, so each rule of the black screen applies to it. A
  # black screen of the other window can come while the list of keys is open,
  # so the list closes first and the black screen stays.
  mode :help, match: [help: true], any: set(:help, false)
  mode :blank, match: [blank: true], any: [set(:blank, false), set(:white, false)]

  mode :overview do
    match overview: true
    element true

    key ["?", "/"], set(:help, true), @help
    key ["j", "ArrowRight", "PageDown", " "], select_by(1), "Select the next slide"
    key ["k", "ArrowLeft", "PageUp"], select_by(-1), "Select the previous slide"
    key "ArrowDown", select_by(columns(1)), "Select the slide below"
    key "ArrowUp", select_by(columns(-1)), "Select the slide above"
    key "Home", select(1), "Select the first slide"
    key "End", select(last_slide()), "Select the last slide"

    key "Enter",
        [goto_slide(:selected), set(:overview, false)],
        "First step of the selected slide"

    event :element, [], "First step of that slide", label: "Click or tap a slide"
    key ["o", "Escape"], set(:overview, false), "Close the overview. The step does not change."
  end

  # The menu lists each slide with its steps. The cursor starts at the current
  # step, and the step changes only at `Enter` or at a click.
  mode :menu do
    match menu: true
    element true

    key ["?", "/"], set(:help, true), @help
    key ["j", "ArrowDown"], move(:cursor, 1), "Move the cursor to the next step"
    key ["k", "ArrowUp"], move(:cursor, -1), "Move the cursor to the previous step"
    key "Enter", [go(:cursor), set(:menu, false)], "The step of the cursor"
    event :element, [], "That step", label: "Click or tap a step or a slide"
    key ["m", "Escape"], set(:menu, false), "Close the menu. The step does not change."
  end

  # Each key except a digit and `Enter` removes the typed digits. A click on a
  # link of `Expresso.Goto` runs the commands of the link.
  mode :present do
    match view: :present
    each clear(:digits)
    other true
    element true

    key ["j", "ArrowRight", "ArrowDown", "PageDown", " "],
        step(1),
        "Next step, or the first step of the next slide",
        group: @move

    key ["k", "ArrowLeft", "ArrowUp", "PageUp"],
        step(-1),
        "Previous step, or the last step of the previous slide",
        group: @move

    key "Home", goto(first_slide()), "First slide", group: @move
    key "End", goto(last_slide()), "First step of the last slide", group: @move

    key @digits, append(:digits), "Type a slide number",
      label: "0 to 9",
      each: false,
      group: @move

    key "Enter", go_typed(), "First step of the slide that you typed", each: false, group: @move
    key "a", toggle(:paused), @clock, group: @move

    key "o",
        [set(:overview, true), assign(:selected, entry(:slide))],
        "Overview of the slides. Only this window shows it.",
        group: @find

    key "m",
        [set(:menu, true), copy(:cursor, :index)],
        "Menu of the slides and their steps. Only this window shows it.",
        group: @find

    key "b",
        [set(:blank, true), set(:white, false)],
        "Black screen. The next key shows the slide again.",
        group: @screen

    key "w",
        [set(:blank, true), set(:white, true)],
        "White screen. The next key shows the slide again.",
        group: @screen

    key "d",
        toggle(:undim),
        "Code and charts in full color until the next step, in the two windows", group: @screen

    key "t", builtin(:switch_scheme), "Light or dark variant of the theme, in the two windows",
      group: @screen

    key "g", toggle(:progress), "Progress bar on or off", group: @screen
    key "f", builtin(:fullscreen), "Full screen on or off", group: @screen
    key "s", builtin(:open_speaker), "Speaker view, in a second window", group: @views
    key "p", set(:view, :handout), "Handout view", group: @views
    key ["?", "/"], set(:help, true), @help, group: @views

    event [click: :right, swipe: :left], step(1), "Next step",
      label: "Click or tap the right two thirds, or swipe left",
      group: @pointer

    event [click: :left_third, swipe: :right], step(-1), "Previous step",
      label: "Click or tap the left third, or swipe right",
      group: @pointer

    event :element, [], "The slide and the step of the link",
      label: "Click or tap a link",
      group: @pointer

    key "l", [toggle(:laser), set(:draw, false), set(:zoom, false)], @laser, group: @pointer
    key "x", [toggle(:draw), set(:laser, false), set(:zoom, false)], @draw, group: @pointer
    key "h", toggle(:highlighter), @highlighter, group: @pointer
    key "c", builtin(:clear_drawing), @clear, group: @pointer
    key "z", [toggle(:zoom), set(:laser, false), set(:draw, false)], @zoom, group: @pointer
    key "Escape", [set(:zoom, false), builtin(:zoom_out)], @zoom_out, group: @pointer
  end

  # The speaker view knows the keys of the present view, except `p`, `s` and
  # `g`. It also knows `r`.
  mode :speaker do
    match view: :speaker
    each clear(:digits)
    other true

    key ["j", "ArrowRight", "ArrowDown", "PageDown", " "],
        step(1),
        "Next step, or the first step of the next slide",
        group: @move

    key ["k", "ArrowLeft", "ArrowUp", "PageUp"],
        step(-1),
        "Previous step, or the last step of the previous slide",
        group: @move

    key "Home", goto(first_slide()), "First slide", group: @move
    key "End", goto(last_slide()), "First step of the last slide", group: @move

    key @digits, append(:digits), "Type a slide number",
      label: "0 to 9",
      each: false,
      group: @move

    key "Enter", go_typed(), "First step of the slide that you typed", each: false, group: @move
    key "a", toggle(:paused), @clock, group: @move

    key "o",
        [set(:overview, true), assign(:selected, entry(:slide))],
        "Overview of the slides. Only this window shows it.",
        group: @find

    key "m",
        [set(:menu, true), copy(:cursor, :index)],
        "Menu of the slides and their steps. Only this window shows it.",
        group: @find

    key "b",
        [set(:blank, true), set(:white, false)],
        "Black screen. The next key shows the slide again.",
        group: @screen

    key "w",
        [set(:blank, true), set(:white, true)],
        "White screen. The next key shows the slide again.",
        group: @screen

    key "d",
        toggle(:undim),
        "Code and charts in full color until the next step, in the two windows", group: @screen

    key "t", builtin(:switch_scheme), "Light or dark variant of the theme, in the two windows",
      group: @screen

    key "f", builtin(:fullscreen), "Full screen on or off", group: @screen

    key "r",
        builtin(:reset_timer),
        "Set the timer to 0:00, and remove the recorded time of each slide", group: @views

    key "e", builtin(:show_times), @times, group: @views
    key ["?", "/"], set(:help, true), @help, group: @views

    event [click: :right, swipe: :left], step(1), "Next step",
      label: "Click or tap the right two thirds, or swipe left",
      group: @pointer

    event [click: :left_third, swipe: :right], step(-1), "Previous step",
      label: "Click or tap the left third, or swipe right",
      group: @pointer

    key "l", [toggle(:laser), set(:draw, false), set(:zoom, false)], @laser, group: @pointer
    key "x", [toggle(:draw), set(:laser, false), set(:zoom, false)], @draw, group: @pointer
    key "h", toggle(:highlighter), @highlighter, group: @pointer
    key "c", builtin(:clear_drawing), @clear, group: @pointer
    key "z", [toggle(:zoom), set(:laser, false), set(:draw, false)], @zoom, group: @pointer
    key "Escape", [set(:zoom, false), builtin(:zoom_out)], @zoom_out, group: @pointer
  end

  # The handout view knows only these keys. The browser gets each other key,
  # so the arrow keys and the space bar scroll the pages.
  mode :handout do
    match view: :handout
    each clear(:digits)
    other true

    key "j", step(1), "Next step. The present view then shows it."
    key "k", step(-1), "Previous step. The present view then shows it."
    key "p", set(:view, :present), "Present view"

    key "a",
        toggle(:every),
        "Every step, or the steps of the handout option. A print shows the same."

    key ["?", "/"], set(:help, true), @help
  end
end
